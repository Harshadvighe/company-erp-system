import { Injectable } from '@nestjs/common';
import { PrismaService } from '../../core/database/prisma.service';
import { MARATHI_MODULES } from './assistant.marathi';
import {
  AssistantActionsService,
  AssistantEntityCard,
  AssistantMetricTile,
} from './assistant-actions.service';

export type AssistantLanguage = 'en' | 'mr';

export interface AssistantActionLink {
  label: string;
  route: string;
}

export interface AssistantHistoryTurn {
  role: 'user' | 'assistant';
  text: string;
}

export interface AssistantLiveChip {
  id: string;
  label: string;
  value: string;
  prompt: string;
  route: string;
  tone: 'orange' | 'red' | 'green' | 'blue';
}

export interface AssistantModuleGuide {
  id: string;
  name: string;
  keywords: string[];
  routes: string[];
  overview: string;
  howToUse: string[];
  faqs: Array<{
    patterns: string[];
    question: string;
    answer: string;
    actions?: AssistantActionLink[];
  }>;
  quickQuestions: string[];
}

export interface AssistantAskResult {
  moduleId: string;
  moduleName: string;
  language: AssistantLanguage;
  answer: string;
  spokenSummary: string;
  steps: string[];
  actions: AssistantActionLink[];
  cards?: AssistantEntityCard[];
  metrics?: AssistantMetricTile[];
  followUpQuestions: string[];
  source: 'knowledge_engine' | 'live_erp' | 'action_executed' | 'llm';
}

