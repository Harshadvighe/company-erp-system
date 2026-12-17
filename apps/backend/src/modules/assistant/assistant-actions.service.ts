import { Injectable } from '@nestjs/common';
import { PrismaService } from '../../core/database/prisma.service';
import { TasksService } from '../tasks/tasks.service';
import { DailyWorkService } from '../tasks/daily-work.service';
import { CrmService } from '../crm/crm.service';
import type {
  AssistantActionLink,
  AssistantAskResult,
  AssistantLanguage,
} from './assistant.service';
import { MARATHI_MODULES } from './assistant.marathi';

export interface AssistantEntityCard {
  title: string;
  subtitle?: string;
  badge?: string;
  tone?: 'orange' | 'red' | 'green' | 'blue';
  route?: string;
}

export interface AssistantMetricTile {
  label: string;
  value: string;
  tone?: 'orange' | 'red' | 'green' | 'blue';
}

@Injectable()
export class AssistantActionsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly tasksService: TasksService,
    private readonly dailyWorkService: DailyWorkService,
    private readonly crmService: CrmService,
  ) {}

  private isHowToQuestion(rawQuestion: string): boolean {
    const trimmed = rawQuestion.trim();
    if (trimmed.endsWith('?')) return true;
    return /\b(how do i|how to|how can|kaise|kase|kasa|what is|explain|steps|guide|कसा|कसे|काय|माहिती)\b/i.test(
      trimmed,
    );
  }

  async tryHandleAdvancedIntent(params: {
    rawQuestion: string;
    q: string;
    lang: AssistantLanguage;
    user?: any;
    isAdmin: boolean;
    canSales: boolean;
    canProduction: boolean;
  }): Promise<AssistantAskResult | null> {
    const { rawQuestion, q, lang, user, isAdmin, canSales, canProduction } =
      params;

    // 1) Cross-ERP Smart Search
    const searchMatch =
      rawQuestion.match(
        /^(?:\/search|search|find|lookup|शोध|माहिती शोध)\s+(.+)$/i,
      ) || rawQuestion.match(/^(.+?)\s+(?:शोधा)$/i);
    if (searchMatch && searchMatch[1]?.trim().length >= 2) {
      return this.executeSmartSearch(
        searchMatch[1].trim(),
        lang,
        user,
        isAdmin,
        canSales,
        canProduction,
      );
    }

    // 2) Team Workload, Compliance & Pipeline Analytics
    if (
      /^\/analytics\b/i.test(rawQuestion) ||
      /\b(analytics|team workload|workload|daily compliance|compliance rate|overdue report|pipeline value|company stats)\b/i.test(
        q,
      ) ||
      q.includes('विश्लेषण') ||
      q.includes('वर्कलोड') ||
      q.includes('ओव्हरड्यू अहवाल')
    ) {
      return this.buildAnalyticsDigest(
        lang,
        user,
        isAdmin,
        canSales,
        canProduction,
      );
    }

    // Guard action commands so "How do I create a task?" stays a guide!
    if (this.isHowToQuestion(rawQuestion)) {
      return null;
    }

    // 3) Update Task Status (e.g. "mark TSK-2026-001 completed")
    const statusTaskMatch = rawQuestion.match(/\b(TSK-\d{4}-\d+)\b/i);
    if (
      statusTaskMatch &&
      /\b(mark|set|complete|completed|done|start|in progress|review|close|cancel|पूर्ण|सुरू)\b/i.test(
        rawQuestion,
      )
    ) {
      return this.executeTaskStatusUpdate(
        statusTaskMatch[1].toUpperCase(),
        rawQuestion,
        lang,
        user,
      );
    }

    // 4) Quick Create Task (English or Marathi or /task)
    if (
      /^\/task\b/i.test(rawQuestion) ||
      /\b(create task|new task|assign task|add task)\b/i.test(q) ||
      q.includes('नवीन टास्क') ||
      q.includes('टास्क तयार') ||
      q.includes('टास्क असाईन')
    ) {
      return this.executeCreateTask(rawQuestion, lang, user);
    }

    // 5) Submit My Daily Work via AI
    if (
      /^\/daily\b/i.test(rawQuestion) ||
      /\b(log daily work|submit daily work|fill daily work|update daily work|save daily work)\b/i.test(
        q,
      ) ||
      q.includes('दैनिक काम भरा') ||
      q.includes('दैनिक काम सबमिट')
    ) {
      return this.executeDailyWorkSubmit(rawQuestion, lang, user);
    }

    // 6) Quick Create CRM Lead via AI
    if (
      /^\/lead\b/i.test(rawQuestion) ||
      /\b(create lead|add lead|new lead for|register lead)\b/i.test(q) ||
      q.includes('नवीन लीड जोडा') ||
      q.includes('लीड तयार करा')
    ) {
      return this.executeCreateLead(rawQuestion, lang, user, canSales);
    }

    return null;
  }

  private async executeSmartSearch(
    term: string,
    lang: AssistantLanguage,
    user: any,
    isAdmin: boolean,
    canSales: boolean,
    canProduction: boolean,
  ): Promise<AssistantAskResult> {
    const isMr = lang === 'mr';
    const staffId: string | undefined = user?.staffId;

    const taskWhere: any = {
      OR: [
        { title: { contains: term, mode: 'insensitive' } },
        { taskNumber: { contains: term, mode: 'insensitive' } },
        { description: { contains: term, mode: 'insensitive' } },
      ],
      ...(isAdmin || !staffId ? {} : { assigneeStaffId: staffId }),
    };

    const [tasks, staffList, leads, customers, quotes, panels] =
      await Promise.all([
        this.prisma.task
          .findMany({
            where: taskWhere,
            take: 4,
            orderBy: { updatedAt: 'desc' },
            select: {
              id: true,
              taskNumber: true,
              title: true,
              status: true,
              priority: true,
            },
          })
          .catch(() => []),
        this.prisma.staff
          .findMany({
            where: {
              status: 'ACTIVE',
              OR: [
                { fullName: { contains: term, mode: 'insensitive' } },
                { employeeId: { contains: term, mode: 'insensitive' } },
              ],
            },
            take: 3,
            select: {
              id: true,
              fullName: true,
              employeeId: true,
              department: { select: { name: true } },
            },
          })
          .catch(() => []),
        canSales
          ? this.prisma.lead
              .findMany({
                where: {
                  OR: [
                    { companyName: { contains: term, mode: 'insensitive' } },
                    { contactPerson: { contains: term, mode: 'insensitive' } },
                    { leadNumber: { contains: term, mode: 'insensitive' } },
                    { productInterest: { contains: term, mode: 'insensitive' } },
                  ],
                },
                take: 4,
                select: {
                  id: true,
                  leadNumber: true,
                  companyName: true,
                  status: true,
                },
              })
              .catch(() => [])
          : Promise.resolve([]),
        canSales
          ? this.prisma.customer
              .findMany({
                where: {
                  OR: [
                    { companyName: { contains: term, mode: 'insensitive' } },
                    { customerCode: { contains: term, mode: 'insensitive' } },
                  ],
                },
                take: 3,
                select: {
                  id: true,
                  companyName: true,
                  customerCode: true,
                  city: true,
                },
              })
              .catch(() => [])
          : Promise.resolve([]),
        canSales
          ? this.prisma.quotation
              .findMany({
                where: {
                  OR: [
                    { quotationNumber: { contains: term, mode: 'insensitive' } },
                    { subject: { contains: term, mode: 'insensitive' } },
                  ],
                },
                take: 3,
                select: {
                  id: true,
                  quotationNumber: true,
                  subject: true,
                  status: true,
                  grandTotal: true,
                },
              })
              .catch(() => [])
          : Promise.resolve([]),
        canProduction
          ? this.prisma.panelSpecification
              .findMany({
                where: {
                  OR: [
                    { panelCode: { contains: term, mode: 'insensitive' } },
                    { panelType: { contains: term, mode: 'insensitive' } },
                  ],
                },
                take: 3,
                select: {
                  id: true,
                  panelCode: true,
                  panelType: true,
                  status: true,
                },
              })
              .catch(() => [])
          : Promise.resolve([]),
      ]);

    const cards: AssistantEntityCard[] = [];
    for (const t of tasks) {
      cards.push({
        title: `${t.taskNumber} • ${t.title}`,
        subtitle: `Priority: ${t.priority}`,
        badge: t.status,
        tone: t.priority === 'CRITICAL' || t.priority === 'HIGH' ? 'red' : 'blue',
        route: `/tasks/${t.id}`,
      });
    }
    for (const l of leads) {
      cards.push({
        title: `${l.leadNumber} • ${l.companyName}`,
        subtitle: 'CRM Lead',
        badge: l.status,
        tone: 'orange',
        route: '/crm/leads',
      });
    }
    for (const c of customers) {
      cards.push({
        title: `${c.companyName}`,
        subtitle: `${c.customerCode || 'Customer'}${c.city ? ' • ' + c.city : ''}`,
        badge: 'CUSTOMER',
        tone: 'green',
        route: `/customers/${c.id}`,
      });
    }
    for (const qItem of quotes) {
      cards.push({
        title: `${qItem.quotationNumber} • ${qItem.subject}`,
        subtitle: `INR ${Math.round(qItem.grandTotal || 0).toLocaleString('en-IN')}`,
        badge: qItem.status,
        tone: 'blue',
        route: `/crm/quotations/${qItem.id}`,
      });
    }
    for (const p of panels) {
      cards.push({
        title: `${p.panelCode} • ${p.panelType}`,
        subtitle: 'Panel Spec',
        badge: p.status,
        tone: 'blue',
        route: `/production/${p.id}`,
      });
    }
    for (const s of staffList) {
      cards.push({
        title: `${s.fullName} (${s.employeeId})`,
        subtitle: s.department?.name || 'Verified Staff',
        badge: 'STAFF',
        tone: 'green',
        route: '/tasks',
      });
    }

    const total = cards.length;
    const answer =
      total === 0
        ? isMr
          ? `"${term}" साठी कोणतीही नोंद सापडली नाही. कृपया दुसरा शब्द, टास्क कोड (उदा. TSK-2026) किंवा कंपनीचे नाव टाका.`
          : `No authorized ERP records matched "${term}". Try a task code (TSK-2026), customer name, panel type, or staff name.`
        : isMr
          ? `"${term}" साठी ${total} नोंदी सापडल्या — खालील कार्डवर क्लिक करून थेट उघडा:`
          : `Found ${total} matching ERP records for "${term}" — tap any card below to open directly:`;

    return {
      moduleId: 'GENERAL',
      moduleName: isMr ? 'स्मार्ट ERP शोध' : 'Smart Cross-ERP Search',
      language: lang,
      answer,
      spokenSummary: answer,
      steps: [],
      actions: [],
      cards,
      followUpQuestions: isMr
        ? ['माझा आजचा सारांश द्या', 'विश्लेषण दाखवा']
        : ['Give me my today ERP briefing & pending work', 'Show ERP analytics'],
      source: 'live_erp',
    };
  }

  private async buildAnalyticsDigest(
    lang: AssistantLanguage,
    user: any,
    isAdmin: boolean,
    canSales: boolean,
    canProduction: boolean,
  ): Promise<AssistantAskResult> {
    const isMr = lang === 'mr';
    const staffId: string | undefined = user?.staffId;
    const now = new Date();
    const todayStr = new Date(now.getTime() + 330 * 60 * 1000)
      .toISOString()
      .slice(0, 10);

    const taskFilter = isAdmin || !staffId ? {} : { assigneeStaffId: staffId };

    const [
      totalTasks,
      completedTasks,
      overdueTasks,
      criticalTasks,
      activeStaffCount,
      submittedDailyToday,
      openLeadsAgg,
      activeQuotesAgg,
      panelsCount,
    ] = await Promise.all([
      this.prisma.task.count({ where: taskFilter }).catch(() => 0),
      this.prisma.task
        .count({ where: { ...taskFilter, status: 'COMPLETED' } })
        .catch(() => 0),
      this.prisma.task
        .count({
          where: {
            ...taskFilter,
            status: { notIn: ['COMPLETED', 'CANCELLED'] },
            dueDate: { lt: now },
          },
        })
        .catch(() => 0),
      this.prisma.task
        .count({
          where: {
            ...taskFilter,
            status: { notIn: ['COMPLETED', 'CANCELLED'] },
            priority: { in: ['CRITICAL', 'HIGH'] },
          },
        })
        .catch(() => 0),
      isAdmin
        ? this.prisma.user.count({ where: { status: 'ACTIVE' } }).catch(() => 1)
        : Promise.resolve(1),
      isAdmin
        ? this.prisma.dailyWorkLog
            .count({ where: { workDate: todayStr } })
            .catch(() => 0)
        : user?.id
          ? this.prisma.dailyWorkLog
              .count({ where: { workDate: todayStr, userId: user.id } })
              .catch(() => 0)
          : Promise.resolve(0),
      canSales
        ? this.prisma.lead
            .aggregate({
              where: {
                status: { notIn: ['WON', 'LOST', 'DISQUALIFIED'] },
                ...(isAdmin || !staffId ? {} : { assignedStaffId: staffId }),
              },
              _sum: { estimatedValue: true },
              _count: true,
            })
            .catch(() => ({ _sum: { estimatedValue: 0 }, _count: 0 }))
        : Promise.resolve({ _sum: { estimatedValue: 0 }, _count: 0 }),
      canSales
        ? this.prisma.quotation
            .aggregate({
              where: {
                status: { in: ['DRAFT', 'PENDING_APPROVAL', 'SENT'] },
                ...(isAdmin || !staffId ? {} : { assignedStaffId: staffId }),
              },
              _sum: { grandTotal: true },
              _count: true,
            })
            .catch(() => ({ _sum: { grandTotal: 0 }, _count: 0 }))
        : Promise.resolve({ _sum: { grandTotal: 0 }, _count: 0 }),
      canProduction
        ? this.prisma.panelSpecification.count().catch(() => 0)
        : Promise.resolve(0),
    ]);

    const completionRate =
      totalTasks > 0 ? Math.round((completedTasks / totalTasks) * 100) : 0;
    const complianceRate =
      activeStaffCount > 0
        ? Math.min(100, Math.round((submittedDailyToday / activeStaffCount) * 100))
        : 0;

    const metrics: AssistantMetricTile[] = [
      {
        label: isMr ? 'टास्क पूर्णता दर' : 'Task Completion',
        value: `${completionRate}% (${completedTasks}/${totalTasks})`,
        tone: completionRate >= 60 ? 'green' : 'blue',
      },
      {
        label: isMr ? 'उशीर / हाय टास्क' : 'Overdue / High',
        value: `${overdueTasks} / ${criticalTasks}`,
        tone: overdueTasks > 0 ? 'red' : 'green',
      },
      {
        label: isMr ? 'आजचा दैनिक काम दर' : 'Daily Work Today',
        value: isAdmin
          ? `${submittedDailyToday}/${activeStaffCount} (${complianceRate}%)`
          : submittedDailyToday > 0
            ? (isMr ? 'पूर्ण' : 'Submitted')
            : (isMr ? 'प्रलंबित' : 'Pending'),
        tone: complianceRate >= 70 || submittedDailyToday > 0 ? 'green' : 'orange',
      },
    ];

    if (canSales) {
      const pipelineValue = Math.round(
        (openLeadsAgg._sum?.estimatedValue || 0) +
          (activeQuotesAgg._sum?.grandTotal || 0),
      );
      metrics.push({
        label: isMr ? 'सेल्स पाइपलाइन मूल्य' : 'Active Pipeline',
        value: `INR ${pipelineValue.toLocaleString('en-IN')}`,
        tone: 'orange',
      });
    }
    if (canProduction) {
      metrics.push({
        label: isMr ? 'पॅनेल स्पेसिफिकेशन्स' : 'Panel Specs',
        value: `${panelsCount}`,
        tone: 'blue',
      });
    }

    const answer = isMr
      ? `${isAdmin ? 'कंपनी-व्यापी' : 'तुमचे'} थेट ERP विश्लेषण (${todayStr}):\n• टास्क पूर्णता: ${completionRate}%, उशीर झालेले टास्क: ${overdueTasks}, आजचा दैनिक काम दर: ${complianceRate}%.`
      : `${isAdmin ? 'Organization-wide' : 'Your'} Live ERP Analytics (${todayStr}):\n• Task completion is ${completionRate}% (${completedTasks}/${totalTasks}), with ${overdueTasks} overdue and ${criticalTasks} high/critical tasks.`;

    const actions: AssistantActionLink[] = [
      { label: isMr ? 'टास्क मॅनेजर उघडा' : 'Open Task Manager', route: '/tasks' },
      {
        label: isMr ? 'दैनिक काम अहवाल' : 'Open Daily Work Report',
        route: '/tasks?tab=daily',
      },
    ];
    if (canSales) {
      actions.push({
        label: isMr ? 'CRM कोटेशन उघडा' : 'Open Quotations',
        route: '/crm/quotations',
      });
    }

    return {
      moduleId: 'GENERAL',
      moduleName: isMr ? 'थेट ERP विश्लेषण' : 'Live ERP Analytics',
      language: lang,
      answer,
      spokenSummary: this.cleanSpeech(answer),
      steps: [],
      actions,
      metrics,
      followUpQuestions: isMr
        ? ['माझे प्रलंबित टास्क दाखवा', 'माझा आजचा सारांश द्या']
        : ['Show my pending and overdue tasks', 'Give me my today ERP briefing & pending work'],
      source: 'live_erp',
    };
  }

  private async executeCreateTask(
    rawQuestion: string,
    lang: AssistantLanguage,
    user: any,
  ): Promise<AssistantAskResult> {
    const isMr = lang === 'mr';
    let working = rawQuestion
      .replace(/^\/task\s*/i, '')
      .replace(/^(please\s+)?(create|assign|add|make)\s+(a\s+)?(new\s+)?(task|work)\s*[:\-]?\s*/i, '')
      .replace(/(नवीन\s*)?टास्क\s*(तयार करा|असाईन करा|जोडा)\s*[:\-]?\s*/gi, '')
      .trim();

    let priority: 'LOW' | 'MEDIUM' | 'HIGH' | 'CRITICAL' = 'MEDIUM';
    if (/\b(critical|urgent)\b/i.test(working) || working.includes('तातडीचा')) {
      priority = 'CRITICAL';
      working = working.replace(/\b(critical|urgent)\s*(priority)?\s*[:\-]?\s*/gi, '').trim();
    } else if (/\bhigh\b/i.test(working) || working.includes('हाय')) {
      priority = 'HIGH';
      working = working.replace(/\bhigh\s*(priority)?\s*[:\-]?\s*/gi, '').trim();
    } else if (/\blow\b/i.test(working)) {
      priority = 'LOW';
      working = working.replace(/\blow\s*(priority)?\s*[:\-]?\s*/gi, '').trim();
    } else {
      working = working.replace(/\bmedium\s*(priority)?\s*[:\-]?\s*/gi, '').trim();
    }

    const now = new Date();
    const dueDate = new Date(now.getTime() + 3 * 86400 * 1000);
    if (/\b(today)\b/i.test(working) || working.includes('आज')) {
      dueDate.setTime(now.getTime());
      working = working.replace(/\b(due\s*)?(today)\b/gi, '').replace('आज', '').trim();
    } else if (/\b(tomorrow)\b/i.test(working) || working.includes('उद्या')) {
      dueDate.setTime(now.getTime() + 86400 * 1000);
      working = working.replace(/\b(due\s*)?(tomorrow)\b/gi, '').replace('उद्या', '').trim();
    } else if (/\b(next week|\+1 week)\b/i.test(working)) {
      dueDate.setTime(now.getTime() + 7 * 86400 * 1000);
      working = working.replace(/\b(due\s*)?(next week|\+1 week)\b/gi, '').trim();
    }

    let matchedStaff: { id: string; fullName: string } | null = null;
    const assignMatch = working.match(
      /(?:\bassign\s+to\b|\bassigned\s+to\b|\bfor\b|\bto\b)\s+@?([a-zA-Z0-9_.\s]{2,32})$/i,
    );
    const activeStaff = await this.prisma.staff
      .findMany({
        where: { status: 'ACTIVE', userId: { not: null } },
        select: {
          id: true,
          fullName: true,
          user: { select: { username: true } },
        },
      })
      .catch(() => []);

    if (assignMatch) {
      const targetName = assignMatch[1].trim().toLowerCase();
      matchedStaff =
        activeStaff.find((s) => {
          const fn = s.fullName.toLowerCase();
          const un = (s.user?.username || '').toLowerCase();
          return (
            fn === targetName ||
            un === targetName ||
            fn.startsWith(targetName) ||
            fn.split(' ').some((part) => part.startsWith(targetName) && targetName.length >= 3)
          );
        }) || null;
      if (matchedStaff) {
        working = working.slice(0, assignMatch.index).trim();
      }
    }

    working = working.replace(/^[\-:,.\s]+|[\-:,.\s]+$/g, '').trim();

    if (working.length < 3) {
      const helpMsg = isMr
        ? 'टास्क तयार करण्यासाठी असे लिहा किंवा बोला:\nउदा. "/task Verify ABB VFD wiring HIGH tomorrow assign to Rohit"'
        : 'To create a task with AI, provide a short title:\nExample: "/task Verify ABB VFD wiring HIGH tomorrow assign to Rohit"';
      return {
        moduleId: 'TASKS',
        moduleName: isMr ? MARATHI_MODULES.TASKS.name : 'Task Manager & My Daily Work',
        language: lang,
        answer: helpMsg,
        spokenSummary: helpMsg,
        steps: [
          isMr
            ? 'शीर्षक, प्राधान्य (HIGH/MEDIUM/LOW) आणि कर्मचारी नाव लिहा.'
            : 'Include task title, optional priority (HIGH/CRITICAL), due day, and "assign to <name>".',
        ],
        actions: [{ label: isMr ? 'टास्क मॅनेजर उघडा' : 'Open Task Manager', route: '/tasks' }],
        followUpQuestions: [],
        source: 'knowledge_engine',
      };
    }

    try {
      const created = await this.tasksService.create(
        {
          title: working.slice(0, 140),
          priority,
          dueDate: dueDate.toISOString(),
          assigneeStaffId: matchedStaff?.id,
          status: matchedStaff ? 'ASSIGNED' : 'CREATED',
          estimatedHours: 4,
          description: `Created via SAARK AI Assistant by ${user?.fullName || 'User'}`,
        },
        user?.staffId,
        user?.id,
        user?.email,
        user,
      );

      const assigneeNote = matchedStaff
        ? (isMr
            ? `${matchedStaff.fullName} यांना असाईन केले व नोटिफिकेशन पाठवले.`
            : `Assigned to ${matchedStaff.fullName} (notification sent).`)
        : isMr
          ? 'Open Queue मध्ये तयार केले.'
          : 'Added to Open Queue.';

      const answer = isMr
        ? `टास्क ${created.taskNumber} यशस्वीरित्या तयार झाला!\nशीर्षक: ${created.title}\nप्राधान्य: ${priority} • ${assigneeNote}`
        : `Created task ${created.taskNumber}!\nTitle: ${created.title}\nPriority: ${priority} • ${assigneeNote}`;

      return {
        moduleId: 'TASKS',
        moduleName: isMr ? MARATHI_MODULES.TASKS.name : 'Task Manager & My Daily Work',
        language: lang,
        answer,
        spokenSummary: answer,
        steps: [],
        cards: [
          {
            title: `${created.taskNumber} • ${created.title}`,
            subtitle: assigneeNote,
            badge: priority,
            tone: 'green',
            route: `/tasks/${created.id}`,
          },
        ],
        actions: [
          { label: `${created.taskNumber}`, route: `/tasks/${created.id}` },
          { label: isMr ? 'टास्क मॅनेजर उघडा' : 'Open Task Manager', route: '/tasks' },
        ],
        followUpQuestions: isMr
          ? ['माझे प्रलंबित टास्क दाखवा']
          : ['Show my pending and overdue tasks'],
        source: 'action_executed' as any,
      };
    } catch (e: any) {
      const err = e?.message || 'Unable to create task';
      return {
        moduleId: 'TASKS',
        moduleName: isMr ? MARATHI_MODULES.TASKS.name : 'Task Manager & My Daily Work',
        language: lang,
        answer: isMr ? `टास्क तयार करता आला नाही: ${err}` : `Could not create task: ${err}`,
        spokenSummary: err,
        steps: [],
        actions: [{ label: isMr ? 'टास्क मॅनेजर उघडा' : 'Open Task Manager', route: '/tasks' }],
        followUpQuestions: [],
        source: 'live_erp',
      };
    }
  }

  private async executeTaskStatusUpdate(
    taskNumber: string,
    rawQuestion: string,
    lang: AssistantLanguage,
    user: any,
  ): Promise<AssistantAskResult> {
    const isMr = lang === 'mr';
    let targetStatus = 'COMPLETED';
    if (/\b(in progress|start|working)\b/i.test(rawQuestion) || rawQuestion.includes('सुरू')) {
      targetStatus = 'IN_PROGRESS';
    } else if (/\breview\b/i.test(rawQuestion)) {
      targetStatus = 'REVIEW';
    } else if (/\bcancel/i.test(rawQuestion)) {
      targetStatus = 'CANCELLED';
    }

    const found = await this.prisma.task.findUnique({
      where: { taskNumber },
      select: { id: true, taskNumber: true, title: true },
    });
    if (!found) {
      const notFound = isMr
        ? `${taskNumber} हा टास्क सापडला नाही.`
        : `Task ${taskNumber} was not found.`;
      return {
        moduleId: 'TASKS',
        moduleName: isMr ? MARATHI_MODULES.TASKS.name : 'Task Manager & My Daily Work',
        language: lang,
        answer: notFound,
        spokenSummary: notFound,
        steps: [],
        actions: [{ label: isMr ? 'टास्क मॅनेजर उघडा' : 'Open Task Manager', route: '/tasks' }],
        followUpQuestions: [],
        source: 'live_erp',
      };
    }

    try {
      await this.tasksService.updateStatus(
        found.id,
        targetStatus,
        `Updated via SAARK AI Assistant by ${user?.fullName || 'User'}`,
        user?.staffId,
        user,
      );
      const answer = isMr
        ? `${found.taskNumber} (${found.title}) ची स्थिती आता ${targetStatus} केली आहे.`
        : `Updated ${found.taskNumber} (${found.title}) to ${targetStatus}.`;
      return {
        moduleId: 'TASKS',
        moduleName: isMr ? MARATHI_MODULES.TASKS.name : 'Task Manager & My Daily Work',
        language: lang,
        answer,
        spokenSummary: answer,
        steps: [],
        cards: [
          {
            title: `${found.taskNumber} • ${found.title}`,
            subtitle: `Status updated`,
            badge: targetStatus,
            tone: 'green',
            route: `/tasks/${found.id}`,
          },
        ],
        actions: [{ label: found.taskNumber, route: `/tasks/${found.id}` }],
        followUpQuestions: [],
        source: 'action_executed' as any,
      };
    } catch (e: any) {
      const msg = e?.message || 'Update failed';
      return {
        moduleId: 'TASKS',
        moduleName: isMr ? MARATHI_MODULES.TASKS.name : 'Task Manager & My Daily Work',
        language: lang,
        answer: msg,
        spokenSummary: msg,
        steps: [],
        actions: [{ label: found.taskNumber, route: `/tasks/${found.id}` }],
        followUpQuestions: [],
        source: 'live_erp',
      };
    }
  }

  private async executeDailyWorkSubmit(
    rawQuestion: string,
    lang: AssistantLanguage,
    user: any,
  ): Promise<AssistantAskResult> {
    const isMr = lang === 'mr';
    const body = rawQuestion
      .replace(/^\/daily\s*/i, '')
      .replace(
        /^(please\s+)?(log|submit|fill|update|save)\s+daily\s*work\s*[:\-]?\s*/i,
        '',
      )
      .replace(/दैनिक\s*काम\s*(भरा|सबमिट\s*करा)\s*[:\-]?\s*/gi, '')
      .trim();

    let todayWork = body;
    let nextDayPlan = '';

    const splitMatch = body.match(
      /^(.+?)(?:\s*(?:\||;|next(?:\s*day\s*plan)?\s*[:\-]|tomorrow\s*[:\-]|plan\s*[:\-]|उद्या(?:चे\s*नियोजन)?\s*[:\-])\s*)(.+)$/i,
    );
    if (splitMatch) {
      todayWork = splitMatch[1]
        .replace(/^(?:today|completed|आज(?:चे\s*काम)?)\s*[:\-]?\s*/i, '')
        .trim();
      nextDayPlan = splitMatch[2].trim();
    } else {
      todayWork = todayWork
        .replace(/^(?:today|completed|आज(?:चे\s*काम)?)\s*[:\-]?\s*/i, '')
        .trim();
      if (todayWork.length >= 3) {
        nextDayPlan = isMr
          ? 'पुढील दिवसाची पॅनेल कामे व फॉलोअप सुरू ठेवणे'
          : 'Continue scheduled panel work & follow-ups';
      }
    }

    if (todayWork.length < 3 || nextDayPlan.length < 3) {
      const guide = isMr
        ? 'दैनिक काम थेट भरण्यासाठी असे लिहा:\n"/daily आज: VFD पॅनेल टेस्टिंग पूर्ण | उद्या: ग्राहक डिस्पॅच तयारी"'
        : 'To log today\'s Daily Work directly, write:\n"/daily Completed VFD Panel testing | next: Customer dispatch inspection"';
      return {
        moduleId: 'TASKS',
        moduleName: isMr ? MARATHI_MODULES.TASKS.name : 'Task Manager & My Daily Work',
        language: lang,
        answer: guide,
        spokenSummary: guide,
        steps: [],
        actions: [
          {
            label: isMr ? 'माझे दैनिक काम उघडा' : 'Open My Daily Work',
            route: '/tasks?tab=daily',
          },
        ],
        followUpQuestions: [],
        source: 'knowledge_engine',
      };
    }

    try {
      const saved = await this.dailyWorkService.submitDailyWork(
        {
          todayWork,
          nextDayPlan,
          tzOffsetMinutes: 330,
        },
        user,
      );
      const answer = isMr
        ? `आजचे दैनिक काम (${saved.workDate}) यशस्वीरित्या सेव्ह झाले!\nस्थिती: ${saved.status}`
        : `Saved today's Daily Work (${saved.workDate})!\nToday: ${todayWork}\nNext Day Plan: ${nextDayPlan}\nStatus: ${saved.status}`;
      return {
        moduleId: 'TASKS',
        moduleName: isMr ? MARATHI_MODULES.TASKS.name : 'Task Manager & My Daily Work',
        language: lang,
        answer,
        spokenSummary: answer,
        steps: [],
        cards: [
          {
            title: `Daily Work • ${saved.workDate}`,
            subtitle: todayWork,
            badge: saved.status,
            tone: saved.hasAlert ? 'orange' : 'green',
            route: '/tasks?tab=daily',
          },
        ],
        actions: [
          {
            label: isMr ? 'माझे दैनिक काम उघडा' : 'Open My Daily Work',
            route: '/tasks?tab=daily',
          },
        ],
        followUpQuestions: [],
        source: 'action_executed' as any,
      };
    } catch (e: any) {
      const msg = e?.message || 'Unable to submit Daily Work';
      return {
        moduleId: 'TASKS',
        moduleName: isMr ? MARATHI_MODULES.TASKS.name : 'Task Manager & My Daily Work',
        language: lang,
        answer: msg,
        spokenSummary: msg,
        steps: [],
        actions: [{ label: isMr ? 'माझे दैनिक काम उघडा' : 'Open My Daily Work', route: '/tasks?tab=daily' }],
        followUpQuestions: [],
        source: 'live_erp',
      };
    }
  }

  private async executeCreateLead(
    rawQuestion: string,
    lang: AssistantLanguage,
    user: any,
    canSales: boolean,
  ): Promise<AssistantAskResult> {
    const isMr = lang === 'mr';
    if (!canSales) {
      const denied = isMr
        ? 'लीड तयार करण्यासाठी तुमच्याकडे Sales & Marketing परवानगी आवश्यक आहे.'
        : 'You need Sales & Marketing access to create CRM leads.';
      return {
        moduleId: 'GENERAL',
        moduleName: isMr ? MARATHI_MODULES.GENERAL.name : 'Access Notice',
        language: lang,
        answer: denied,
        spokenSummary: denied,
        steps: [],
        actions: [{ label: isMr ? 'डॅशबोर्ड उघडा' : 'Open Dashboard', route: '/dashboard' }],
        followUpQuestions: [],
        source: 'live_erp',
      };
    }

    let cleaned = rawQuestion
      .replace(/^\/lead\s*/i, '')
      .replace(
        /^(please\s+)?(create|add|register|new)\s+(a\s+)?lead(\s+(for|company))?\s*[:\-]?\s*/i,
        '',
      )
      .replace(/(नवीन\s*)?लीड\s*(जोडा|तयार करा)\s*[:\-]?\s*/gi, '')
      .trim();

    const phoneMatch = cleaned.match(/(\+?\d[\d\s\-]{8,14}\d)/);
    const phone = phoneMatch
      ? phoneMatch[1].replace(/[^0-9]/g, '').slice(-10)
      : '9800000000';
    if (phoneMatch) {
      cleaned = cleaned.replace(phoneMatch[0], '').trim();
    }

    const emailMatch = cleaned.match(/[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}/);
    const email = emailMatch ? emailMatch[0] : undefined;
    if (emailMatch) cleaned = cleaned.replace(emailMatch[0], '').trim();

    const parts = cleaned
      .split(/[,|]+/)
      .map((s) => s.trim())
      .filter((s) => s.length > 0);
    const companyName = parts[0] || '';
    const productInterest =
      parts[1] ||
      (/\b(vfd|stp|bms|booster|mcc|pcc|panel|pump)\b/i.exec(cleaned)?.[0]?.toUpperCase() ||
        'Industrial Control Panel');

    if (companyName.length < 2) {
      const guide = isMr
        ? 'नवीन लीड तयार करण्यासाठी असे लिहा:\n"/lead Apex Automation Pvt Ltd, VFD Panel, 9876543210"'
        : 'To create a CRM Lead via AI, write:\n"/lead Apex Automation Pvt Ltd, VFD Panel, 9876543210"';
      return {
        moduleId: 'SALES',
        moduleName: isMr ? MARATHI_MODULES.SALES.name : 'Sales & Marketing / CRM',
        language: lang,
        answer: guide,
        spokenSummary: guide,
        steps: [],
        actions: [{ label: isMr ? 'CRM लीड्स उघडा' : 'Open CRM Leads', route: '/crm/leads' }],
        followUpQuestions: [],
        source: 'knowledge_engine',
      };
    }

    try {
      const created = await this.crmService.createLead(
        {
          companyName,
          contactPerson: companyName,
          phone,
          ...(email ? { email } : {}),
          productInterest,
          source: 'AI_ASSISTANT',
          assignedStaffId: user?.staffId,
        },
        user,
      );

      const answer = isMr
        ? `लीड ${created.leadNumber || ''} (${created.companyName}) जतन झाला आहे!\nसंपर्क: ${phone} • उत्पादन: ${productInterest}`
        : `Saved CRM Lead ${created.leadNumber || ''} for ${created.companyName}!\nPhone: ${phone} • Interest: ${productInterest}`;

      return {
        moduleId: 'SALES',
        moduleName: isMr ? MARATHI_MODULES.SALES.name : 'Sales & Marketing / CRM',
        language: lang,
        answer,
        spokenSummary: answer,
        steps: [],
        cards: [
          {
            title: `${created.leadNumber || 'LEAD'} • ${created.companyName}`,
            subtitle: `${productInterest} • ${phone}`,
            badge: created.status || 'NEW',
            tone: 'green',
            route: '/crm/leads',
          },
        ],
        actions: [{ label: isMr ? 'CRM लीड्स उघडा' : 'Open CRM Leads', route: '/crm/leads' }],
        followUpQuestions: isMr
          ? ['जीएसटी कोटेशन कसे तयार करायचे?']
          : ['How do I create a GST Quotation?'],
        source: 'action_executed' as any,
      };
    } catch (e: any) {
      const msg = e?.message || 'Unable to create lead';
      return {
        moduleId: 'SALES',
        moduleName: isMr ? MARATHI_MODULES.SALES.name : 'Sales & Marketing / CRM',
        language: lang,
        answer: msg,
        spokenSummary: msg,
        steps: [],
        actions: [{ label: isMr ? 'CRM लीड्स उघडा' : 'Open CRM Leads', route: '/crm/leads' }],
        followUpQuestions: [],
        source: 'live_erp',
      };
    }
  }

  private cleanSpeech(text: string): string {
    return text
      .replace(/\s*\(\/[a-z0-9\-\/\?\=]+\)/gi, '')
      .replace(/\/[a-z0-9\-\/\?\=]+/gi, '')
      .replace(/\s+/g, ' ')
      .trim()
      .slice(0, 420);
  }
}