const ERP_MODULES: AssistantModuleGuide[] = [
  {
    id: 'SALES',
    name: 'Sales & Marketing / CRM',
    keywords: [
      'sales', 'lead', 'leads', 'enquiry', 'enquiries', 'quotation', 'quote',
      'crm', 'customer', 'client', 'follow up', 'followup', 'pipeline', 'invoice',
      'pos', 'excel', 'import', 'gst', 'b2b', 'deal', 'salesperson', 'order',
    ],
    routes: [
      '/sales-marketing',
      '/crm/customer-vendor',
      '/crm/dashboard',
      '/crm/leads',
      '/crm/enquiries',
      '/crm/pipeline',
      '/crm/follow-ups',
      '/crm/calls',
      '/crm/meetings',
      '/crm/site-visits',
      '/crm/quotations',
      '/sales/quotations',
      '/crm/sales-orders',
      '/sales/orders',
      '/crm/invoices',
      '/sales/invoices',
      '/customers',
    ],
    overview:
      'Manage the complete industrial sales cycle: capturing Leads, handling Enquiries, generating GST Quotations, tracking Follow-ups, converting Sales Orders, and managing Customer 360 accounts.',
    howToUse: [
      'Open Sales & Marketing from the Dashboard or left navigation.',
      'Add a new prospect under CRM -> Leads (or import bulk customers via "Import Excel").',
      'Create an Enquiry with panel/automation requirements, then generate a GST Quotation.',
      'Log client calls, meetings, and follow-up dates under Customer Service / Follow-Ups.',
      'Convert approved quotations into Sales Orders and Invoices.',
    ],
    quickQuestions: [
      'Show my open leads & pending follow-ups today',
      'How do I add a new Lead and convert it to a Quotation?',
      'How can a salesperson log customer follow-ups and calls?',
      'How do I bulk import customers or leads from Excel?',
    ],
    faqs: [
      {
        patterns: ['lead', 'add lead', 'new lead', 'prospect', 'convert'],
        question: 'How do I add a new Lead and convert it?',
        answer:
          'To add and convert a Lead in Sales & Marketing:\n1. Go to CRM -> Leads (/crm/leads) and tap "+ New Lead".\n2. Fill Company Name, Contact Person, Phone/Email, Product Interest (e.g., VFD/STP Panel, BMS, Booster Pump), and Next Follow-Up date.\n3. Once qualified, move the Lead stage through the Sales Pipeline (/crm/pipeline) or create a Quotation directly for that client.',
        actions: [
          { label: 'Open CRM Leads', route: '/crm/leads' },
          { label: 'Open Sales Pipeline', route: '/crm/pipeline' },
        ],
      },
      {
        patterns: ['quotation', 'quote', 'gst', 'proposal', 'price'],
        question: 'How do I create a GST Quotation?',
        answer:
          'To generate a customer Quotation:\n1. Open Quotations (/crm/quotations) or click "+ Create -> New CRM Lead / Quotation" inside Sales & Marketing.\n2. Select the Customer, add line items (control panels, spares, or engineering services) with quantities and HSN/rates.\n3. GST and totals calculate automatically — save and export/share the Quotation PDF.',
        actions: [{ label: 'Open Quotations', route: '/crm/quotations' }],
      },
      {
        patterns: ['follow', 'call', 'meeting', 'visit', 'site visit', 'reminder'],
        question: 'How do I track Follow-Ups, Calls & Site Visits?',
        answer:
          'Salespersons can track all customer touchpoints in Customer Service / Follow-Ups (/crm/follow-ups), Calls (/crm/calls), and Site Visits (/crm/site-visits). Set a Next Follow-Up date on any lead so overdue follow-ups automatically highlight on your Dashboard.',
        actions: [
          { label: 'Open Follow-Ups', route: '/crm/follow-ups' },
          { label: 'Open Calls Log', route: '/crm/calls' },
        ],
      },
      {
        patterns: ['excel', 'import', 'bulk', 'upload'],
        question: 'How do I import customers or leads from Excel?',
        answer:
          'In the Sales & Marketing Workspace (/crm/dashboard) click the "Import Excel" button in the top-right bar. Upload your .xlsx/.csv file, review mapped columns, and confirm to bulk-create records.',
        actions: [{ label: 'Open CRM Workspace', route: '/crm/dashboard' }],
      },
      {
        patterns: ['invoice', 'pos', 'billing', 'bill', 'payment'],
        question: 'How do I create an Invoice in POS / Sales?',
        answer:
          'Open Point of Sale (POS) / Invoices (/crm/invoices) from the Dashboard or Navigation drawer. Create a tax invoice linked to a Customer or Sales Order, record payment status, and print or download.',
        actions: [{ label: 'Open Invoices / POS', route: '/crm/invoices' }],
      },
      {
        patterns: ['enquiry', 'enquiries', 'rfq'],
        question: 'How do I manage B2B Enquiries?',
        answer:
          'Go to B2B Trading / Enquiries (/crm/enquiries) to record incoming RFQs, assign technical specifications, and move enquiries toward quotation and order.',
        actions: [{ label: 'Open Enquiries', route: '/crm/enquiries' }],
      },
    ],
  },
  {
    id: 'TASKS',
    name: 'Task Manager & My Daily Work',
    keywords: [
      'task', 'tasks', 'daily work', 'blocker', 'drag', 'drop', 'assign',
      'kanban', 'alarm', '5:45', '6:00', 'notification', 'draft', 'progress',
      'checklist', 'reels', 'export', 'csv', 'pdf', 'my-work',
    ],
    routes: ['/tasks', '/my-work'],
    overview:
      'Create and assign tasks to verified company employees, use Drag & Drop to assign tasks or tag Blockers, track Kanban/Table progress, and submit mandatory My Daily Work updates before 6:00 PM.',
    howToUse: [
      'Click "+ New Task" to create a task with Title, Category, Assignee (verified users), Priority, Due Date, and optional Blocker users.',
      'Use "Drag Assign / Blocker" on the Task Manager bar to drag any employee directly onto a task to assign them or mark them as a Blocker.',
      'Assigned employees and tagged blockers immediately receive role-specific Bell & popup notifications ("TASK ASSIGNEE" or "YOU ARE BLOCKER").',
      'Switch to the "My Daily Work" tab to submit Today\'s Work + Next Day Plan before the 5:45-6:00 PM cutoff (or backfill Previous Day after 6 PM).',
    ],
    quickQuestions: [
      'Show my pending tasks & today Daily Work status',
      'How do I drag and drop users to assign a task or mark a blocker?',
      'How does My Daily Work and the 5:45-6:00 PM alarm work?',
      'How do notifications show if someone is assigned or marked as a Blocker?',
    ],
    faqs: [
      {
        patterns: ['drag', 'drop', 'blocker', 'assign user', 'reassign'],
        question: 'How do I use Drag & Drop Assign or Blocker?',
        answer:
          'In Task Manager (/tasks):\n1. Click the "Drag Assign / Blocker" pill in the filter bar to open the verified Employee Roster.\n2. Choose either "Assign Task" (orange) or "Mark as Blocker" (red).\n3. Drag any employee chip directly onto a task in Table, List, or Kanban view.\n4. The employee is updated immediately and receives a Bell + Toast notification showing the exact task and their role.',
        actions: [{ label: 'Open Task Manager', route: '/tasks' }],
      },
      {
        patterns: ['daily work', 'alarm', '5:45', '6:00', 'backfill', 'previous day', 'photo', 'video'],
        question: 'How do I submit My Daily Work and handle missed days?',
        answer:
          'Open Task Manager -> My Daily Work (/tasks?tab=daily):\n1. Fill Today\'s Work, Next Day Plan, Shift, Work Hours, and optional Photo/Video attachments.\n2. Between 5:45 PM and 6:00 PM an alarm reminds employees to submit before 6:00 PM.\n3. After 6:00 PM, employees can switch to "Previous Day" to backfill missed entries (flagged with a Missed Alert in reports).\n4. Admins can view "All Employees" and export CSV/PDF, while standard users view their own logs.',
        actions: [{ label: 'Open My Daily Work', route: '/tasks?tab=daily' }],
      },
      {
        patterns: ['notification', 'bell', 'alert'],
        question: 'How do task and blocker notifications work?',
        answer:
          'Whenever you assign a task, reassign it, or tag someone as a Blocker, the target user receives an alert in the top-right Notification Bell and a live popup banner showing the Task ID, Title, and role badge ("TASK ASSIGNEE" or "YOU ARE BLOCKER"). Clicking it marks it read and opens the Task Detail page.',
        actions: [{ label: 'Open Task Manager', route: '/tasks' }],
      },
    ],
  },
  {
    id: 'PRODUCTION',
    name: 'Production & Panel Manufacturing',
    keywords: [
      'production', 'panel', 'manufacturing', 'bom', 'booster', 'pump',
      'calculator', 'stp', 'vfd', 'mcc', 'pcc', 'bms', 'wtp', 'testing',
      'fat', 'dispatch', 'quality', 'batch', 'wiring', 'pcb', 'npd',
    ],
    routes: [
      '/production',
      '/production/management',
      '/production/new',
      '/production/specs',
      '/production/booster-pump-calculator',
      '/product-development',
      '/npd',
      '/projects',
    ],
    overview:
      'Manage electrical control panel designs, Booster Pump Calculator & BOM generation, production batches, FAT quality testing bay logs, and tested-OK dispatch.',
    howToUse: [
      'Open Booster Pump Calculator (/production/booster-pump-calculator) to size pump panels and auto-compute BOM material & pricing.',
      'Start a new batch in Production (/production/management) via "+ New Production Start".',
      'Record wiring, PCB assembly, and QA inspection results under Product Testing.',
      'Move passed panels to Tested OK & Dispatch Log.',
    ],
    quickQuestions: [
      'How do I use the Booster Pump Calculator & BOM generator?',
      'How do I start a new Production Batch and record FAT testing?',
      'Where do I view STP, VFD, and MCC/PCC Panel Specifications?',
    ],
    faqs: [
      {
        patterns: ['booster', 'pump', 'calculator', 'bom', 'price'],
        question: 'How do I use the Booster Pump Control Panel Calculator?',
        answer:
          'Open Booster Pump Calculator (/production/booster-pump-calculator) or via Sales & Marketing. Choose pump configuration, HP/kW ratings, starter type, and enclosure options — the BOM generator computes switchgear/component quantities and total costing automatically.',
        actions: [{ label: 'Open Booster Calculator', route: '/production/booster-pump-calculator' }],
      },
      {
        patterns: ['batch', 'testing', 'fat', 'dispatch', 'quality', 'qc'],
        question: 'How do Production Batches and Testing work?',
        answer:
          'Open Production (/production/management) to create a Production Batch, log assembly stages, perform mechanical/electrical/FAT checks under Product Testing, and approve dispatch for Tested OK panels.',
        actions: [{ label: 'Open Production Management', route: '/production/management' }],
      },
      {
        patterns: ['spec', 'specifications', 'stp', 'vfd', 'mcc', 'pcc'],
        question: 'Where do I view Panel Specifications?',
        answer:
          'Open Panel Specifications (/production/specs) to view saved electrical panel designs, BOM breakdowns, material/labour/overhead costing, and approval statuses.',
        actions: [{ label: 'Open Panel Specs', route: '/production/specs' }],
      },
    ],
  },
  {
    id: 'HR',
    name: 'Human Resources & Attendance',
    keywords: [
      'hr', 'employee', 'onboarding', 'leave', 'attendance', 'payroll',
      'salary', 'shift', 'expense', 'voucher', 'birthday', 'lockout', 'idle',
      'face', 'biometric', 'staff',
    ],
    routes: ['/hr', '/attendance', '/staff'],
    overview:
      'Handle employee onboarding (with Admin approval workflow), Shifts, Biometric Attendance, Leave requests, Payroll runs, Office Expenses, Idle Lockouts, and Birthdays.',
    howToUse: [
      'Add new employee profiles in HR -> Employee Profile (password & module permissions are approved/managed in Admin).',
      'Configure factory shifts under Shift Setup and monitor muster roll under Attendance & Leave.',
      'Approve leave requests, office expense vouchers, and payroll batches.',
      'Unlock accounts locked by 10 idle auto-logouts under Idle Security & Lockouts.',
    ],
    quickQuestions: [
      'How do I onboard a new employee and grant module access?',
      'How do I unlock a user locked out due to 10 idle logouts?',
      'Where do employees submit Office Expense Vouchers?',
    ],
    faqs: [
      {
        patterns: ['onboard', 'employee', 'password', 'approval', 'access'],
        question: 'How does Employee Onboarding work between HR and Admin?',
        answer:
          'Create or edit the Employee Profile in HR (/hr). HR submits the profile to Admin (/admin), where the Administrator verifies the account, sets/resets the single login password, and assigns ERP modules. New users then appear across verified dropdowns (like Task Manager assignees).',
        actions: [
          { label: 'Open HR Module', route: '/hr' },
          { label: 'Open Admin Console', route: '/admin' },
        ],
      },
      {
        patterns: ['lock', 'lockout', 'idle', 'unlock'],
        question: 'How do I unlock an Idle Lockout account?',
        answer:
          'Open HR -> Idle Security & Lockouts (/hr) to review locked user IDs (triggered after 10 inactivity auto-logouts for non-admin accounts) and restore login access.',
        actions: [{ label: 'Open HR Module', route: '/hr' }],
      },
    ],
  },
  {
    id: 'ADMIN',
    name: 'Administration & Security',
    keywords: [
      'admin', 'password', 'reset', 'permission', 'role', 'department',
      'audit', 'database', 'unlock', 'security', 'user',
    ],
    routes: ['/admin', '/admin/database', '/database'],
    overview:
      'Central control panel for approving HR onboarding requests, resetting user passwords, assigning module permissions, managing departments & teams, and inspecting audit logs.',
    howToUse: [
      'Approve pending HR employee requests under Admin -> Requests (/admin).',
      'Manage active logins, reset passwords (single Admin password authority), and edit module access under Users.',
      'Organize official Departments and Teams directly inside the Admin Console.',
      'Track system changes under Audit Logs or inspect records via Database Portal (/admin/database).',
    ],
    quickQuestions: [
      'Where do I reset a user password in SAARK ERP?',
      'How do I assign or restrict modules for a user?',
      'How do I create Teams and Departments?',
    ],
    faqs: [
      {
        patterns: ['password', 'reset password', 'change password', 'login'],
        question: 'Where do I reset or update a user password?',
        answer:
          'Password management is centralized exclusively in the Admin module (/admin) under User Management so there are never conflicting HR/Admin passwords. Select the user and update or reset their password directly.',
        actions: [{ label: 'Open Admin Console', route: '/admin' }],
      },
      {
        patterns: ['module', 'permission', 'access', 'restrict'],
        question: 'How do I control which modules a user sees?',
        answer:
          'Open Admin (/admin) -> Users, edit the user account, and check/uncheck Assigned ERP Modules (e.g., Sales, Tasks, Production, HR). Only checked modules appear in that user\'s Dashboard & Navigation.',
        actions: [{ label: 'Open Admin Console', route: '/admin' }],
      },
    ],
  },
  {
    id: 'OPERATIONS',
    name: 'Purchase, Inventory & Accounts',
    keywords: [
      'purchase', 'vendor', 'supplier', 'inventory', 'stock', 'store',
      'accounts', 'bank', 'cash', 'cheque', 'expense', 'income', 'report',
    ],
    routes: [
      '/purchase',
      '/purchase/orders',
      '/purchase/inward',
      '/vendors',
      '/inventory',
      '/accounts',
      '/reports',
      '/products',
      '/expenses',
      '/expense-income',
      '/payment',
    ],
    overview:
      'Manage Vendors, Purchase Orders, Store Inventory, Bank & Cash ledgers, Expense/Income vouchers, Cheques, and Financial Reports.',
    howToUse: [
      'Manage suppliers under Supply Chain & Vendors (/vendors) and raise POs under Purchase Orders (/purchase/orders).',
      'Track material stock and GRN inward movement in Inventory (/inventory) and Purchase Inward (/purchase/inward).',
      'Record Bank/Cash receipts, Expenses, and Cheque status inside Accounts (/accounts).',
    ],
    quickQuestions: [
      'How do I raise a Purchase Order for a vendor?',
      'How do I check Inventory stock levels?',
      'Where are Bank, Cash, and Cheque workflows located?',
    ],
    faqs: [
      {
        patterns: ['purchase', 'po', 'vendor', 'supplier'],
        question: 'How do Purchase Orders & Vendors work?',
        answer:
          'Open Purchase Orders (/purchase/orders) or Supply Chain & Vendors (/vendors) to add vendors, create POs with material items and GST, and track delivery status.',
        actions: [
          { label: 'Open Purchase Orders', route: '/purchase/orders' },
          { label: 'Open Vendors', route: '/vendors' },
        ],
      },
      {
        patterns: ['account', 'bank', 'cash', 'cheque', 'voucher'],
        question: 'How do I manage Bank, Cash & Cheques?',
        answer:
          'Open Accounts & Finance (/accounts) or access the Bank & Cash and Expense/Income tabs inside Sales & Marketing Portal to log transactions, pay invoices, and manage cheques.',
        actions: [{ label: 'Open Accounts', route: '/accounts' }],
      },
    ],
  },
  {
    id: 'GENERAL',
    name: 'SAARK ERP Navigation & Appearance',
    keywords: [
      'dark', 'white', 'light', 'theme', 'mode', 'screen', 'screen view',
      'dashboard', 'logout', 'biometric', 'help', 'how to use', 'erp',
    ],
    routes: ['/dashboard', '/'],
    overview:
      'Navigate across authorized SAARK ERP modules, switch between Dark and White Screen Mode anytime, check live Notifications, and ask the AI Help Assistant via Voice or Text.',
    howToUse: [
      'Use "White View" / "Dark View" in the top bar (or inside the mobile menu drawer) to switch screen theme across the system.',
      'Click the Bell icon in the top bar to view task assignments, blocker alerts, and today\'s birthdays.',
      'Tap "Back to Dashboard" when inside a module to switch to another module.',
      'Click "AI Help" anytime to ask questions in English or Marathi by typing or speaking.',
    ],
    quickQuestions: [
      'Give me my today ERP briefing & pending work',
      'How do I switch between Dark and White screen mode?',
      'What can I do in Sales & Marketing vs Task Manager?',
    ],
    faqs: [
      {
        patterns: ['dark', 'white', 'light', 'theme', 'mode', 'screen'],
        question: 'How do I switch between Dark and White Mode?',
        answer:
          'Click the "White View" / "Dark View" toggle button in the top header bar (also available on the Login screen, HR, Production, Sales portals, and inside the Mobile Drawer). Your preference saves automatically.',
        actions: [{ label: 'Open Dashboard', route: '/dashboard' }],
      },
    ],
  },
];

@Injectable()
export class AssistantService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly assistantActions: AssistantActionsService,
  ) {}

  resolveLanguage(language?: string, question?: string): AssistantLanguage {
    const explicit = (language || '').trim().toLowerCase();
    if (explicit === 'mr' || explicit === 'mr-in' || explicit === 'marathi') {
      return 'mr';
    }
    const q = (question || '').trim();
    if (/[\u0900-\u097F]/.test(q)) {
      return 'mr';
    }
    const lower = q.toLowerCase();
    if (
      /\b(marathi|kase|kasa|kashi|sanga|sang|mahiti|madat|baddal|karayche|karaycha|banvayche|kiti|ahet|ahe|dakhav)\b/.test(
        lower,
      )
    ) {
      return 'mr';
    }
    return 'en';
  }

  private isAdminUser(user?: any): boolean {
    const roles: string[] = Array.isArray(user?.roles) ? user.roles : [];
    return roles.some((r) => {
      const u = String(r).toUpperCase();
      return u === 'ROLE_ADMIN' || u === 'ADMIN' || u === 'SUPER_ADMIN';
    });
  }

  private userHasModule(user: any, moduleId: string): boolean {
    if (!user) return true;
    if (this.isAdminUser(user)) return true;
    if (moduleId === 'GENERAL' || moduleId === 'TASKS') return true;

    const assigned: string[] = Array.isArray(user.assignedModules)
      ? user.assignedModules.map((m: any) => String(m).toUpperCase())
      : [];
    if (assigned.includes('ALL') || assigned.includes('ADMINISTRATION')) {
      return true;
    }

    switch (moduleId) {
      case 'SALES':
        return assigned.some((m) =>
          ['SALES', 'CRM', 'CUSTOMERS', 'SALES_MARKETING'].includes(m),
        );
      case 'PRODUCTION':
        return assigned.some((m) =>
          ['PRODUCTION', 'PROJECTS', 'NPD', 'ENGINEERING'].includes(m),
        );
      case 'HR':
        return assigned.some((m) => ['HR', 'STAFF', 'ATTENDANCE'].includes(m));
      case 'ADMIN':
        return assigned.some((m) => ['ADMIN', 'ADMINISTRATION'].includes(m));
      case 'OPERATIONS':
        return assigned.some((m) =>
          ['PURCHASE', 'VENDORS', 'INVENTORY', 'ACCOUNTS', 'REPORTS'].includes(m),
        );
      default:
        return true;
    }
  }

  private filterAllowedActions(
    actions: AssistantActionLink[],
    user?: any,
  ): AssistantActionLink[] {
    if (!user || this.isAdminUser(user)) return actions;
    return actions.filter((a) => {
      const ownerMod = this.resolveModuleFromRouteOrHint(a.route).id;
      return this.userHasModule(user, ownerMod);
    });
  }

  resolveModuleFromRouteOrHint(
    currentRoute?: string,
    moduleHint?: string,
  ): AssistantModuleGuide {
    const hint = (moduleHint || '').trim().toUpperCase();
    if (hint) {
      const exact = ERP_MODULES.find((m) => m.id === hint);
      if (exact) return exact;
    }

    const route = (currentRoute || '').toLowerCase().split('?')[0];
    if (route) {
      const byRoute = ERP_MODULES.find((m) =>
        m.routes.some((r) => r !== '/' && route.startsWith(r)),
      );
      if (byRoute) return byRoute;
    }

    return ERP_MODULES.find((m) => m.id === 'GENERAL')!;
  }

  private getLocalizedModuleView(
    mod: AssistantModuleGuide,
    lang: AssistantLanguage,
    user?: any,
  ) {
    if (lang === 'mr' && MARATHI_MODULES[mod.id]) {
      const mr = MARATHI_MODULES[mod.id];
      return {
        id: mod.id,
        name: mr.name,
        keywords: [...mod.keywords, ...mr.keywords],
        overview: mr.overview,
        howToUse: mr.howToUse,
        quickQuestions: mr.quickQuestions,
        faqs: mr.faqs,
        actions: this.filterAllowedActions(mr.actions, user),
      };
    }
    return {
      id: mod.id,
      name: mod.name,
      keywords: mod.keywords,
      overview: mod.overview,
      howToUse: mod.howToUse,
      quickQuestions: mod.quickQuestions,
      faqs: mod.faqs,
      actions: this.filterAllowedActions(this.pickActionsForModule(mod), user),
    };
  }

  private getIstDates() {
    const nowUtc = Date.now();
    const istOffsetMs = 330 * 60 * 1000;
    const istToday = new Date(nowUtc + istOffsetMs);
    const istYesterday = new Date(nowUtc + istOffsetMs - 86400 * 1000);
    return {
      todayStr: istToday.toISOString().slice(0, 10),
      yesterdayStr: istYesterday.toISOString().slice(0, 10),
      now: new Date(),
    };
  }

  async getLiveSummary(user?: any, language?: string) {
    const lang = this.resolveLanguage(language);
    const isMr = lang === 'mr';
    const isAdmin = this.isAdminUser(user);
    const staffId: string | undefined = user?.staffId;
    const userId: string | undefined = user?.id;
    const { todayStr, yesterdayStr, now } = this.getIstDates();

    const chips: AssistantLiveChip[] = [];

    const taskWhere: any = {
      status: { notIn: ['COMPLETED', 'CANCELLED'] },
    };
    if (!isAdmin) {
      if (staffId) {
        taskWhere.assigneeStaffId = staffId;
      } else {
        taskWhere.id = '__none__';
      }
    }

    const canSales = this.userHasModule(user, 'SALES');
    const canProd = this.userHasModule(user, 'PRODUCTION');
    const canHr = isAdmin || this.userHasModule(user, 'HR');

    try {
      const [
        openTasksCount,
        overdueTasksCount,
        blockerCandidateTasks,
        dailyToday,
        dailyYesterday,
        unreadNotifs,
        openLeadsCount,
        pendingFollowUpsCount,
        openQuotationsCount,
        activePanelsCount,
        pendingLeavesCount,
        lockedUsersCount,
      ] = await Promise.all([
        this.prisma.task.count({ where: taskWhere }).catch(() => 0),
        this.prisma.task
          .count({ where: { ...taskWhere, dueDate: { lt: now } } })
          .catch(() => 0),
        staffId
          ? this.prisma.task
              .findMany({
                where: {
                  status: { notIn: ['COMPLETED', 'CANCELLED'] },
                  blockerMemberIdsJson: { contains: staffId },
                },
                select: { id: true },
              })
              .catch(() => [])
          : Promise.resolve([]),
        userId
          ? this.prisma.dailyWorkLog
              .findUnique({
                where: { userId_workDate: { userId, workDate: todayStr } },
                select: { id: true, status: true },
              })
              .catch(() => null)
          : Promise.resolve(null),
        userId
          ? this.prisma.dailyWorkLog
              .findUnique({
                where: { userId_workDate: { userId, workDate: yesterdayStr } },
                select: { id: true },
              })
              .catch(() => null)
          : Promise.resolve(null),
        userId
          ? this.prisma.notification
              .count({ where: { userId, isRead: false } })
              .catch(() => 0)
          : Promise.resolve(0),
        canSales
          ? this.prisma.lead
              .count({
                where: {
                  status: { notIn: ['WON', 'LOST', 'DISQUALIFIED'] },
                  ...(isAdmin || !staffId ? {} : { assignedStaffId: staffId }),
                },
              })
              .catch(() => 0)
          : Promise.resolve(0),
        canSales
          ? this.prisma.crmFollowUp
              .count({
                where: {
                  status: { in: ['PENDING', 'OVERDUE'] },
                  ...(isAdmin || !staffId ? {} : { assignedStaffId: staffId }),
                },
              })
              .catch(() => 0)
          : Promise.resolve(0),
        canSales
          ? this.prisma.quotation
              .count({
                where: {
                  status: { in: ['DRAFT', 'PENDING_APPROVAL', 'SENT'] },
                  ...(isAdmin || !staffId ? {} : { assignedStaffId: staffId }),
                },
              })
              .catch(() => 0)
          : Promise.resolve(0),
        canProd
          ? this.prisma.panelSpecification
              .count({ where: { status: { in: ['DRAFT', 'APPROVED', 'IN_PRODUCTION'] } } })
              .catch(() => 0)
          : Promise.resolve(0),
        canHr
          ? this.prisma.leaveRequest
              .count({ where: { status: 'PENDING' } })
              .catch(() => 0)
          : Promise.resolve(0),
        canHr
          ? this.prisma.user
              .count({ where: { isIdleLocked: true } })
              .catch(() => 0)
          : Promise.resolve(0),
      ]);

      const blockedCount = blockerCandidateTasks.length;

      chips.push({
        id: 'tasks',
        label: isMr ? 'प्रलंबित टास्क' : 'Pending Tasks',
        value: `${openTasksCount}`,
        prompt: isMr ? 'माझे प्रलंबित टास्क दाखवा' : 'Show my pending and overdue tasks',
        route: '/tasks',
        tone: overdueTasksCount > 0 ? 'red' : 'blue',
      });

      if (blockedCount > 0) {
        chips.push({
          id: 'blockers',
          label: isMr ? 'ब्लॉकर टास्क' : 'Blocker Tags',
          value: `${blockedCount}`,
          prompt: isMr ? 'मी कोणत्या टास्कचा ब्लॉकर आहे?' : 'Which tasks am I blocking?',
          route: '/tasks',
          tone: 'red',
        });
      }

      chips.push({
        id: 'daily-work',
        label: isMr ? 'आजचे दैनिक काम' : 'Daily Work Today',
        value: dailyToday
          ? (isMr ? 'भरले आहे' : 'Submitted')
          : (isMr ? 'प्रलंबित' : 'Pending'),
        prompt: isMr
          ? 'माझे आजचे आणि कालचे दैनिक काम स्टेटस सांगा'
          : 'Did I submit my daily work today?',
        route: '/tasks?tab=daily',
        tone: dailyToday ? 'green' : 'orange',
      });

      if (unreadNotifs > 0) {
        chips.push({
          id: 'notifications',
          label: isMr ? 'नवीन अलर्ट' : 'Unread Alerts',
          value: `${unreadNotifs}`,
          prompt: isMr ? 'माझे ताजे नोटिफिकेशन्स दाखवा' : 'Show my unread notifications',
          route: '/tasks',
          tone: 'orange',
        });
      }

      if (canSales) {
        chips.push({
          id: 'sales-leads',
          label: isMr ? 'सक्रिय लीड्स' : 'Open Leads',
          value: `${openLeadsCount}`,
          prompt: isMr
            ? 'माझे सक्रिय लीड्स, फॉलोअप आणि कोटेशन दाखवा'
            : 'Show my open leads, follow-ups and quotations',
          route: '/crm/leads',
          tone: 'blue',
        });
      }

      if (canProd && activePanelsCount > 0) {
        chips.push({
          id: 'production-panels',
          label: isMr ? 'प्रॉडक्शन पॅनेल्स' : 'Active Panels',
          value: `${activePanelsCount}`,
          prompt: isMr
            ? 'प्रॉडक्शन पॅनेल स्टेटस दाखवा'
            : 'Show active production panels',
          route: '/production/specs',
          tone: 'blue',
        });
      }

      if (canHr && (pendingLeavesCount > 0 || lockedUsersCount > 0)) {
        chips.push({
          id: 'hr-approvals',
          label: isMr ? 'HR प्रलंबित' : 'HR Pending',
          value: `${pendingLeavesCount + lockedUsersCount}`,
          prompt: isMr
            ? 'HR प्रलंबित रजा आणि लॉक अकाउंट्स दाखवा'
            : 'Show pending HR leave approvals and locked accounts',
          route: '/hr',
          tone: lockedUsersCount > 0 ? 'red' : 'orange',
        });
      }

      return {
        language: lang,
        chips,
        metrics: {
          openTasksCount,
          overdueTasksCount,
          blockedCount,
          dailyWorkSubmittedToday: Boolean(dailyToday),
          dailyWorkMissedYesterday: !dailyYesterday,
          unreadNotifications: unreadNotifs,
          openLeadsCount,
          pendingFollowUpsCount,
          openQuotationsCount,
          activePanelsCount,
          pendingLeavesCount,
          lockedUsersCount,
        },
      };
    } catch {
      return { language: lang, chips: [], metrics: {} };
    }
  }

  getModuleContext(
    currentRoute?: string,
    moduleHint?: string,
    language?: string,
    user?: any,
  ) {
    const lang = this.resolveLanguage(language);
    const activeRaw = this.resolveModuleFromRouteOrHint(
      currentRoute,
      moduleHint,
    );
    const active = this.getLocalizedModuleView(activeRaw, lang, user);
    const allowedModules = ERP_MODULES.filter((m) =>
      this.userHasModule(user, m.id),
    );
    return {
      language: lang,
      activeModule: {
        id: active.id,
        name: active.name,
        overview: active.overview,
        howToUse: active.howToUse,
        quickQuestions: active.quickQuestions,
      },
      modules: (allowedModules.length > 0 ? allowedModules : ERP_MODULES).map(
        (m) => {
          const loc = this.getLocalizedModuleView(m, lang, user);
          return {
            id: loc.id,
            name: loc.name,
            quickQuestions: loc.quickQuestions,
          };
        },
      ),
    };
  }

  private async tryLiveErpQuery(params: {
    q: string;
    lang: AssistantLanguage;
    user?: any;
  }): Promise<AssistantAskResult | null> {
    const { q, lang, user } = params;
    const isMr = lang === 'mr';
    const isAdmin = this.isAdminUser(user);
    const staffId: string | undefined = user?.staffId;
    const userId: string | undefined = user?.id;
    const { todayStr, yesterdayStr, now } = this.getIstDates();

    // 1) Daily Briefing / Summary
    if (
      /\b(briefing|summary|status today|today summary|my overview|report today)\b/.test(
        q,
      ) ||
      q.includes('सारांश') ||
      q.includes('आजचा अहवाल') ||
      q.includes('आजची माहिती')
    ) {
      const live = await this.getLiveSummary(user, lang);
      const m: any = live.metrics || {};
      const lines = isMr
        ? [
            `नमस्कार ${user?.fullName || ''}, तुमचा आजचा SAARK ERP सारांश (${todayStr}):`,
            `1. प्रलंबित टास्क: ${m.openTasksCount ?? 0} (उशीर झालेले: ${m.overdueTasksCount ?? 0})`,
            `2. ब्लॉकर टॅग्स: ${m.blockedCount ?? 0}`,
            `3. आजचे दैनिक काम: ${m.dailyWorkSubmittedToday ? 'सबमिट केले आहे' : 'अजून बाकी आहे (संध्या. ६:०० वाजेपूर्वी भरा)'}`,
            `4. न वाचलेली नोटिफिकेशन्स: ${m.unreadNotifications ?? 0}`,
          ]
        : [
            `Hello ${user?.fullName || ''}, here is your live SAARK ERP briefing (${todayStr}):`,
            `1. Open Tasks: ${m.openTasksCount ?? 0} (${m.overdueTasksCount ?? 0} overdue)`,
            `2. Tasks you are blocking: ${m.blockedCount ?? 0}`,
            `3. Today's Daily Work: ${m.dailyWorkSubmittedToday ? 'Submitted' : 'Pending (submit before 6:00 PM cutoff)'}`,
            `4. Unread Notifications: ${m.unreadNotifications ?? 0}`,
          ];

      if (this.userHasModule(user, 'SALES')) {
        lines.push(
          isMr
            ? `5. सेल्स: ${m.openLeadsCount ?? 0} सक्रिय लीड्स, ${m.pendingFollowUpsCount ?? 0} प्रलंबित फॉलोअप, ${m.openQuotationsCount ?? 0} कोटेशन्स`
            : `5. Sales CRM: ${m.openLeadsCount ?? 0} open leads, ${m.pendingFollowUpsCount ?? 0} pending follow-ups, ${m.openQuotationsCount ?? 0} active quotations`,
        );
      }

      const actions = this.filterAllowedActions(
        [
          {
            label: isMr ? 'टास्क मॅनेजर उघडा' : 'Open Task Manager',
            route: '/tasks',
          },
          {
            label: isMr ? 'माझे दैनिक काम उघडा' : 'Open My Daily Work',
            route: '/tasks?tab=daily',
          },
          ...(this.userHasModule(user, 'SALES')
            ? [
                {
                  label: isMr ? 'CRM लीड्स उघडा' : 'Open CRM Leads',
                  route: '/crm/leads',
                },
              ]
            : []),
        ],
        user,
      );

      const answer = lines.join('\n');
      return {
        moduleId: 'GENERAL',
        moduleName: isMr ? 'आजचा थेट ERP सारांश' : 'Live Daily ERP Briefing',
        language: lang,
        answer,
        spokenSummary: this.toSpokenSummary(answer),
        steps: isMr
          ? [
              'उशीर झालेले टास्क आणि ब्लॉकर प्राधान्याने पूर्ण करा.',
              'संध्याकाळी ५:४५ ते ६:०० दरम्यान My Daily Work नक्की भरा.',
            ]
          : [
              'Clear any overdue or blocked tasks first.',
              'Submit My Daily Work between 5:45 PM and 6:00 PM.',
            ],
        actions,
        followUpQuestions: isMr
          ? ['माझे प्रलंबित टास्क दाखवा', 'माझे सक्रिय लीड्स दाखवा']
          : [
              'Show my pending and overdue tasks',
              'Show my open leads and follow-ups',
            ],
        source: 'live_erp',
      };
    }

    // 2) Live Pending / Overdue / Blocked Tasks Query
    if (
      /\b(my task|my pending|pending task|overdue task|which task|blocking|blocked|tasks due|list task|show task)\b/.test(
        q,
      ) ||
      ((q.includes('टास्क') || q.includes('task')) &&
        (q.includes('दाखवा') ||
          q.includes('कोणते') ||
          q.includes('बाकी') ||
          q.includes('प्रलंबित') ||
          q.includes('ब्लॉकर') ||
          q.includes('किती') ||
          q.includes('show') ||
          q.includes('list') ||
          q.includes('pending') ||
          q.includes('overdue') ||
          q.includes('blocker')))
    ) {
      const wantsBlocker =
        q.includes('blocking') ||
        q.includes('ब्लॉकर') ||
        q.includes('blocker');
      const taskWhere: any = wantsBlocker && staffId
        ? {
            status: { notIn: ['COMPLETED', 'CANCELLED'] },
            blockerMemberIdsJson: { contains: staffId },
          }
        : {
            status: { notIn: ['COMPLETED', 'CANCELLED'] },
            ...(isAdmin
              ? {}
              : staffId
                ? { assigneeStaffId: staffId }
                : { id: '__none__' }),
          };

      const tasks = await this.prisma.task
        .findMany({
          where: taskWhere,
          orderBy: [{ dueDate: 'asc' }, { createdAt: 'desc' }],
          take: 5,
          select: {
            id: true,
            taskNumber: true,
            title: true,
            priority: true,
            status: true,
            dueDate: true,
            assignee: { select: { fullName: true } },
          },
        })
        .catch(() => []);

      if (tasks.length === 0) {
        const answer = isMr
          ? 'सध्या तुमच्यासाठी कोणतेही प्रलंबित किंवा ब्लॉकर टास्क बाकी नाहीत.'
          : 'You currently have 0 open or matching pending tasks.';
        return {
          moduleId: 'TASKS',
          moduleName: isMr ? MARATHI_MODULES.TASKS.name : 'Task Manager & My Daily Work',
          language: lang,
          answer,
          spokenSummary: answer,
          steps: [],
          actions: [{ label: isMr ? 'टास्क मॅनेजर उघडा' : 'Open Task Manager', route: '/tasks' }],
          followUpQuestions: isMr
            ? ['आजचे दैनिक काम भरले का?']
            : ['Did I submit my daily work today?'],
          source: 'live_erp',
        };
      }

      const taskLines = tasks.map((t, idx) => {
        const overdue = t.dueDate && t.dueDate < now ? (isMr ? ' [उशीर]' : ' [OVERDUE]') : '';
        const who = t.assignee?.fullName ? ` (${t.assignee.fullName})` : '';
        return `${idx + 1}. ${t.taskNumber}: ${t.title} — ${t.priority} • ${t.status}${overdue}${who}`;
      });
      const header = isMr
        ? `${wantsBlocker ? 'तुम्ही ब्लॉकर असलेले' : 'तुमचे प्रलंबित'} टास्क (${tasks.length}):`
        : `${wantsBlocker ? 'Tasks you are blocking' : 'Open tasks'} (${tasks.length} shown):`;
      const answer = `${header}\n${taskLines.join('\n')}`;

      return {
        moduleId: 'TASKS',
        moduleName: isMr ? MARATHI_MODULES.TASKS.name : 'Task Manager & My Daily Work',
        language: lang,
        answer,
        spokenSummary: this.toSpokenSummary(answer),
        steps: tasks.slice(0, 3).map((t) => `${t.taskNumber}: ${t.title}`),
        actions: [
          { label: `${tasks[0].taskNumber}`, route: `/tasks/${tasks[0].id}` },
          { label: isMr ? 'सर्व टास्क पहा' : 'Open Task Manager', route: '/tasks' },
        ],
        followUpQuestions: isMr
          ? ['Drag & Drop वापरून असाईन कसे करायचे?']
          : ['How do I use Drag & Drop Assign or Blocker?'],
        source: 'live_erp',
      };
    }

    // 3) Live Daily Work Status Check
    if (
      /\b(did i submit|daily work status|today work status|yesterday work)\b/.test(
        q,
      ) ||
      ((q.includes('दैनिक') || q.includes('daily')) &&
        (q.includes('भरले') ||
          q.includes('स्टेटस') ||
          q.includes('submitted') ||
          q.includes('status') ||
          q.includes('check')))
    ) {
      const [todayLog, yesterdayLog] = userId
        ? await Promise.all([
            this.prisma.dailyWorkLog
              .findUnique({
                where: { userId_workDate: { userId, workDate: todayStr } },
              })
              .catch(() => null),
            this.prisma.dailyWorkLog
              .findUnique({
                where: { userId_workDate: { userId, workDate: yesterdayStr } },
              })
              .catch(() => null),
          ])
        : [null, null];

      const answer = isMr
        ? `दैनिक काम स्टेटस (${user?.fullName || ''}):\n• आज (${todayStr}): ${todayLog ? `सबमिट केले आहे (${todayLog.status})` : 'अजून सबमिट केलेले नाही — संध्या. ६:०० वाजेपूर्वी भरा.'}\n• काल (${yesterdayStr}): ${yesterdayLog ? `सबमिट केले आहे (${yesterdayLog.status})` : 'मागील दिवसाची नोंद बाकी आहे (Previous Day मधून भरता येईल).'}`
        : `Daily Work status (${user?.fullName || ''}):\n• Today (${todayStr}): ${todayLog ? `Submitted (${todayLog.status})` : 'Not submitted yet — please submit before 6:00 PM.'}\n• Yesterday (${yesterdayStr}): ${yesterdayLog ? `Submitted (${yesterdayLog.status})` : 'Missing entry (can be backfilled via Previous Day tab).'}`;

      return {
        moduleId: 'TASKS',
        moduleName: isMr ? MARATHI_MODULES.TASKS.name : 'Task Manager & My Daily Work',
        language: lang,
        answer,
        spokenSummary: this.toSpokenSummary(answer),
        steps: isMr
          ? ['My Daily Work उघडा आणि आजचे काम व उद्याचे नियोजन लिहा.']
          : ['Open My Daily Work to submit or backfill entries.'],
        actions: [
          {
            label: isMr ? 'माझे दैनिक काम उघडा' : 'Open My Daily Work',
            route: '/tasks?tab=daily',
          },
        ],
        followUpQuestions: isMr
          ? ['५:४५ चा अलार्म कसा काम करतो?']
          : ['How does My Daily Work and the 5:45-6:00 PM alarm work?'],
        source: 'live_erp',
      };
    }

    // 4) Live Unread Notifications
    if (
      /\b(unread notification|my notification|latest alert|show alert)\b/.test(
        q,
      ) ||
      ((q.includes('नोटिफिकेशन') || q.includes('अलर्ट')) &&
        (q.includes('दाखवा') || q.includes('माझे') || q.includes('ताजे')))
    ) {
      const notifs = userId
        ? await this.prisma.notification
            .findMany({
              where: { userId, isRead: false },
              orderBy: { createdAt: 'desc' },
              take: 5,
            })
            .catch(() => [])
        : [];
      const answer =
        notifs.length === 0
          ? isMr
            ? 'तुमच्यासाठी कोणतेही न वाचलेले नोटिफिकेशन नाही.'
            : 'You have 0 unread notifications right now.'
          : (isMr
              ? `न वाचलेली नोटिफिकेशन्स (${notifs.length}):\n`
              : `Latest unread notifications (${notifs.length}):\n`) +
            notifs
              .map((n, i) => `${i + 1}. ${n.title}: ${n.message}`)
              .join('\n');

      return {
        moduleId: 'TASKS',
        moduleName: isMr ? 'ताजे नोटिफिकेशन्स' : 'Unread Notifications',
        language: lang,
        answer,
        spokenSummary: this.toSpokenSummary(answer),
        steps: [],
        actions: [{ label: isMr ? 'टास्क मॅनेजर उघडा' : 'Open Task Manager', route: '/tasks' }],
        followUpQuestions: [],
        source: 'live_erp',
      };
    }

    // 5) Live Sales Data Query (RBAC checked)
    if (
      /\b(my lead|open lead|how many lead|show lead|list lead|pending follow|my quotation|active quotation|sales status)\b/.test(
        q,
      ) ||
      ((q.includes('लीड') || q.includes('कोटेशन') || q.includes('फॉलोअप')) &&
        (q.includes('दाखवा') ||
          q.includes('किती') ||
          q.includes('माझे') ||
          q.includes('सक्रिय') ||
          q.includes('स्टेटस')))
    ) {
      if (!this.userHasModule(user, 'SALES')) {
        const denied = isMr
          ? 'तुमच्या खात्यासाठी Sales & Marketing मॉड्यूल परवानगी नाही. कृपया Admin कडून परवानगी घ्या.'
          : 'Your account does not currently have Sales & Marketing access. Contact your Administrator.';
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

      const scopeWhere = isAdmin || !staffId ? {} : { assignedStaffId: staffId };
      const [leads, followUpsCount, quotesCount] = await Promise.all([
        this.prisma.lead
          .findMany({
            where: {
              ...scopeWhere,
              status: { notIn: ['WON', 'LOST', 'DISQUALIFIED'] },
            },
            orderBy: { createdAt: 'desc' },
            take: 4,
            select: {
              leadNumber: true,
              companyName: true,
              status: true,
              priority: true,
            },
          })
          .catch(() => []),
        this.prisma.crmFollowUp
          .count({
            where: {
              ...scopeWhere,
              status: { in: ['PENDING', 'OVERDUE'] },
            },
          })
          .catch(() => 0),
        this.prisma.quotation
          .count({
            where: {
              ...scopeWhere,
              status: { in: ['DRAFT', 'PENDING_APPROVAL', 'SENT'] },
            },
          })
          .catch(() => 0),
      ]);

      const leadList =
        leads.length > 0
          ? '\n' +
            leads
              .map(
                (l, i) =>
                  `${i + 1}. ${l.leadNumber} • ${l.companyName} (${l.status}, ${l.priority})`,
              )
              .join('\n')
          : '';
      const answer = isMr
        ? `सेल्स थेट माहिती: सक्रिय लीड्स (${leads.length} दाखवले), प्रलंबित फॉलोअप: ${followUpsCount}, सक्रिय कोटेशन्स: ${quotesCount}.${leadList}`
        : `Live Sales CRM snapshot: Open leads (${leads.length} recent shown), Pending follow-ups: ${followUpsCount}, Active quotations: ${quotesCount}.${leadList}`;

      return {
        moduleId: 'SALES',
        moduleName: isMr ? MARATHI_MODULES.SALES.name : 'Sales & Marketing / CRM',
        language: lang,
        answer,
        spokenSummary: this.toSpokenSummary(answer),
        steps: isMr
          ? ['CRM -> Leads मध्ये लीड अपडेट करा.', 'CRM -> Quotations मधून GST कोटेशन पाठवा.']
          : ['Update lead stage in CRM -> Leads.', 'Send GST quotes in CRM -> Quotations.'],
        actions: [
          { label: isMr ? 'CRM लीड्स उघडा' : 'Open CRM Leads', route: '/crm/leads' },
          { label: isMr ? 'फॉलोअप उघडा' : 'Open Follow-Ups', route: '/crm/follow-ups' },
        ],
        followUpQuestions: isMr
          ? ['जीएसटी कोटेशन कसे तयार करायचे?']
          : ['How do I create a GST Quotation?'],
        source: 'live_erp',
      };
    }

    // 6) Live HR / Admin Query (RBAC strict)
    if (
      /\b(pending leaves?|locked accounts?|locked users?|hr approvals?|how many leaves?)\b/.test(
        q,
      ) ||
      ((q.includes('रजा') || q.includes('लॉक')) &&
        (q.includes('दाखवा') || q.includes('किती') || q.includes('प्रलंबित')))
    ) {
      if (!isAdmin && !this.userHasModule(user, 'HR')) {
        const denied = isMr
          ? 'HR व लॉक अकाउंट्सची कंपनी-व्यापी माहिती फक्त HR किंवा Admin पाहू शकतात.'
          : 'Organization-wide HR approvals and locked accounts are restricted to HR and Admin roles.';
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

      const [pendingLeaves, lockedUsers] = await Promise.all([
        this.prisma.leaveRequest.count({ where: { status: 'PENDING' } }).catch(() => 0),
        this.prisma.user
          .findMany({
            where: { isIdleLocked: true },
            select: { username: true, fullName: true },
            take: 5,
          })
          .catch(() => []),
      ]);
      const answer = isMr
        ? `HR थेट स्थिती: प्रलंबित रजा अर्ज: ${pendingLeaves}, निष्क्रिय लॉक अकाउंट्स: ${lockedUsers.length}${lockedUsers.length > 0 ? ' (' + lockedUsers.map((u) => u.fullName).join(', ') + ')' : ''}.`
        : `Live HR status: Pending Leave Requests: ${pendingLeaves}, Idle-Locked Accounts: ${lockedUsers.length}${lockedUsers.length > 0 ? ' (' + lockedUsers.map((u) => u.fullName).join(', ') + ')' : ''}.`;

      return {
        moduleId: 'HR',
        moduleName: isMr ? MARATHI_MODULES.HR.name : 'Human Resources & Attendance',
        language: lang,
        answer,
        spokenSummary: this.toSpokenSummary(answer),
        steps: [],
        actions: [{ label: isMr ? 'HR मॉड्यूल उघडा' : 'Open HR Module', route: '/hr' }],
        followUpQuestions: [],
        source: 'live_erp',
      };
    }

    return null;
  }

  async ask(params: {
    question: string;
    currentRoute?: string;
    moduleContext?: string;
    language?: string;
    history?: AssistantHistoryTurn[];
    user?: any;
  }): Promise<AssistantAskResult> {
    const rawQuestion = (params.question || '').trim();
    const q = rawQuestion.toLowerCase();
    const lang = this.resolveLanguage(params.language, rawQuestion);
    const contextGuide = this.resolveModuleFromRouteOrHint(
      params.currentRoute,
      params.moduleContext,
    );

    if (!rawQuestion) {
      return this.buildGuideResponse(
        contextGuide,
        'knowledge_engine',
        lang,
        params.user,
      );
    }

    // 0) Try Advanced AI Commands: Smart Cross-ERP Search, Analytics, Create Task, Daily Work, Create Lead
    const advancedResult = await this.assistantActions.tryHandleAdvancedIntent({
      rawQuestion,
      q,
      lang,
      user: params.user,
      isAdmin: this.isAdminUser(params.user),
      canSales: this.userHasModule(params.user, 'SALES'),
      canProduction: this.userHasModule(params.user, 'PRODUCTION'),
    });
    if (advancedResult) {
      return advancedResult;
    }

    // 1) Try Live ERP Database Intelligence (RBAC-enforced)
    const liveAnswer = await this.tryLiveErpQuery({
      q,
      lang,
      user: params.user,
    });
    if (liveAnswer) {
      return liveAnswer;
    }

    // 2) Score modules by keyword hits (+ boost active route/context module slightly)
    let bestModule = contextGuide;
    let bestModuleScore = this.scoreModule(q, contextGuide, lang) + 0.5;
    for (const mod of ERP_MODULES) {
      const sc = this.scoreModule(q, mod, lang);
      if (sc > bestModuleScore) {
        bestModuleScore = sc;
        bestModule = mod;
      }
    }

    const activeView = this.getLocalizedModuleView(
      bestModule,
      lang,
      params.user,
    );

    // 3) Optional external LLM enrichment (Gemini OR OpenAI) with live ERP snapshot + conversation history
    const geminiKey = process.env.GEMINI_API_KEY?.trim();
    const openAiKey = process.env.OPENAI_API_KEY?.trim();
    if (geminiKey || openAiKey) {
      const liveSnapshot = await this.getLiveSummary(params.user, lang);
      const llmReply = geminiKey
        ? await this.tryGeminiReply(
            geminiKey,
            rawQuestion,
            bestModule,
            params.user,
            lang,
            params.history || [],
            liveSnapshot.metrics,
          )
        : await this.tryOpenAiReply(
            openAiKey!,
            rawQuestion,
            bestModule,
            params.user,
            lang,
            params.history || [],
            liveSnapshot.metrics,
          );
      if (llmReply) {
        return {
          moduleId: activeView.id,
          moduleName: activeView.name,
          language: lang,
          answer: llmReply,
          spokenSummary: this.toSpokenSummary(llmReply),
          steps: activeView.howToUse.slice(0, 4),
          actions: activeView.actions,
          followUpQuestions: activeView.quickQuestions.slice(0, 3),
          source: 'llm',
        };
      }
    }

    // 4) Score FAQ matches inside bestModule (and cross-module fallback)
    let bestFaq:
      | {
          module: AssistantModuleGuide;
          faq: {
            patterns: string[];
            question: string;
            answer: string;
            actions?: AssistantActionLink[];
          };
          score: number;
        }
      | undefined;

    for (const mod of ERP_MODULES) {
      const loc = this.getLocalizedModuleView(mod, lang, params.user);
      for (const faq of loc.faqs) {
        let score = 0;
        for (const p of faq.patterns) {
          if (q.includes(p.toLowerCase())) {
            score += mod.id === bestModule.id ? 3 : 2;
          }
        }
        const faqWords = faq.question
          .toLowerCase()
          .split(/[\s,?.!()\/\-]+/)
          .filter((w) => w.length > 3);
        for (const w of faqWords) {
          if (q.includes(w)) score += 0.5;
        }
        if (score > (bestFaq?.score ?? 0)) {
          bestFaq = { module: mod, faq, score };
        }
      }
    }

    if (bestFaq && bestFaq.score >= 2) {
      const loc = this.getLocalizedModuleView(
        bestFaq.module,
        lang,
        params.user,
      );
      const ans = bestFaq.faq.answer;
      const filteredFaqActions = bestFaq.faq.actions
        ? this.filterAllowedActions(bestFaq.faq.actions, params.user)
        : loc.actions;
      return {
        moduleId: loc.id,
        moduleName: loc.name,
        language: lang,
        answer: ans,
        spokenSummary: this.toSpokenSummary(ans),
        steps: loc.howToUse.slice(0, 4),
        actions: filteredFaqActions,
        followUpQuestions: loc.quickQuestions
          .filter((fq) => fq !== bestFaq!.faq.question)
          .slice(0, 3),
        source: 'knowledge_engine',
      };
    }

    // 5) Broad module overview ("how to use sales", "help me with tasks", etc.)
    return this.buildGuideResponse(
      bestModule,
      'knowledge_engine',
      lang,
      params.user,
    );
  }

  private scoreModule(
    q: string,
    mod: AssistantModuleGuide,
    lang: AssistantLanguage,
  ): number {
    const loc = this.getLocalizedModuleView(mod, lang);
    let score = 0;
    for (const kw of loc.keywords) {
      if (q.includes(kw.toLowerCase())) {
        score += kw.includes(' ') ? 3 : 2;
      }
    }
    return score;
  }

  private buildGuideResponse(
    mod: AssistantModuleGuide,
    source: 'knowledge_engine' | 'live_erp' | 'llm',
    lang: AssistantLanguage,
    user?: any,
  ): AssistantAskResult {
    const loc = this.getLocalizedModuleView(mod, lang, user);
    const howToHeading = lang === 'mr' ? 'कसे वापरावे:' : 'How to use:';
    const firstStepLabel = lang === 'mr' ? 'पहिले पाऊल:' : 'First step:';
    const answer = `${loc.name}: ${loc.overview}\n\n${howToHeading}\n${loc.howToUse
      .map((s, i) => `${i + 1}. ${s}`)
      .join('\n')}`;
    return {
      moduleId: loc.id,
      moduleName: loc.name,
      language: lang,
      answer,
      spokenSummary: `${loc.name}. ${loc.overview} ${firstStepLabel} ${loc.howToUse[0] ?? ''}`,
      steps: loc.howToUse,
      actions: loc.actions,
      followUpQuestions: loc.quickQuestions.slice(0, 3),
      source,
    };
  }

  private pickActionsForModule(mod: AssistantModuleGuide): AssistantActionLink[] {
    if (mod.id === 'SALES') {
      return [
        { label: 'Open Sales & Marketing', route: '/sales-marketing' },
        { label: 'Open CRM Leads', route: '/crm/leads' },
      ];
    }
    if (mod.id === 'TASKS') {
      return [
        { label: 'Open Task Manager', route: '/tasks' },
        { label: 'Open My Daily Work', route: '/tasks?tab=daily' },
      ];
    }
    if (mod.routes.length > 0) {
      return [{ label: `Open ${mod.name}`, route: mod.routes[0] }];
    }
    return [];
  }

  private toSpokenSummary(text: string): string {
    return text
      .replace(/\s*\(\/[a-z0-9\-\/\?\=]+\)/gi, '')
      .replace(/\/[a-z0-9\-\/\?\=]+/gi, '')
      .replace(/\s+/g, ' ')
      .trim()
      .slice(0, 420);
  }

  private buildLlmSystemPrompt(
    mod: AssistantModuleGuide,
    user: any,
    lang: AssistantLanguage,
    metrics: any,
  ): string {
    const loc = this.getLocalizedModuleView(mod, lang, user);
    const languageInstruction =
      lang === 'mr'
        ? 'Respond completely in natural, polite Marathi (मराठी Devanagari script), keeping ERP screen names clearly readable.'
        : 'Respond in clear, concise English.';
    return (
      `You are the SAARK ERP AI Assistant for Saark Exploration Pvt. Ltd. (electrical control panels, BMS, IoT, industrial automation).\n` +
      `${languageInstruction}\n` +
      `Active Module: ${loc.name}\nOverview: ${loc.overview}\nWorkflow:\n${loc.howToUse.join('\n')}\n` +
      `Logged-in user: ${user?.fullName || 'Employee'} (${(user?.roles || []).join(', ') || 'Employee'})\n` +
      `User Live ERP Metrics: ${JSON.stringify(metrics || {})}`
    );
  }

  private async tryOpenAiReply(
    apiKey: string,
    question: string,
    mod: AssistantModuleGuide,
    user: any,
    lang: AssistantLanguage,
    history: AssistantHistoryTurn[],
    metrics: any,
  ): Promise<string | null> {
    try {
      const sysPrompt = this.buildLlmSystemPrompt(mod, user, lang, metrics);
      const messages = [
        { role: 'system', content: sysPrompt },
        ...history.slice(-6).map((h) => ({
          role: h.role === 'assistant' ? 'assistant' : 'user',
          content: String(h.text || '').slice(0, 500),
        })),
        { role: 'user', content: question },
      ];

      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), 9000);
      const res = await fetch('https://api.openai.com/v1/chat/completions', {
        method: 'POST',
        signal: controller.signal,
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${apiKey}`,
        },
        body: JSON.stringify({
          model: process.env.OPENAI_MODEL || 'gpt-4o-mini',
          temperature: 0.3,
          max_tokens: 420,
          messages,
        }),
      });
      clearTimeout(timer);
      if (!res.ok) return null;
      const data: any = await res.json();
      const content = data?.choices?.[0]?.message?.content;
      return typeof content === 'string' && content.trim().length > 0
        ? content.trim()
        : null;
    } catch {
      return null;
    }
  }

  private async tryGeminiReply(
    apiKey: string,
    question: string,
    mod: AssistantModuleGuide,
    user: any,
    lang: AssistantLanguage,
    history: AssistantHistoryTurn[],
    metrics: any,
  ): Promise<string | null> {
    try {
      const sysPrompt = this.buildLlmSystemPrompt(mod, user, lang, metrics);
      const model = process.env.GEMINI_MODEL || 'gemini-2.0-flash';
      const contents = [
        ...history.slice(-6).map((h) => ({
          role: h.role === 'assistant' ? 'model' : 'user',
          parts: [{ text: String(h.text || '').slice(0, 500) }],
        })),
        { role: 'user', parts: [{ text: question }] },
      ];

      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), 9000);
      const res = await fetch(
        `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent?key=${encodeURIComponent(apiKey)}`,
        {
          method: 'POST',
          signal: controller.signal,
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            systemInstruction: { parts: [{ text: sysPrompt }] },
            contents,
            generationConfig: { temperature: 0.3, maxOutputTokens: 420 },
          }),
        },
      );
      clearTimeout(timer);
      if (!res.ok) return null;
      const data: any = await res.json();
      const content = data?.candidates?.[0]?.content?.parts?.[0]?.text;
      return typeof content === 'string' && content.trim().length > 0
        ? content.trim()
        : null;
    } catch {
      return null;
    }
  }
}
