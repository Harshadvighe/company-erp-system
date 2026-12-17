import {
  Injectable,
  NotFoundException,
  BadRequestException,
  ForbiddenException,
  OnModuleInit,
  Logger,
} from "@nestjs/common";
import * as fs from "fs";
import * as path from "path";
import { PrismaService } from "../../core/database/prisma.service";
import { SequenceService } from "../../core/database/sequence.service";
import { AuditService } from "../../core/audit/audit.service";
import { NotificationService } from "../../core/notifications/notification.service";

export const INDUSTRIAL_TASK_CATEGORIES = [
  "Electrical Panel Design",
  "Panel Manufacturing",
  "Electrical Wiring",
  "PLC / HMI Development",
  "BMS Development",
  "IoT & Automation",
  "Testing & Quality Inspection",
  "Installation & Commissioning",
  "Maintenance & Service",
  "Customer Support",
  "Sales & Marketing",
  "Documentation",
  "Other",
];

export const INDUSTRIAL_DEPARTMENTS = [
  "Development",
  "Production",
  "Testing & Quality",
  "Sales & Marketing",
  "Service",
  "Purchase",
  "Accounts",
  "Administration",
];

@Injectable()
export class TasksService implements OnModuleInit {
  private readonly logger = new Logger(TasksService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly auditService: AuditService,
    private readonly notificationService: NotificationService,
    private readonly sequenceService: SequenceService,
  ) {}

  async onModuleInit() {
    const ddlColumns = [
      `ALTER TABLE "tasks" ADD COLUMN IF NOT EXISTS "task_category" TEXT`,
      `ALTER TABLE "tasks" ADD COLUMN IF NOT EXISTS "department_name" TEXT`,
      `ALTER TABLE "tasks" ADD COLUMN IF NOT EXISTS "owner_staff_id" TEXT`,
      `ALTER TABLE "tasks" ADD COLUMN IF NOT EXISTS "supporting_member_ids_json" TEXT`,
      `ALTER TABLE "tasks" ADD COLUMN IF NOT EXISTS "blocker_member_ids_json" TEXT`,
      `ALTER TABLE "tasks" ADD COLUMN IF NOT EXISTS "start_date" TIMESTAMP(3)`,
      `ALTER TABLE "tasks" ADD COLUMN IF NOT EXISTS "expected_completion_date" TIMESTAMP(3)`,
      `ALTER TABLE "tasks" ADD COLUMN IF NOT EXISTS "customer_or_project_name" TEXT`,
      `ALTER TABLE "tasks" ADD COLUMN IF NOT EXISTS "machine_or_panel_ref" TEXT`,
      `ALTER TABLE "tasks" ADD COLUMN IF NOT EXISTS "product_category" TEXT`,
      `ALTER TABLE "tasks" ADD COLUMN IF NOT EXISTS "equipment_type" TEXT`,
      `ALTER TABLE "tasks" ADD COLUMN IF NOT EXISTS "work_location" TEXT`,
      `ALTER TABLE "tasks" ADD COLUMN IF NOT EXISTS "production_batch_no" TEXT`,
      `ALTER TABLE "tasks" ADD COLUMN IF NOT EXISTS "testing_required" BOOLEAN NOT NULL DEFAULT false`,
      `ALTER TABLE "tasks" ADD COLUMN IF NOT EXISTS "quality_inspection_required" BOOLEAN NOT NULL DEFAULT false`,
      `ALTER TABLE "tasks" ADD COLUMN IF NOT EXISTS "safety_instructions" TEXT`,
      `ALTER TABLE "tasks" ADD COLUMN IF NOT EXISTS "technical_documents_note" TEXT`,
      `ALTER TABLE "tasks" ADD COLUMN IF NOT EXISTS "checklist_json" TEXT`,
      `ALTER TABLE "tasks" ADD COLUMN IF NOT EXISTS "dependencies_blockers" TEXT`,
      `ALTER TABLE "tasks" ADD COLUMN IF NOT EXISTS "expected_deliverables" TEXT`,
      `ALTER TABLE "tasks" ADD COLUMN IF NOT EXISTS "remarks" TEXT`,
      `ALTER TABLE "tasks" ADD COLUMN IF NOT EXISTS "attachments_json" TEXT`,
    ];
    for (const stmt of ddlColumns) {
      try {
        await this.prisma.$executeRawUnsafe(stmt);
      } catch (e: any) {
        this.logger.warn(`Task schema auto-column skipped: ${e?.message || e}`);
      }
    }
  }

  private sanitizeText(input?: string): string | undefined {
    if (!input) return input;
    return input.replace(/<[^>]*>/g, "").trim();
  }

  private parseJsonArray(raw?: string | null): any[] {
    if (!raw) return [];
    try {
      const parsed = JSON.parse(raw);
      return Array.isArray(parsed) ? parsed : [];
    } catch {
      return [];
    }
  }

  private isAdminUser(actorUser: any): boolean {
    if (!actorUser) return false;
    const username = String(actorUser?.username || "").trim().toLowerCase();
    const rawRoles = actorUser?.roles;
    const roles: string[] = Array.isArray(rawRoles)
      ? rawRoles
      : String(rawRoles || "")
          .split(/\s+/)
          .filter(Boolean);
    return (
      username === "saarkadmin" ||
      username === "admin" ||
      roles.some((r) =>
        ["ROLE_ADMIN", "ADMIN", "SUPER_ADMIN"].includes(String(r).toUpperCase()),
      )
    );
  }

  private isTaskParticipant(
    task: any,
    actorStaffId?: string | null,
    isTeamMember = false,
  ): boolean {
    if (!task || !actorStaffId) return false;
    const supportingIds = Array.isArray(task.supportingMemberIds)
      ? task.supportingMemberIds
      : this.parseJsonArray(task.supportingMemberIdsJson);
    const blockerIds = Array.isArray(task.blockerStaffIds)
      ? task.blockerStaffIds
      : this.parseJsonArray(task.blockerMemberIdsJson);

    return Boolean(
      task.assigneeStaffId === actorStaffId ||
        task.assignedByStaffId === actorStaffId ||
        task.createdByStaffId === actorStaffId ||
        task.ownerStaffId === actorStaffId ||
        supportingIds.includes(actorStaffId) ||
        blockerIds.includes(actorStaffId) ||
        task.team?.leaderStaffId === actorStaffId ||
        task.department?.headStaffId === actorStaffId ||
        isTeamMember,
    );
  }

  private async isMemberOfTaskTeam(
    teamId?: string | null,
    actorStaffId?: string | null,
  ): Promise<boolean> {
    if (!teamId || !actorStaffId) return false;
    return Boolean(
      await this.prisma.teamMember.findFirst({
        where: { teamId, staffId: actorStaffId },
        select: { id: true },
      }),
    );
  }

  private async hydrateTasks(tasks: any[]): Promise<any[]> {
    const memberIds = new Set<string>();
    const assigneeIds = new Set<string>();
    for (const t of tasks) {
      if (typeof t.assigneeStaffId === "string" && t.assigneeStaffId.trim()) {
        assigneeIds.add(t.assigneeStaffId.trim());
      }
      for (const id of [
        ...this.parseJsonArray(t.supportingMemberIdsJson),
        ...this.parseJsonArray(t.blockerMemberIdsJson),
      ]) {
        if (typeof id === "string" && id.trim()) memberIds.add(id.trim());
      }
    }
    const staffLookup = new Map<string, any>();
    if (memberIds.size > 0) {
      const staffRows = await this.prisma.staff.findMany({
        where: { id: { in: [...memberIds] } },
        select: {
          id: true,
          fullName: true,
          employeeId: true,
          department: { select: { name: true } },
          designation: { select: { name: true } },
        },
      });
      for (const s of staffRows) staffLookup.set(s.id, s);
    }
    const assigneeAccess = new Map<string, boolean>();
    if (assigneeIds.size > 0) {
      const assignees = await this.prisma.staff.findMany({
        where: { id: { in: [...assigneeIds] } },
        select: {
          id: true,
          status: true,
          user: {
            select: {
              status: true,
              userRoles: { select: { roleId: true } },
            },
          },
        },
      });
      for (const assignee of assignees) {
        assigneeAccess.set(
          assignee.id,
          assignee.status === "ACTIVE" &&
            assignee.user?.status === "ACTIVE" &&
            assignee.user.userRoles.length > 0,
        );
      }
    }
    return tasks.map((t) => {
      const supportingMemberIds = this.parseJsonArray(
        t.supportingMemberIdsJson,
      ).filter((v) => typeof v === "string");
      const blockerStaffIds = this.parseJsonArray(
        t.blockerMemberIdsJson,
      ).filter((v) => typeof v === "string");
      return {
        ...t,
        assigneeHasTaskManagerAccess: t.assigneeStaffId
          ? assigneeAccess.get(t.assigneeStaffId) ?? false
          : null,
        supportingMemberIds,
        supportingMembers: supportingMemberIds
          .map((id) => staffLookup.get(id))
          .filter(Boolean),
        blockerStaffIds,
        blockers: blockerStaffIds
          .map((id) => staffLookup.get(id))
          .filter(Boolean),
        checklist: this.parseJsonArray(t.checklistJson),
        attachments: this.parseJsonArray(t.attachmentsJson),
      };
    });
  }

  private async ensureActorStaffId(
    actorStaffId?: string,
    actorId?: string,
    actorEmail?: string,
  ): Promise<string | undefined> {
    if (actorStaffId) {
      const activeStaff = await this.prisma.staff.findFirst({
        where: { id: actorStaffId, status: "ACTIVE" },
        select: { id: true },
      });
      if (activeStaff) return activeStaff.id;
    }

    if (!actorId && !actorEmail) return undefined;

    const existing = await this.prisma.staff.findFirst({
      where: {
        OR: [
          ...(actorId ? [{ userId: actorId }] : []),
          ...(actorEmail ? [{ email: actorEmail }] : []),
        ],
      },
      select: { id: true, status: true, userId: true },
    });
    if (existing) {
      if (actorId && !existing.userId) {
        await this.prisma.staff
          .update({ where: { id: existing.id }, data: { userId: actorId } })
          .catch(() => null);
      }
      return existing.status === "ACTIVE" ? existing.id : undefined;
    }

    const user = await this.prisma.user.findFirst({
      where: actorId ? { id: actorId } : { email: actorEmail },
      select: {
        id: true,
        email: true,
        fullName: true,
        phone: true,
        designation: true,
        departmentId: true,
        status: true,
      },
    });
    if (!user || user.status !== "ACTIVE") return undefined;

    let deptId = user.departmentId;
    if (!deptId) {
      const fallbackDept = await this.prisma.department.findFirst({
        select: { id: true },
        orderBy: { createdAt: "asc" },
      });
      deptId = fallbackDept?.id || null;
    }
    if (!deptId) return undefined;

    let desig = user.designation
      ? await this.prisma.designation.findFirst({
          where: { name: { equals: user.designation, mode: "insensitive" } },
          select: { id: true },
        })
      : null;
    if (!desig) {
      desig = await this.prisma.designation.findFirst({
        select: { id: true },
        orderBy: { createdAt: "asc" },
      });
    }
    if (!desig) return undefined;

    try {
      const created = await this.prisma.staff.create({
        data: {
          employeeId: `STF-${Date.now().toString().slice(-6)}`,
          fullName: user.fullName || user.email.split("@")[0],
          email: user.email,
          mobile: user.phone,
          departmentId: deptId,
          designationId: desig.id,
          userId: user.id,
          status: "ACTIVE",
        },
        select: { id: true },
      });
      return created.id;
    } catch {
      const retry = await this.prisma.staff.findFirst({
        where: { OR: [{ userId: user.id }, { email: user.email }] },
        select: { id: true },
      });
      return retry?.id;
    }
  }

  async findAll(
    query?: {
      search?: string;
      projectId?: string;
      milestoneId?: string;
      departmentId?: string;
      departmentName?: string;
      assigneeStaffId?: string;
      taskCategory?: string;
      status?: string;
      priority?: string;
      scope?: string;
      fromDate?: string;
      toDate?: string;
    },
    actorUser?: any,
  ) {
    if (!actorUser?.id) {
      throw new ForbiddenException("Authentication required to view tasks");
    }

    const isAdmin = this.isAdminUser(actorUser);
    const actorStaffId = await this.ensureActorStaffId(
      actorUser?.staffId,
      actorUser?.id,
      actorUser?.email,
    );

    if (!isAdmin && !actorStaffId) {
      return [];
    }

    const andClauses: any[] = [];
    const where: any = {};

    if (!isAdmin && actorStaffId) {
      const scope = String(query?.scope || "ALL").toUpperCase();
      if (scope === "RECEIVED") {
        andClauses.push({ assigneeStaffId: actorStaffId });
      } else if (scope === "SENT") {
        andClauses.push({
          OR: [
            { assignedByStaffId: actorStaffId },
            { createdByStaffId: actorStaffId },
          ],
        });
      } else if (scope === "BLOCKER") {
        andClauses.push({
          blockerMemberIdsJson: { contains: `"${actorStaffId}"` },
        });
      } else {
        andClauses.push({
          OR: [
            { assigneeStaffId: actorStaffId },
            { assignedByStaffId: actorStaffId },
            { createdByStaffId: actorStaffId },
            { ownerStaffId: actorStaffId },
            { supportingMemberIdsJson: { contains: `"${actorStaffId}"` } },
            { blockerMemberIdsJson: { contains: `"${actorStaffId}"` } },
          ],
        });
      }
    }

    if (query?.status && query.status !== "ALL") where.status = query.status;
    if (query?.priority && query.priority !== "ALL")
      where.priority = query.priority;
    if (query?.projectId && query.projectId !== "ALL")
      where.projectId = query.projectId;
    if (query?.milestoneId) where.milestoneId = query.milestoneId;
    if (query?.departmentId && query.departmentId !== "ALL")
      where.departmentId = query.departmentId;
    if (query?.departmentName && query.departmentName !== "ALL") {
      andClauses.push({
        OR: [
          {
            departmentName: { equals: query.departmentName, mode: "insensitive" },
          },
          {
            department: {
              name: { equals: query.departmentName, mode: "insensitive" },
            },
          },
        ],
      });
    }
    if (query?.assigneeStaffId && query.assigneeStaffId !== "ALL") {
      where.assigneeStaffId = query.assigneeStaffId;
    }
    if (query?.taskCategory && query.taskCategory !== "ALL") {
      where.taskCategory = query.taskCategory;
    }
    if (query?.fromDate || query?.toDate) {
      where.dueDate = {};
      if (query.fromDate) where.dueDate.gte = new Date(query.fromDate);
      if (query.toDate) {
        const end = new Date(query.toDate);
        end.setHours(23, 59, 59, 999);
        where.dueDate.lte = end;
      }
    }

    const safeSearch = this.sanitizeText(
      String(query?.search || "").slice(0, 120),
    );
    if (safeSearch) {
      andClauses.push({
        OR: [
          { title: { contains: safeSearch, mode: "insensitive" } },
          { taskNumber: { contains: safeSearch, mode: "insensitive" } },
          { description: { contains: safeSearch, mode: "insensitive" } },
          {
            customerOrProjectName: {
              contains: safeSearch,
              mode: "insensitive",
            },
          },
          { machineOrPanelRef: { contains: safeSearch, mode: "insensitive" } },
          { workLocation: { contains: safeSearch, mode: "insensitive" } },
        ],
      });
    }

    if (andClauses.length > 0) {
      where.AND = andClauses;
    }

    const tasks = await this.prisma.task.findMany({
      where,
      include: {
        project: { select: { id: true, name: true, projectNumber: true } },
        milestone: { select: { id: true, title: true } },
        department: { select: { id: true, name: true, code: true } },
        team: { select: { id: true, name: true } },
        assignee: {
          select: {
            id: true,
            fullName: true,
            employeeId: true,
            profilePhoto: true,
            designation: { select: { name: true } },
            department: { select: { name: true } },
          },
        },
        creator: {
          select: {
            id: true,
            fullName: true,
            employeeId: true,
            designation: { select: { name: true } },
          },
        },
        assigner: {
          select: {
            id: true,
            fullName: true,
            employeeId: true,
            designation: { select: { name: true } },
          },
        },
        owner: {
          select: {
            id: true,
            fullName: true,
            employeeId: true,
            designation: { select: { name: true } },
          },
        },
        _count: { select: { comments: true, activities: true } },
      },
      orderBy: [{ priority: "desc" }, { dueDate: "asc" }],
    });
    const hydrated = await this.hydrateTasks(tasks);
    if (isAdmin) return hydrated;
    return hydrated.filter((t) => this.isTaskParticipant(t, actorStaffId));
  }

  async findMyTasks(staffId?: string, actorUser?: any) {
    const resolvedStaffId = await this.ensureActorStaffId(
      staffId,
      actorUser?.id,
      actorUser?.email,
    );
    if (!resolvedStaffId) return [];
    staffId = resolvedStaffId;

    const staff = await this.prisma.staff.findUnique({
      where: { id: staffId },
      include: {
        headedDepartment: { select: { id: true } },
        ledTeams: { select: { id: true, name: true } },
        teamMemberships: {
          select: {
            role: true,
            team: { select: { id: true, name: true, leaderStaffId: true } },
          },
        },
      },
    });
    if (!staff) return [];

    const teamRoles = new Map<string, string>();
    for (const team of staff.ledTeams) teamRoles.set(team.id, "LEADER");
    for (const membership of staff.teamMemberships) {
      teamRoles.set(
        membership.team.id,
        membership.team.leaderStaffId === staffId ? "LEADER" : membership.role,
      );
    }
    const teamIds = [...teamRoles.keys()];
    const departmentIds = staff.headedDepartment
      ? [staff.headedDepartment.id]
      : [];
    const tasks = await this.prisma.task.findMany({
      where: {
        OR: [
          { assigneeStaffId: staffId },
          { assignedByStaffId: staffId },
          { createdByStaffId: staffId },
          { ownerStaffId: staffId },
          { supportingMemberIdsJson: { contains: `"${staffId}"` } },
          { blockerMemberIdsJson: { contains: `"${staffId}"` } },
          ...(teamIds.length ? [{ teamId: { in: teamIds } }] : []),
          ...(departmentIds.length
            ? [{ departmentId: { in: departmentIds } }]
            : []),
        ],
      },
      include: {
        project: { select: { id: true, name: true, projectNumber: true } },
        milestone: { select: { id: true, title: true } },
        department: { select: { id: true, name: true } },
        team: { select: { id: true, name: true } },
        assignee: {
          select: {
            id: true,
            fullName: true,
            employeeId: true,
            designation: { select: { name: true } },
            department: { select: { name: true } },
          },
        },
        creator: {
          select: {
            id: true,
            fullName: true,
            employeeId: true,
            designation: { select: { name: true } },
          },
        },
        assigner: {
          select: {
            id: true,
            fullName: true,
            employeeId: true,
            designation: { select: { name: true } },
          },
        },
      },
      orderBy: [{ priority: "desc" }, { dueDate: "asc" }],
    });
    const hydrated = await this.hydrateTasks(tasks);
    return hydrated.map((task) => {
      const blockerIds: string[] = Array.isArray(task.blockerStaffIds)
        ? task.blockerStaffIds
        : [];
      const supportingIds: string[] = Array.isArray(task.supportingMemberIds)
        ? task.supportingMemberIds
        : [];
      return {
        ...task,
        assignmentScope:
          task.assigneeStaffId === staffId
            ? "DIRECT"
            : task.assignedByStaffId === staffId ||
                task.createdByStaffId === staffId
              ? "ASSIGNED_BY"
              : blockerIds.includes(staffId)
                ? "BLOCKER"
                : supportingIds.includes(staffId)
                  ? "SUPPORTING"
                  : task.teamId && teamRoles.has(task.teamId)
                    ? "TEAM"
                    : "DEPARTMENT",
        isTaskAssigner:
          task.assignedByStaffId === staffId || task.createdByStaffId === staffId,
        teamRole: task.teamId ? (teamRoles.get(task.teamId) ?? null) : null,
      };
    });
  }

  async findMyLedTeams(staffId?: string) {
    if (!staffId) return [];
    return this.prisma.team.findMany({
      where: { leaderStaffId: staffId },
      include: {
        department: { select: { id: true, name: true } },
        departments: {
          include: { department: { select: { id: true, name: true } } },
        },
        leader: { select: { id: true, fullName: true, employeeId: true } },
        members: {
          include: {
            staff: {
              select: {
                id: true,
                fullName: true,
                employeeId: true,
                status: true,
              },
            },
          },
          orderBy: { staff: { fullName: "asc" } },
        },
      },
      orderBy: { name: "asc" },
    });
  }

  private isSyntheticOrRawUser(user: {
    username?: string | null;
    fullName?: string | null;
    email?: string | null;
  }): boolean {
    const uname = (user.username || "").trim().toLowerCase();
    const fname = (user.fullName || "").trim().toLowerCase();
    const email = (user.email || "").trim().toLowerCase();
    return (
      !uname ||
      !fname ||
      uname.startsWith("e2e_") ||
      uname.startsWith("verify_") ||
      fname.startsWith("verify user") ||
      email.startsWith("e2e_") ||
      email.startsWith("verify_")
    );
  }

  private async getVerifiedSystemAssignees() {
    const activeUsers = await this.prisma.user.findMany({
      where: {
        status: "ACTIVE",
        userRoles: { some: {} },
      },
      select: {
        id: true,
        username: true,
        email: true,
        fullName: true,
        designation: true,
        departmentId: true,
        department: { select: { id: true, name: true } },
        userRoles: {
          select: { role: { select: { id: true, name: true, code: true } } },
        },
        staff: {
          select: {
            id: true,
            employeeId: true,
            status: true,
            departmentId: true,
            department: { select: { id: true, name: true } },
            designation: { select: { id: true, name: true } },
          },
        },
      },
      orderBy: { fullName: "asc" },
    });

    const verifiedList: any[] = [];
    const verifiedStaffIds = new Set<string>();
    for (const u of activeUsers) {
      if (this.isSyntheticOrRawUser(u)) continue;

      let resolvedStaffId =
        u.staff && u.staff.status === "ACTIVE" ? u.staff.id : undefined;
      if (!resolvedStaffId) {
        resolvedStaffId = await this.ensureActorStaffId(
          undefined,
          u.id,
          u.email,
        );
      }
      if (!resolvedStaffId) continue;

      verifiedList.push({
        id: resolvedStaffId,
        userId: u.id,
        username: u.username,
        fullName: u.fullName,
        email: u.email,
        employeeId: u.staff?.employeeId || "",
        roles: u.userRoles.map((ur) => ur.role.name),
        departmentId: u.departmentId || u.staff?.department?.id || null,
        department: u.department || u.staff?.department || null,
        designation:
          u.staff?.designation ||
          (u.designation ? { name: u.designation } : null),
        verified: true,
        hasTaskManagerAccess: true,
      });
      verifiedStaffIds.add(resolvedStaffId);
    }

    const activeStaff = await this.prisma.staff.findMany({
      where: { status: "ACTIVE" },
      select: {
        id: true,
        employeeId: true,
        fullName: true,
        email: true,
        userId: true,
        departmentId: true,
        department: { select: { id: true, name: true } },
        designation: { select: { id: true, name: true } },
        user: {
          select: {
            id: true,
            username: true,
            fullName: true,
            email: true,
            status: true,
            userRoles: { select: { role: { select: { name: true } } } },
          },
        },
      },
      orderBy: { fullName: "asc" },
    });

    for (const staff of activeStaff) {
      if (verifiedStaffIds.has(staff.id)) continue;
      if (staff.user && this.isSyntheticOrRawUser(staff.user)) continue;
      const hasTaskManagerAccess =
        staff.user?.status === "ACTIVE" &&
        (staff.user.userRoles?.length ?? 0) > 0;
      verifiedList.push({
        id: staff.id,
        userId: hasTaskManagerAccess ? staff.user?.id : null,
        username: staff.user?.username ?? "",
        fullName: staff.fullName,
        email: staff.email,
        employeeId: staff.employeeId,
        roles: staff.user?.userRoles.map((ur) => ur.role.name) ?? [],
        departmentId: staff.departmentId,
        department: staff.department,
        designation: staff.designation,
        verified: true,
        hasTaskManagerAccess,
      });
    }
    return verifiedList;
  }

  async getAssignableStaff(actorStaffId?: string, actorUser?: any) {
    const resolvedStaffId = await this.ensureActorStaffId(
      actorStaffId,
      actorUser?.id,
      actorUser?.email,
    );
    if (!resolvedStaffId) {
      throw new ForbiddenException(
        "A staff profile is required to assign tasks",
      );
    }
    return this.getVerifiedSystemAssignees();
  }

  async getFormOptions(actorStaffId?: string, actorUser?: any) {
    const userRole = actorUser?.role?.name?.toUpperCase() || "";
    const isAdmin =
      Boolean(
        actorUser?.isSuperAdmin ||
        userRole === "ADMIN" ||
        userRole === "SUPER_ADMIN",
      ) ||
      Boolean(
        actorUser?.roles?.some((r: string) =>
          ["ROLE_ADMIN", "ADMIN", "SUPER_ADMIN", "ROLE_PROJECT_MGR"].includes(
            r,
          ),
        ),
      );

    actorStaffId = await this.ensureActorStaffId(
      actorStaffId,
      actorUser?.id,
      actorUser?.email,
    );

    let currentUserStaff: any = null;
    if (actorStaffId) {
      currentUserStaff = await this.prisma.staff.findUnique({
        where: { id: actorStaffId },
        select: {
          id: true,
          fullName: true,
          employeeId: true,
          department: { select: { id: true, name: true } },
          designation: { select: { id: true, name: true } },
        },
      });
    }

    const [staffList, projects, departments, teams] = await Promise.all([
      this.getVerifiedSystemAssignees(),
      this.prisma.project.findMany({
        select: {
          id: true,
          name: true,
          projectNumber: true,
          status: true,
          milestones: {
            select: { id: true, title: true, status: true },
            orderBy: { createdAt: "asc" },
          },
        },
        orderBy: { name: "asc" },
      }),
      this.prisma.department.findMany({
        select: { id: true, name: true, code: true },
        orderBy: { name: "asc" },
      }),
      this.prisma.team.findMany({
        select: {
          id: true,
          name: true,
          code: true,
          departmentId: true,
          department: { select: { id: true, name: true } },
          departments: {
            include: { department: { select: { id: true, name: true } } },
          },
          leader: { select: { id: true, fullName: true, employeeId: true } },
          members: {
            include: {
              staff: {
                select: {
                  id: true,
                  fullName: true,
                  employeeId: true,
                  department: { select: { name: true } },
                  designation: { select: { name: true } },
                },
              },
            },
          },
        },
        orderBy: { name: "asc" },
      }),
    ]);

    const taskCount = await this.prisma.task.count();
    let nextSeq = taskCount + 1;
    const year = new Date().getFullYear();
    let previewTaskNumber = `TSK-${year}-${String(nextSeq).padStart(3, "0")}`;
    for (let i = 0; i < 20; i++) {
      const exists = await this.prisma.task.findUnique({
        where: { taskNumber: previewTaskNumber },
        select: { id: true },
      });
      if (!exists) break;
      nextSeq += 1;
      previewTaskNumber = `TSK-${year}-${String(nextSeq).padStart(3, "0")}`;
    }

    return {
      previewTaskNumber,
      taskCategories: INDUSTRIAL_TASK_CATEGORIES,
      industrialDepartments: INDUSTRIAL_DEPARTMENTS,
      currentUser: {
        staffId: currentUserStaff?.id || actorStaffId || "",
        username: actorUser?.username || "",
        fullName:
          currentUserStaff?.fullName || actorUser?.fullName || "Current User",
        employeeId: currentUserStaff?.employeeId || "",
        designation: currentUserStaff?.designation?.name || "Staff",
        department: currentUserStaff?.department?.name || "",
        isAdmin,
      },
      staffList,
      projects,
      departments,
      teams,
    };
  }

  async findOne(id: string, actorStaffId?: string, actorUser?: any) {
    actorStaffId = await this.ensureActorStaffId(
      actorStaffId,
      actorUser?.id,
      actorUser?.email,
    );
    const task = await this.prisma.task.findUnique({
      where: { id },
      include: {
        project: true,
        milestone: true,
        department: true,
        team: {
          include: {
            leader: { select: { id: true, fullName: true, employeeId: true } },
            members: {
              include: {
                staff: {
                  select: { id: true, fullName: true, employeeId: true },
                },
              },
            },
          },
        },
        assignee: {
          include: { department: true, designation: true },
        },
        creator: {
          include: { department: true, designation: true },
        },
        assigner: {
          select: {
            id: true,
            fullName: true,
            employeeId: true,
            designation: { select: { name: true } },
          },
        },
        owner: {
          select: {
            id: true,
            fullName: true,
            employeeId: true,
            designation: { select: { name: true } },
            department: { select: { name: true } },
          },
        },
        comments: {
          include: {
            staff: { select: { id: true, fullName: true, employeeId: true } },
          },
          orderBy: { createdAt: "desc" },
        },
        activities: {
          include: {
            staff: { select: { id: true, fullName: true, employeeId: true } },
          },
          orderBy: { createdAt: "desc" },
        },
      },
    });

    if (!task) throw new NotFoundException("Task not found");
    const isAdmin = this.isAdminUser(actorUser);
    const isTeamMember = await this.isMemberOfTaskTeam(
      task.teamId,
      actorStaffId,
    );
    const hasTaskAccess =
      isAdmin || this.isTaskParticipant(task, actorStaffId, isTeamMember);
    if (!hasTaskAccess) {
      throw new ForbiddenException(
        "Access denied: You can only view tasks assigned to you, sent by you, or where you are a blocker/supporting member",
      );
    }
    const [hydrated] = await this.hydrateTasks([task]);
    return hydrated;
  }

  async updateProgress(
    taskId: string,
    progress: number,
    actorStaffId?: string,
    actorUser?: any,
  ) {
    if (!Number.isInteger(progress) || progress < 0 || progress > 100) {
      throw new BadRequestException(
        "Progress must be a whole number from 0 to 100",
      );
    }

    // Resolve actor staff profile if not provided
    if (!actorStaffId && (actorUser?.id || actorUser?.email)) {
      const staff = await this.prisma.staff.findFirst({
        where: {
          OR: [
            ...(actorUser.id ? [{ userId: actorUser.id }] : []),
            ...(actorUser.email ? [{ email: actorUser.email }] : []),
          ],
        },
      });
      actorStaffId = staff?.id;
    }

    const task = await this.prisma.task.findUnique({
      where: { id: taskId },
      select: {
        id: true,
        progress: true,
        status: true,
        assigneeStaffId: true,
        assignedByStaffId: true,
        createdByStaffId: true,
        teamId: true,
      },
    });
    if (!task) throw new NotFoundException("Task not found");
    if (task.status === "COMPLETED" || task.status === "CANCELLED") {
      throw new BadRequestException(
        "Progress cannot be changed on a closed task",
      );
    }

    const isAdmin = this.isAdminUser(actorUser);

    const isAssignerOrCreator = Boolean(
      actorStaffId &&
      (task.assignedByStaffId === actorStaffId ||
        task.createdByStaffId === actorStaffId),
    );

    let isAssignee = Boolean(
      actorStaffId && task.assigneeStaffId === actorStaffId,
    );
    if (!isAssignee && task.teamId && !task.assigneeStaffId && actorStaffId) {
      isAssignee = Boolean(
        await this.prisma.teamMember.findFirst({
          where: { teamId: task.teamId, staffId: actorStaffId },
          select: { id: true },
        }),
      );
    }

    if (!isAssignee && !isAdmin && !isAssignerOrCreator) {
      throw new ForbiddenException(
        "Only the assigned employee or manager can update progress",
      );
    }

    // Determine target status:
    // When progress > 0 and task is in CREATED, ASSIGNED, or PENDING, automatically advance to IN_PROGRESS
    // When progress == 100, advance to COMPLETED
    let newStatus = task.status;
    if (
      progress > 0 &&
      ["CREATED", "ASSIGNED", "PENDING", "ACCEPTED"].includes(task.status)
    ) {
      newStatus = "IN_PROGRESS";
    } else if (
      progress === 100 &&
      ["IN_PROGRESS", "REVIEW", "ACCEPTED", "CREATED", "ASSIGNED"].includes(
        task.status,
      )
    ) {
      newStatus = "COMPLETED";
    }

    const updated = await this.prisma.task.update({
      where: { id: taskId },
      data: {
        progress,
        ...(newStatus !== task.status ? { status: newStatus } : {}),
      },
    });

    const effectiveStaffId =
      actorStaffId || task.createdByStaffId || task.assignedByStaffId;
    if (effectiveStaffId) {
      await this.prisma.taskActivity.create({
        data: {
          taskId,
          staffId: effectiveStaffId,
          action: "PROGRESS_UPDATED",
          oldValue: `${task.progress}%`,
          newValue: `${progress}%`,
        },
      });

      if (newStatus !== task.status) {
        await this.prisma.taskActivity.create({
          data: {
            taskId,
            staffId: effectiveStaffId,
            action: "STATUS_CHANGE",
            oldValue: task.status,
            newValue: newStatus,
          },
        });
      }
    }

    return updated;
  }

  private async assertVerifiedSystemStaff(
    staffId: string,
    fieldLabel = "Selected assignee",
  ) {
    const staff = await this.prisma.staff.findFirst({
      where: { id: staffId, status: "ACTIVE" },
      select: {
        id: true,
        email: true,
        userId: true,
        user: {
          select: {
            id: true,
            username: true,
            fullName: true,
            email: true,
            status: true,
            userRoles: { select: { roleId: true } },
          },
        },
      },
    });
    if (!staff) {
      throw new BadRequestException(
        `${fieldLabel} must be an active Admin-verified system user`,
      );
    }
    const resolvedUser =
      staff.user && staff.user.status === "ACTIVE"
        ? staff.user
        : await this.prisma.user.findFirst({
            where: {
              status: "ACTIVE",
              userRoles: { some: {} },
              OR: [
                ...(staff.userId ? [{ id: staff.userId }] : []),
                ...(staff.email ? [{ email: staff.email }] : []),
              ],
            },
            select: {
              id: true,
              username: true,
              fullName: true,
              email: true,
              status: true,
              userRoles: { select: { roleId: true } },
            },
          });
    if (resolvedUser && this.isSyntheticOrRawUser(resolvedUser)) {
      throw new BadRequestException(
        `${fieldLabel} must be an active Admin-verified system user`,
      );
    }
    return staff;
  }

  private parseOptionalDate(raw: any, fieldName: string): Date | null {
    if (!raw) return null;
    const d = new Date(raw);
    if (isNaN(d.getTime())) {
      throw new BadRequestException(`Invalid ${fieldName} format`);
    }
    return d;
  }

  async create(
    dto: any,
    actorStaffId?: string,
    actorId?: string,
    actorEmail?: string,
    actorUser?: any,
  ) {
    const isAdmin =
      actorUser?.roles?.includes("ROLE_ADMIN") ||
      actorUser?.roles?.includes("ADMIN") ||
      actorUser?.roles?.includes("SUPER_ADMIN");
    actorStaffId = await this.ensureActorStaffId(
      actorStaffId,
      actorId || actorUser?.id,
      actorEmail || actorUser?.email,
    );
    if (!actorStaffId) {
      throw new ForbiddenException(
        "An active staff profile is required to create tasks",
      );
    }

    const isDraft =
      dto.isDraft === true ||
      (typeof dto.status === "string" &&
        dto.status.trim().toUpperCase() === "DRAFT");

    // 1. Title Validation & Sanitization
    const rawTitle = dto.title?.trim();
    if (!rawTitle || rawTitle.length < 3) {
      throw new BadRequestException(
        "Task title is required and must be at least 3 characters",
      );
    }
    if (rawTitle.length > 150) {
      throw new BadRequestException("Task title cannot exceed 150 characters");
    }
    const title = this.sanitizeText(rawTitle)!;

    // 2. Description Sanitization
    const description = dto.description
      ? this.sanitizeText(dto.description)
      : null;
    if (description && description.length > 3000) {
      throw new BadRequestException(
        "Task description cannot exceed 3000 characters",
      );
    }

    // 3. Priority Validation
    const validPriorities = ["LOW", "MEDIUM", "HIGH", "CRITICAL"];
    const priority = (dto.priority || "MEDIUM").toUpperCase();
    if (!validPriorities.includes(priority)) {
      throw new BadRequestException(
        "Invalid priority level. Allowed values: LOW, MEDIUM, HIGH, CRITICAL",
      );
    }

    // 4. Scheduling Dates Validation
    const startDate = this.parseOptionalDate(dto.startDate, "start date");
    const dueDate = this.parseOptionalDate(dto.dueDate, "due date");
    const expectedCompletionDate = this.parseOptionalDate(
      dto.expectedCompletionDate,
      "expected completion date",
    );
    if (dueDate && !isDraft) {
      const today = new Date();
      today.setHours(0, 0, 0, 0);
      const checkDue = new Date(dueDate);
      checkDue.setHours(0, 0, 0, 0);
      if (checkDue < today) {
        throw new BadRequestException(
          "Due date cannot be set in the past for a new task",
        );
      }
    }

    // 5. Estimated Hours Validation
    let estimatedHours = 0;
    if (
      dto.estimatedHours !== undefined &&
      dto.estimatedHours !== null &&
      dto.estimatedHours !== ""
    ) {
      estimatedHours = Number(dto.estimatedHours);
      if (
        isNaN(estimatedHours) ||
        estimatedHours < 0 ||
        estimatedHours > 1000
      ) {
        throw new BadRequestException(
          "Estimated hours must be a number between 0 and 1000",
        );
      }
    }

    // 6. Project & Milestone Validation
    if (dto.projectId) {
      const project = await this.prisma.project.findUnique({
        where: { id: dto.projectId },
        select: { id: true, name: true },
      });
      if (!project) throw new BadRequestException("Selected project not found");
      if (dto.milestoneId) {
        const milestone = await this.prisma.milestone.findFirst({
          where: { id: dto.milestoneId, projectId: dto.projectId },
          select: { id: true },
        });
        if (!milestone) {
          throw new BadRequestException(
            "Selected milestone is not associated with the selected project",
          );
        }
      }
    }

    // 7. Assigned By defaults strictly to the authenticated logged-in user
    const assignedByStaffId = actorStaffId;

    let departmentId = dto.departmentId || null;
    const departmentName = dto.departmentName
      ? this.sanitizeText(String(dto.departmentName))
      : null;

    if (dto.teamId) {
      const team = await this.prisma.team.findUnique({
        where: { id: dto.teamId },
        select: {
          departmentId: true,
          leaderStaffId: true,
          departments: { select: { departmentId: true } },
        },
      });
      if (!team) throw new BadRequestException("Selected team not found");
      const canCreateTasks =
        isAdmin || actorUser?.permissions?.includes("TASKS:CREATE");
      if (!canCreateTasks && team.leaderStaffId !== actorStaffId) {
        throw new ForbiddenException(
          "You can only assign tasks to teams that you lead",
        );
      }
      const teamDepartmentIds = team.departments.length
        ? team.departments.map((item) => item.departmentId)
        : team.departmentId
          ? [team.departmentId]
          : [];
      if (departmentId && !teamDepartmentIds.includes(departmentId)) {
        throw new BadRequestException(
          "Task department must be included in the selected team",
        );
      }
      departmentId = null;
      if (dto.assigneeStaffId) {
        await this.validateTeamAssignee(dto.teamId, dto.assigneeStaffId);
      }
    } else if (dto.assigneeStaffId) {
      await this.assertVerifiedSystemStaff(
        dto.assigneeStaffId,
        "Selected assignee",
      );
    }

    const ownerStaffId = dto.ownerStaffId ? String(dto.ownerStaffId) : null;
    if (ownerStaffId) {
      await this.assertVerifiedSystemStaff(ownerStaffId, "Task Owner");
    }

    const supportingMemberIds: string[] = Array.isArray(dto.supportingMemberIds)
      ? [
          ...new Set<string>(
            dto.supportingMemberIds
              .map((v: any) => String(v).trim())
              .filter(Boolean),
          ),
        ]
      : [];
    for (const supId of supportingMemberIds) {
      await this.assertVerifiedSystemStaff(supId, "Supporting Team Member");
    }

    const blockerStaffIds: string[] = Array.isArray(dto.blockerStaffIds)
      ? [
          ...new Set<string>(
            dto.blockerStaffIds
              .map((v: any) => String(v).trim())
              .filter(Boolean),
          ),
        ]
      : [];
    for (const blkId of blockerStaffIds) {
      await this.assertVerifiedSystemStaff(blkId, "Task Blocker");
    }

    const checklistItems = Array.isArray(dto.checklist)
      ? dto.checklist
          .filter(
            (item: any) => item && String(item.title || "").trim().length > 0,
          )
          .map((item: any, idx: number) => ({
            id: String(item.id || `chk_${Date.now()}_${idx}`),
            title: this.sanitizeText(String(item.title))!,
            done: Boolean(item.done),
          }))
      : [];

    const attachmentItems = Array.isArray(dto.attachments)
      ? dto.attachments.filter((a: any) => a && a.fileName)
      : [];

    const taskNumber = await this.sequenceService.nextTaskNumber();
    const isAssigned = Boolean(dto.assigneeStaffId || dto.teamId);
    const initialStatus = isDraft
      ? "DRAFT"
      : isAssigned
        ? "ASSIGNED"
        : "CREATED";

    const task = await this.prisma.task.create({
      data: {
        taskNumber,
        title,
        description,
        taskCategory: dto.taskCategory
          ? this.sanitizeText(String(dto.taskCategory))
          : null,
        projectId: dto.projectId || null,
        milestoneId: dto.milestoneId || null,
        departmentId,
        departmentName,
        teamId: dto.teamId || null,
        assigneeStaffId: dto.assigneeStaffId || null,
        createdByStaffId: actorStaffId,
        assignedByStaffId: isAssigned ? assignedByStaffId : null,
        ownerStaffId,
        supportingMemberIdsJson: supportingMemberIds.length
          ? JSON.stringify(supportingMemberIds)
          : null,
        blockerMemberIdsJson: blockerStaffIds.length
          ? JSON.stringify(blockerStaffIds)
          : null,
        priority,
        status: initialStatus,
        startDate,
        dueDate,
        expectedCompletionDate,
        estimatedHours,
        actualHours: 0,
        progress: 0,
        customerOrProjectName: dto.customerOrProjectName
          ? this.sanitizeText(String(dto.customerOrProjectName))
          : null,
        machineOrPanelRef: dto.machineOrPanelRef
          ? this.sanitizeText(String(dto.machineOrPanelRef))
          : null,
        productCategory: dto.productCategory
          ? this.sanitizeText(String(dto.productCategory))
          : null,
        equipmentType: dto.equipmentType
          ? this.sanitizeText(String(dto.equipmentType))
          : null,
        workLocation: dto.workLocation
          ? this.sanitizeText(String(dto.workLocation))
          : null,
        productionBatchNo: dto.productionBatchNo
          ? this.sanitizeText(String(dto.productionBatchNo))
          : null,
        testingRequired: Boolean(dto.testingRequired),
        qualityInspectionRequired: Boolean(dto.qualityInspectionRequired),
        safetyInstructions: dto.safetyInstructions
          ? this.sanitizeText(String(dto.safetyInstructions))
          : null,
        technicalDocumentsNote: dto.technicalDocumentsNote
          ? this.sanitizeText(String(dto.technicalDocumentsNote))
          : null,
        checklistJson: checklistItems.length
          ? JSON.stringify(checklistItems)
          : null,
        dependenciesBlockers: dto.dependenciesBlockers
          ? this.sanitizeText(String(dto.dependenciesBlockers))
          : null,
        expectedDeliverables: dto.expectedDeliverables
          ? this.sanitizeText(String(dto.expectedDeliverables))
          : null,
        remarks: dto.remarks ? this.sanitizeText(String(dto.remarks)) : null,
        attachmentsJson: attachmentItems.length
          ? JSON.stringify(attachmentItems)
          : null,
      },
      include: {
        assignee: {
          select: {
            id: true,
            userId: true,
            fullName: true,
            employeeId: true,
            designation: { select: { name: true } },
            department: { select: { name: true } },
          },
        },
        creator: {
          select: {
            id: true,
            fullName: true,
            employeeId: true,
            designation: { select: { name: true } },
          },
        },
        assigner: {
          select: {
            id: true,
            fullName: true,
            employeeId: true,
            designation: { select: { name: true } },
          },
        },
        owner: {
          select: {
            id: true,
            fullName: true,
            employeeId: true,
            designation: { select: { name: true } },
          },
        },
        project: true,
        milestone: true,
        team: {
          include: {
            members: {
              include: { staff: { select: { id: true, userId: true } } },
            },
          },
        },
        department: true,
      },
    });

    // Record initial activity
    await this.prisma.taskActivity.create({
      data: {
        taskId: task.id,
        staffId: actorStaffId,
        action: isDraft ? "TASK_DRAFT_SAVED" : "TASK_CREATED",
        newValue: initialStatus,
      },
    });

    // Notify assignee, owner, supporting members, and team when published (not draft)
    if (!isDraft) {
      const assignerLabel =
        (task.assigner as any)?.fullName ||
        (task.creator as any)?.fullName ||
        actorEmail ||
        "Manager";
      const notifiedUserIds = new Set<string>();

      if (dto.assigneeStaffId) {
        const assigneeUserId = await this.resolveStaffUserId(
          dto.assigneeStaffId,
        );
        if (assigneeUserId) {
          notifiedUserIds.add(assigneeUserId);
          await this.notificationService.notify({
            userId: assigneeUserId,
            title: "New Task Assigned",
            message: `${assignerLabel} assigned task ${task.taskNumber}: ${task.title} (Role: Task Assignee)`,
            module: "TASK",
            entityId: task.id,
          });
        }
      }

      if (blockerStaffIds.length > 0) {
        const blockerNote = task.dependenciesBlockers
          ? ` — Blocker: ${task.dependenciesBlockers}`
          : "";
        await this.notifyStaffList({
          staffIds: blockerStaffIds,
          title: "Marked as Task Blocker",
          message: `Task ${task.taskNumber}: ${task.title} — You are marked as Blocker by ${assignerLabel}${blockerNote}`,
          taskId: task.id,
          notifiedUserIds: new Set<string>(),
        });
      }

      if (ownerStaffId) {
        await this.notifyStaffList({
          staffIds: [ownerStaffId],
          title: "Assigned as Task Owner",
          message: `${assignerLabel} set you as owner of task ${task.taskNumber}: ${task.title}`,
          taskId: task.id,
          notifiedUserIds,
          excludeUserId: actorId,
        });
      }

      if (supportingMemberIds.length > 0) {
        await this.notifyStaffList({
          staffIds: supportingMemberIds,
          title: "Added as Supporting Member",
          message: `${assignerLabel} added you to task ${task.taskNumber}: ${task.title}`,
          taskId: task.id,
          notifiedUserIds,
          excludeUserId: actorId,
        });
      }

      if (dto.teamId && task.team) {
        const teamStaffIds = task.team.members
          .map((m) => m.staff?.id || m.staffId)
          .filter(Boolean) as string[];
        await this.notifyStaffList({
          staffIds: teamStaffIds,
          title: "Team Task Assigned",
          message: `Your team has been assigned task ${task.taskNumber}: ${task.title}`,
          taskId: task.id,
          notifiedUserIds,
        });
      }
    }

    await this.auditService.log({
      userId: actorId,
      userEmail: actorEmail,
      action: isDraft ? "DRAFT_CREATE" : "CREATE",
      module: "TASKS",
      entityType: "Task",
      entityId: task.id,
      details: `${isDraft ? "Saved draft" : "Created"} task ${task.taskNumber}: ${task.title} (Priority: ${task.priority})`,
    });

    const [hydrated] = await this.hydrateTasks([task]);
    return hydrated;
  }

  async update(
    id: string,
    dto: any,
    actorStaffId?: string,
    actorId?: string,
    actorEmail?: string,
    actorUser?: any,
  ) {
    actorStaffId = await this.ensureActorStaffId(
      actorStaffId,
      actorId,
      actorEmail,
    );
    const existing = await this.prisma.task.findUnique({
      where: { id },
      include: {
        team: { select: { leaderStaffId: true } },
      },
    });
    if (!existing) throw new NotFoundException("Task not found");

    const isAdmin = this.isAdminUser(actorUser);
    const canModifyTask = Boolean(
      isAdmin ||
        (actorStaffId &&
          (existing.createdByStaffId === actorStaffId ||
            existing.assignedByStaffId === actorStaffId ||
            existing.ownerStaffId === actorStaffId ||
            existing.team?.leaderStaffId === actorStaffId)),
    );
    if (!canModifyTask) {
      throw new ForbiddenException(
        "Security restriction: Only administrators, task senders/creators, or owners can modify this task",
      );
    }
    if (
      !isAdmin &&
      dto.assignedByStaffId !== undefined &&
      dto.assignedByStaffId !== existing.assignedByStaffId &&
      dto.assignedByStaffId !== actorStaffId
    ) {
      throw new ForbiddenException(
        "Only administrators can assign a task on behalf of another user",
      );
    }

    const updateData: any = {};
    if (dto.title !== undefined) {
      const title = String(dto.title).trim();
      if (title.length < 3 || title.length > 150) {
        throw new BadRequestException(
          "Task title must be between 3 and 150 characters",
        );
      }
      updateData.title = this.sanitizeText(title);
    }
    if (dto.description !== undefined) {
      const description = dto.description
        ? this.sanitizeText(String(dto.description))
        : null;
      if (description && description.length > 3000) {
        throw new BadRequestException(
          "Task description cannot exceed 3000 characters",
        );
      }
      updateData.description = description;
    }
    if (dto.projectId !== undefined)
      updateData.projectId = dto.projectId || null;
    if (dto.milestoneId !== undefined)
      updateData.milestoneId = dto.milestoneId || null;
    if (dto.departmentId !== undefined)
      updateData.departmentId = dto.departmentId || null;
    if (dto.teamId !== undefined) {
      const teamId = dto.teamId || null;
      if (teamId) {
        const team = await this.prisma.team.findUnique({
          where: { id: teamId },
          select: {
            departmentId: true,
            departments: { select: { departmentId: true } },
          },
        });
        if (!team) throw new BadRequestException("Selected team not found");
        const teamDepartmentIds = team.departments.length
          ? team.departments.map((item) => item.departmentId)
          : team.departmentId
            ? [team.departmentId]
            : [];
        if (dto.departmentId && !teamDepartmentIds.includes(dto.departmentId)) {
          throw new BadRequestException(
            "Task department must be included in the selected team",
          );
        }
        updateData.departmentId = null;
      }
      updateData.teamId = teamId;
      const assigneeStaffId =
        dto.assigneeStaffId === undefined
          ? existing.assigneeStaffId
          : dto.assigneeStaffId || null;
      if (teamId && assigneeStaffId) {
        await this.validateTeamAssignee(teamId, assigneeStaffId);
      }
    } else if (dto.departmentId !== undefined && existing.teamId) {
      const team = await this.prisma.team.findUnique({
        where: { id: existing.teamId },
        select: {
          departmentId: true,
          departments: { select: { departmentId: true } },
        },
      });
      const teamDepartmentIds = team?.departments.length
        ? team.departments.map((item) => item.departmentId)
        : team?.departmentId
          ? [team.departmentId]
          : [];
      if (
        team &&
        dto.departmentId &&
        !teamDepartmentIds.includes(dto.departmentId)
      ) {
        throw new BadRequestException(
          "Task department must be included in the selected team",
        );
      }
    }
    if (dto.priority) updateData.priority = dto.priority;
    if (dto.taskCategory !== undefined) {
      updateData.taskCategory = dto.taskCategory
        ? this.sanitizeText(String(dto.taskCategory))
        : null;
    }
    if (dto.departmentName !== undefined) {
      updateData.departmentName = dto.departmentName
        ? this.sanitizeText(String(dto.departmentName))
        : null;
    }
    if (dto.ownerStaffId !== undefined) {
      if (dto.ownerStaffId) {
        await this.assertVerifiedSystemStaff(
          String(dto.ownerStaffId),
          "Task Owner",
        );
        updateData.ownerStaffId = String(dto.ownerStaffId);
      } else {
        updateData.ownerStaffId = null;
      }
    }
    if (Array.isArray(dto.supportingMemberIds)) {
      const ids: string[] = [
        ...new Set<string>(
          dto.supportingMemberIds
            .map((v: any) => String(v).trim())
            .filter(Boolean),
        ),
      ];
      for (const supId of ids) {
        await this.assertVerifiedSystemStaff(supId, "Supporting Team Member");
      }
      updateData.supportingMemberIdsJson = ids.length
        ? JSON.stringify(ids)
        : null;
    }
    if (dto.startDate !== undefined)
      updateData.startDate = this.parseOptionalDate(
        dto.startDate,
        "start date",
      );
    if (dto.dueDate !== undefined)
      updateData.dueDate = this.parseOptionalDate(dto.dueDate, "due date");
    if (dto.expectedCompletionDate !== undefined) {
      updateData.expectedCompletionDate = this.parseOptionalDate(
        dto.expectedCompletionDate,
        "expected completion date",
      );
    }
    if (dto.estimatedHours !== undefined) {
      const estimatedHours = Number(dto.estimatedHours);
      if (
        !Number.isFinite(estimatedHours) ||
        estimatedHours < 0 ||
        estimatedHours > 1000
      ) {
        throw new BadRequestException(
          "Estimated hours must be a number between 0 and 1000",
        );
      }
      updateData.estimatedHours = estimatedHours;
    }
    if (dto.actualHours !== undefined)
      updateData.actualHours = Number(dto.actualHours);
    if (dto.progress !== undefined) updateData.progress = Number(dto.progress);
    if (dto.customerOrProjectName !== undefined) {
      updateData.customerOrProjectName = dto.customerOrProjectName
        ? this.sanitizeText(String(dto.customerOrProjectName))
        : null;
    }
    if (dto.machineOrPanelRef !== undefined) {
      updateData.machineOrPanelRef = dto.machineOrPanelRef
        ? this.sanitizeText(String(dto.machineOrPanelRef))
        : null;
    }
    if (dto.productCategory !== undefined) {
      updateData.productCategory = dto.productCategory
        ? this.sanitizeText(String(dto.productCategory))
        : null;
    }
    if (dto.equipmentType !== undefined) {
      updateData.equipmentType = dto.equipmentType
        ? this.sanitizeText(String(dto.equipmentType))
        : null;
    }
    if (dto.workLocation !== undefined) {
      updateData.workLocation = dto.workLocation
        ? this.sanitizeText(String(dto.workLocation))
        : null;
    }
    if (dto.productionBatchNo !== undefined) {
      updateData.productionBatchNo = dto.productionBatchNo
        ? this.sanitizeText(String(dto.productionBatchNo))
        : null;
    }
    if (dto.testingRequired !== undefined)
      updateData.testingRequired = Boolean(dto.testingRequired);
    if (dto.qualityInspectionRequired !== undefined) {
      updateData.qualityInspectionRequired = Boolean(
        dto.qualityInspectionRequired,
      );
    }
    if (dto.safetyInstructions !== undefined) {
      updateData.safetyInstructions = dto.safetyInstructions
        ? this.sanitizeText(String(dto.safetyInstructions))
        : null;
    }
    if (dto.technicalDocumentsNote !== undefined) {
      updateData.technicalDocumentsNote = dto.technicalDocumentsNote
        ? this.sanitizeText(String(dto.technicalDocumentsNote))
        : null;
    }
    if (Array.isArray(dto.checklist)) {
      const sanitizedList = dto.checklist
        .filter(
          (item: any) => item && String(item.title || "").trim().length > 0,
        )
        .map((item: any, idx: number) => ({
          id: String(item.id || `chk_${Date.now()}_${idx}`),
          title: this.sanitizeText(String(item.title))!,
          done: Boolean(item.done),
        }));
      updateData.checklistJson = sanitizedList.length
        ? JSON.stringify(sanitizedList)
        : null;
    }
    if (dto.dependenciesBlockers !== undefined) {
      updateData.dependenciesBlockers = dto.dependenciesBlockers
        ? this.sanitizeText(String(dto.dependenciesBlockers))
        : null;
    }
    if (dto.expectedDeliverables !== undefined) {
      updateData.expectedDeliverables = dto.expectedDeliverables
        ? this.sanitizeText(String(dto.expectedDeliverables))
        : null;
    }
    if (dto.remarks !== undefined) {
      updateData.remarks = dto.remarks
        ? this.sanitizeText(String(dto.remarks))
        : null;
    }
    if (Array.isArray(dto.attachments)) {
      const cleanAtt = dto.attachments.filter((a: any) => a && a.fileName);
      updateData.attachmentsJson = cleanAtt.length
        ? JSON.stringify(cleanAtt)
        : null;
    }
    if (dto.publishDraft === true && existing.status === "DRAFT") {
      const targetAssignee =
        dto.assigneeStaffId !== undefined
          ? dto.assigneeStaffId
          : existing.assigneeStaffId;
      const targetTeam =
        dto.teamId !== undefined ? dto.teamId : existing.teamId;
      const targetDueDate =
        dto.dueDate !== undefined
          ? this.parseOptionalDate(dto.dueDate, "due date")
          : existing.dueDate;
      if (!targetDueDate) {
        throw new BadRequestException("Due date is required to publish a task");
      }
      const today = new Date();
      today.setHours(0, 0, 0, 0);
      const due = new Date(targetDueDate);
      due.setHours(0, 0, 0, 0);
      if (due < today) {
        throw new BadRequestException("Due date cannot be set in the past");
      }
      updateData.status = targetAssignee || targetTeam ? "ASSIGNED" : "CREATED";
    }

    // If reassigned
    if (
      dto.assigneeStaffId !== undefined &&
      dto.assigneeStaffId !== existing.assigneeStaffId
    ) {
      updateData.assigneeStaffId = dto.assigneeStaffId || null;
      const teamId =
        dto.teamId === undefined ? existing.teamId : dto.teamId || null;
      if (teamId && dto.assigneeStaffId) {
        await this.validateTeamAssignee(teamId, dto.assigneeStaffId);
      }
      updateData.assignedByStaffId = actorStaffId || existing.createdByStaffId;
      if (existing.status === "CREATED" && dto.assigneeStaffId) {
        updateData.status = "ASSIGNED";
      }

      if (actorStaffId) {
        await this.prisma.taskActivity.create({
          data: {
            taskId: id,
            staffId: actorStaffId,
            action: "REASSIGNED",
            oldValue: existing.assigneeStaffId || "Unassigned",
            newValue: dto.assigneeStaffId || "Unassigned",
          },
        });
      }
    }

    const existingBlockerIds: string[] = this.parseJsonArray(
      (existing as any).blockerMemberIdsJson,
    ).filter((v) => typeof v === "string");
    let finalBlockerIds: string[] | null = null;
    if (Array.isArray(dto.blockerStaffIds)) {
      finalBlockerIds = [
        ...new Set<string>(
          dto.blockerStaffIds.map((v: any) => String(v).trim()).filter(Boolean),
        ),
      ];
    } else if (dto.addBlockerStaffId || dto.removeBlockerStaffId) {
      const next = new Set<string>(existingBlockerIds);
      if (dto.addBlockerStaffId) {
        next.add(String(dto.addBlockerStaffId).trim());
      }
      if (dto.removeBlockerStaffId) {
        next.delete(String(dto.removeBlockerStaffId).trim());
      }
      finalBlockerIds = [...next].filter(Boolean);
    }
    if (finalBlockerIds !== null) {
      for (const blkId of finalBlockerIds) {
        await this.assertVerifiedSystemStaff(blkId, "Task Blocker");
      }
      updateData.blockerMemberIdsJson = finalBlockerIds.length
        ? JSON.stringify(finalBlockerIds)
        : null;
    }

    const updated = await this.prisma.task.update({
      where: { id },
      data: updateData,
      include: {
        assignee: true,
        assigner: { select: { fullName: true } },
        project: true,
        team: true,
        department: true,
      },
    });

    const addedBlockerIds = (finalBlockerIds ?? []).filter(
      (blkId) => !existingBlockerIds.includes(blkId),
    );
    if (addedBlockerIds.length > 0 && actorStaffId) {
      await this.prisma.taskActivity.create({
        data: {
          taskId: id,
          staffId: actorStaffId,
          action: "BLOCKER_ASSIGNED",
          newValue: addedBlockerIds.join(", "),
        },
      });
    }

    const assignerLabel =
      (updated as any).assigner?.fullName || actorEmail || "Manager";
    const isPublishingDraft =
      dto.publishDraft === true && existing.status === "DRAFT";
    const isReassigned =
      dto.assigneeStaffId !== undefined &&
      Boolean(dto.assigneeStaffId) &&
      dto.assigneeStaffId !== existing.assigneeStaffId;

    if (
      (isPublishingDraft || isReassigned) &&
      updated.status !== "DRAFT" &&
      updated.assigneeStaffId
    ) {
      const notifiedUserIds = new Set<string>();
      await this.notifyStaffList({
        staffIds: [updated.assigneeStaffId],
        title:
          isReassigned && !isPublishingDraft
            ? "Task Reassigned to You"
            : "New Task Assigned",
        message: `${assignerLabel} assigned task ${updated.taskNumber}: ${updated.title} (Role: Task Assignee)`,
        taskId: updated.id,
        notifiedUserIds,
      });
      if (isPublishingDraft && updated.ownerStaffId) {
        await this.notifyStaffList({
          staffIds: [updated.ownerStaffId],
          title: "Assigned as Task Owner",
          message: `${assignerLabel} set you as owner of task ${updated.taskNumber}: ${updated.title}`,
          taskId: updated.id,
          notifiedUserIds,
          excludeUserId: actorId,
        });
      }
    }

    const blockersToNotify = isPublishingDraft
      ? (finalBlockerIds ?? existingBlockerIds)
      : addedBlockerIds;
    if (blockersToNotify.length > 0 && updated.status !== "DRAFT") {
      const blockerNote = updated.dependenciesBlockers
        ? ` — Blocker: ${updated.dependenciesBlockers}`
        : "";
      await this.notifyStaffList({
        staffIds: blockersToNotify,
        title: "Marked as Task Blocker",
        message: `Task ${updated.taskNumber}: ${updated.title} — You are marked as Blocker by ${assignerLabel}${blockerNote}`,
        taskId: updated.id,
        notifiedUserIds: new Set<string>(),
      });
    }

    await this.auditService.log({
      userId: actorId,
      userEmail: actorEmail,
      action: "UPDATE",
      module: "TASKS",
      entityType: "Task",
      entityId: id,
      details: `Updated task ${updated.taskNumber}`,
    });

    const [hydrated] = await this.hydrateTasks([updated]);
    return hydrated;
  }

  private async resolveStaffUserId(staffId?: string | null): Promise<string | null> {
    if (!staffId) return null;
    const staff = await this.prisma.staff.findUnique({
      where: { id: staffId },
      select: { id: true, userId: true, email: true },
    });
    if (!staff) return null;
    if (staff.userId) {
      const activeUser = await this.prisma.user.findFirst({
        where: {
          id: staff.userId,
          status: "ACTIVE",
          userRoles: { some: {} },
        },
        select: { id: true },
      });
      if (activeUser) return activeUser.id;
    }
    if (staff.email) {
      const user = await this.prisma.user.findFirst({
        where: {
          email: staff.email,
          status: "ACTIVE",
          userRoles: { some: {} },
        },
        select: { id: true },
      });
      if (user?.id) {
        await this.prisma.staff
          .update({ where: { id: staff.id }, data: { userId: user.id } })
          .catch(() => null);
        return user.id;
      }
    }
    return null;
  }

  private async notifyStaffList(params: {
    staffIds: string[];
    title: string;
    message: string;
    taskId: string;
    notifiedUserIds: Set<string>;
    excludeUserId?: string;
  }) {
    for (const staffId of params.staffIds) {
      const userId = await this.resolveStaffUserId(staffId);
      if (
        !userId ||
        userId === params.excludeUserId ||
        params.notifiedUserIds.has(userId)
      ) {
        continue;
      }
      params.notifiedUserIds.add(userId);
      await this.notificationService.notify({
        userId,
        title: params.title,
        message: params.message,
        module: "TASK",
        entityId: params.taskId,
      });
    }
  }

  private async validateTeamAssignee(teamId: string, staffId: string) {
    const membership = await this.prisma.teamMember.findFirst({
      where: {
        teamId,
        staffId,
        staff: { status: "ACTIVE" },
      },
      select: { id: true },
    });
    if (!membership) {
      throw new BadRequestException(
        "The individual assignee must be an active member or leader of the selected team",
      );
    }
  }

  async updateStatus(
    id: string,
    newStatus: string,
    notes?: string,
    actorStaffId?: string,
    actorUser?: any,
  ) {
    const task = await this.prisma.task.findUnique({
      where: { id },
      include: {
        assignee: true,
        creator: true,
        assigner: true,
        team: true,
        department: { include: { headStaff: { select: { id: true } } } },
      },
    });

    if (!task) throw new NotFoundException("Task not found");

    const validStatuses = [
      "CREATED",
      "ASSIGNED",
      "ACCEPTED",
      "IN_PROGRESS",
      "PENDING",
      "REVIEW",
      "RETURNED",
      "COMPLETED",
      "CANCELLED",
    ];
    if (!validStatuses.includes(newStatus)) {
      throw new BadRequestException(`Invalid status: ${newStatus}`);
    }

    // Resolve actor staff profile if not provided
    if (!actorStaffId && (actorUser?.id || actorUser?.email)) {
      const staff = await this.prisma.staff.findFirst({
        where: {
          OR: [
            ...(actorUser.id ? [{ userId: actorUser.id }] : []),
            ...(actorUser.email ? [{ email: actorUser.email }] : []),
          ],
        },
      });
      actorStaffId = staff?.id;
    }

    const oldStatus = task.status;

    const isAdmin = this.isAdminUser(actorUser);

    const isManager =
      actorUser?.roles?.includes("ROLE_PROJECT_MGR") ||
      actorStaffId === task.team?.leaderStaffId ||
      actorStaffId === task.department?.headStaff?.id;
    const isTeamMember =
      task.teamId && actorStaffId
        ? Boolean(
            await this.prisma.teamMember.findFirst({
              where: { teamId: task.teamId, staffId: actorStaffId },
              select: { id: true },
            }),
          )
        : false;
    const isAssignee = Boolean(
      actorStaffId &&
      (task.assigneeStaffId === actorStaffId ||
        (!task.assigneeStaffId && isTeamMember)),
    );
    const isAssigner = Boolean(
      actorStaffId &&
      (task.assignedByStaffId === actorStaffId ||
        task.createdByStaffId === actorStaffId),
    );
    const canReview = isAdmin || isManager || isAssigner;
    if (!isAdmin && !isAssignee && !isAssigner && !isManager) {
      throw new ForbiddenException(
        "Security restriction: You do not have permission to update this task's status",
      );
    }
    const allowedTransitions: Record<string, string[]> = {
      DRAFT: ["CREATED", "ASSIGNED", "IN_PROGRESS", "CANCELLED"],
      CREATED: [
        "ASSIGNED",
        "ACCEPTED",
        "IN_PROGRESS",
        "REVIEW",
        "COMPLETED",
        "CANCELLED",
      ],
      ASSIGNED: ["ACCEPTED", "IN_PROGRESS", "CANCELLED"],
      ACCEPTED: ["IN_PROGRESS", "REVIEW", "CANCELLED"],
      IN_PROGRESS: ["PENDING", "REVIEW", "COMPLETED", "CANCELLED"],
      PENDING: ["IN_PROGRESS", "REVIEW", "CANCELLED"],
      RETURNED: ["IN_PROGRESS", "REVIEW", "CANCELLED"],
      REVIEW: ["RETURNED", "COMPLETED", "IN_PROGRESS", "CANCELLED"],
      COMPLETED: ["IN_PROGRESS"],
    };
    if (
      !isAdmin &&
      !(allowedTransitions[task.status] ?? []).includes(newStatus)
    ) {
      throw new BadRequestException(
        `Cannot move a task from ${task.status} to ${newStatus}`,
      );
    }
    if (
      ["ACCEPTED", "IN_PROGRESS", "PENDING", "REVIEW"].includes(newStatus) &&
      !isAssignee &&
      !isAdmin &&
      !isAssigner &&
      !isManager
    ) {
      throw new ForbiddenException(
        "Only the assigned employee or manager can update work status",
      );
    }
    if (
      ["RETURNED", "COMPLETED", "CANCELLED"].includes(newStatus) &&
      !canReview
    ) {
      throw new ForbiddenException(
        "Only the task assigner or a manager can review, return, or complete this task",
      );
    }

    const updateData: any = { status: newStatus };
    if (newStatus === "COMPLETED") {
      updateData.progress = 100;
    }

    const updated = await this.prisma.task.update({
      where: { id },
      data: updateData,
    });

    const effectiveStaffId =
      actorStaffId || task.createdByStaffId || task.assignedByStaffId;

    // Record activity
    if (effectiveStaffId) {
      await this.prisma.taskActivity.create({
        data: {
          taskId: id,
          staffId: effectiveStaffId,
          action: "STATUS_CHANGE",
          oldValue: oldStatus,
          newValue: newStatus,
        },
      });
    }

    // Add comment if notes provided
    if (notes && effectiveStaffId) {
      await this.prisma.taskComment.create({
        data: {
          taskId: id,
          staffId: effectiveStaffId,
          comment: `[Status changed to ${newStatus}]: ${notes}`,
        },
      });
    }

    // Notify parties
    const reviewer = task.assigner?.userId ? task.assigner : task.creator;
    if (newStatus === "REVIEW" && reviewer?.userId) {
      await this.notificationService.notify({
        userId: reviewer.userId,
        title: "Task Submitted for Review",
        message: `Task ${task.taskNumber} has been submitted to you by the assignee for review.`,
        module: "TASK",
        entityId: id,
      });
    } else if (newStatus === "RETURNED" && task.assignee?.userId) {
      await this.notificationService.notify({
        userId: task.assignee.userId,
        title: "Task Returned for Changes",
        message: `Task ${task.taskNumber} returned for revision: ${notes || "See comments"}`,
        module: "TASK",
        entityId: id,
      });
    } else if (newStatus === "COMPLETED" && task.assignee?.userId) {
      await this.notificationService.notify({
        userId: task.assignee.userId,
        title: "Task Approved & Completed",
        message: `Task ${task.taskNumber} has been approved and completed.`,
        module: "TASK",
        entityId: id,
      });
    }

    await this.auditService.log({
      userId: actorUser?.id,
      userEmail: actorUser?.email,
      action: "STATUS_CHANGE",
      module: "TASKS",
      entityType: "Task",
      entityId: id,
      details: `Task ${task.taskNumber} moved ${oldStatus} -> ${newStatus}${notes ? ` (${this.sanitizeText(notes)})` : ""}`,
    });

    return updated;
  }

  async addComment(
    taskId: string,
    comment: string,
    staffId?: string,
    actorUser?: any,
  ) {
    const cleanComment = this.sanitizeText(String(comment || "").trim());
    if (!cleanComment) {
      throw new BadRequestException("Comment cannot be empty");
    }
    if (cleanComment.length > 2000) {
      throw new BadRequestException("Comment cannot exceed 2000 characters");
    }

    staffId = await this.ensureActorStaffId(
      staffId,
      actorUser?.id,
      actorUser?.email,
    );
    const task = await this.prisma.task.findUnique({
      where: { id: taskId },
      include: {
        team: { select: { leaderStaffId: true } },
        department: { select: { headStaffId: true } },
      },
    });
    if (!task) throw new NotFoundException("Task not found");

    const isAdmin = this.isAdminUser(actorUser);
    const isTeamMember = await this.isMemberOfTaskTeam(task.teamId, staffId);
    if (!isAdmin && !this.isTaskParticipant(task, staffId, isTeamMember)) {
      throw new ForbiddenException(
        "Security restriction: Only task participants or admins can comment on this task",
      );
    }

    const effectiveStaffId =
      staffId || task.createdByStaffId || task.assignedByStaffId;
    if (!effectiveStaffId)
      throw new BadRequestException("Staff profile required to post comment");

    return this.prisma.taskComment.create({
      data: {
        taskId,
        staffId: effectiveStaffId,
        comment: cleanComment,
      },
      include: {
        staff: { select: { id: true, fullName: true, employeeId: true } },
      },
    });
  }

  async remove(id: string, actorStaffId?: string, actorUser?: any) {
    actorStaffId = await this.ensureActorStaffId(
      actorStaffId,
      actorUser?.id,
      actorUser?.email,
    );
    const task = await this.prisma.task.findUnique({
      where: { id },
      include: { creator: true, assigner: true },
    });
    if (!task) throw new NotFoundException("Task not found");

    const isAdmin =
      actorUser?.roles?.some((role: string) =>
        ["ROLE_ADMIN", "ADMIN", "SUPER_ADMIN"].includes(role),
      ) || actorUser?.permissions?.includes("TASKS:DELETE");

    const isCreatorOrAssigner =
      actorStaffId &&
      (task.createdByStaffId === actorStaffId ||
        task.assignedByStaffId === actorStaffId);

    if (!isAdmin && !isCreatorOrAssigner) {
      throw new ForbiddenException(
        "Only administrators or task creators can delete this task",
      );
    }

    // Cascade delete comments and activities
    await this.prisma.taskComment.deleteMany({ where: { taskId: id } });
    await this.prisma.taskActivity.deleteMany({ where: { taskId: id } });
    await this.prisma.task.delete({ where: { id } });

    await this.auditService.log({
      userId: actorUser?.id,
      userEmail: actorUser?.email,
      action: "DELETE",
      module: "TASKS",
      entityType: "Task",
      entityId: id,
      details: `Deleted task ${task.taskNumber}: ${task.title}`,
    });

    return {
      success: true,
      message: `Task ${task.taskNumber} deleted successfully`,
    };
  }

  async logHours(
    id: string,
    hours: number,
    notes?: string,
    actorStaffId?: string,
    actorUser?: any,
  ) {
    if (!hours || hours <= 0 || hours > 500) {
      throw new BadRequestException(
        "Logged hours must be greater than zero and up to 500 hours",
      );
    }

    actorStaffId = await this.ensureActorStaffId(
      actorStaffId,
      actorUser?.id,
      actorUser?.email,
    );
    const task = await this.prisma.task.findUnique({
      where: { id },
      include: {
        team: { select: { leaderStaffId: true } },
        department: { select: { headStaffId: true } },
      },
    });
    if (!task) throw new NotFoundException("Task not found");

    const isAdmin = this.isAdminUser(actorUser);
    const isTeamMember = await this.isMemberOfTaskTeam(
      task.teamId,
      actorStaffId,
    );
    if (!isAdmin && !this.isTaskParticipant(task, actorStaffId, isTeamMember)) {
      throw new ForbiddenException(
        "Security restriction: Only assigned/involved members or admins can log hours on this task",
      );
    }

    const updated = await this.prisma.task.update({
      where: { id },
      data: {
        actualHours: { increment: Number(hours) },
      },
    });

    const effectiveStaffId =
      actorStaffId || task.createdByStaffId || task.assignedByStaffId;
    if (effectiveStaffId) {
      await this.prisma.taskActivity.create({
        data: {
          taskId: id,
          staffId: effectiveStaffId,
          action: "LOG_HOURS",
          oldValue: `${task.actualHours} hrs`,
          newValue: `${updated.actualHours} hrs (+${hours} hrs)${notes ? ": " + notes : ""}`,
        },
      });
    }

    return updated;
  }

  async getTaskStats(staffId?: string, actorUser?: any) {
    const now = new Date();
    const isAdmin = this.isAdminUser(actorUser);
    const resolvedStaffId = await this.ensureActorStaffId(
      staffId,
      actorUser?.id,
      actorUser?.email,
    );

    const allTasks = await this.prisma.task.findMany({
      select: {
        id: true,
        status: true,
        priority: true,
        dueDate: true,
        progress: true,
        assigneeStaffId: true,
        createdByStaffId: true,
        assignedByStaffId: true,
        ownerStaffId: true,
        supportingMemberIdsJson: true,
        blockerMemberIdsJson: true,
      },
    });

    const visibleTasks = isAdmin
      ? allTasks
      : resolvedStaffId
        ? allTasks.filter((t) => this.isTaskParticipant(t, resolvedStaffId))
        : [];

    const total = visibleTasks.length;
    const completed = visibleTasks.filter((t) => t.status === "COMPLETED").length;
    const pending = visibleTasks.filter((t) =>
      ["DRAFT", "CREATED", "ASSIGNED", "ACCEPTED", "PENDING"].includes(
        t.status,
      ),
    ).length;
    const inProgress = visibleTasks.filter(
      (t) => t.status === "IN_PROGRESS",
    ).length;
    const review = visibleTasks.filter((t) =>
      ["REVIEW", "RETURNED"].includes(t.status),
    ).length;
    const overdue = visibleTasks.filter(
      (t) =>
        t.status !== "COMPLETED" &&
        t.status !== "CANCELLED" &&
        t.status !== "DRAFT" &&
        t.dueDate &&
        new Date(t.dueDate) < now,
    ).length;
    const critical = visibleTasks.filter(
      (t) =>
        t.priority === "CRITICAL" &&
        t.status !== "COMPLETED" &&
        t.status !== "CANCELLED",
    ).length;

    let myTotal = 0;
    let myCompleted = 0;
    let myPending = 0;
    let myOverdue = 0;

    if (resolvedStaffId) {
      const myTasks = visibleTasks.filter(
        (t) => t.assigneeStaffId === resolvedStaffId,
      );
      myTotal = myTasks.length;
      myCompleted = myTasks.filter((t) => t.status === "COMPLETED").length;
      myPending = myTasks.filter((t) => t.status !== "COMPLETED").length;
      myOverdue = myTasks.filter(
        (t) =>
          t.status !== "COMPLETED" && t.dueDate && new Date(t.dueDate) < now,
      ).length;
    }

    return {
      total,
      pending,
      inProgress,
      review,
      completed,
      overdue,
      critical,
      isAdminScope: isAdmin,
      completionRate: total > 0 ? Math.round((completed / total) * 100) : 0,
      myStats: {
        total: myTotal,
        completed: myCompleted,
        pending: myPending,
        overdue: myOverdue,
      },
    };
  }

  async updateChecklist(
    taskId: string,
    items: any[],
    actorStaffId?: string,
    actorUser?: any,
  ) {
    actorStaffId = await this.ensureActorStaffId(
      actorStaffId,
      actorUser?.id,
      actorUser?.email,
    );
    const task = await this.prisma.task.findUnique({
      where: { id: taskId },
      include: {
        team: { select: { leaderStaffId: true } },
        department: { select: { headStaffId: true } },
      },
    });
    if (!task) throw new NotFoundException("Task not found");

    const isAdmin = this.isAdminUser(actorUser);
    const isTeamMember = await this.isMemberOfTaskTeam(
      task.teamId,
      actorStaffId,
    );
    if (!isAdmin && !this.isTaskParticipant(task, actorStaffId, isTeamMember)) {
      throw new ForbiddenException(
        "Security restriction: Only task participants or admins can update checklist items",
      );
    }

    const cleanItems = Array.isArray(items)
      ? items
          .filter((item) => item && String(item.title || "").trim().length > 0)
          .map((item, idx) => ({
            id: String(item.id || `chk_${Date.now()}_${idx}`),
            title: this.sanitizeText(String(item.title))!,
            done: Boolean(item.done),
          }))
      : [];

    const doneCount = cleanItems.filter((i) => i.done).length;
    const autoProgress =
      cleanItems.length > 0
        ? Math.round((doneCount / cleanItems.length) * 100)
        : task.progress;

    const updated = await this.prisma.task.update({
      where: { id: taskId },
      data: {
        checklistJson: cleanItems.length ? JSON.stringify(cleanItems) : null,
        progress:
          task.status === "COMPLETED" || task.status === "CANCELLED"
            ? task.progress
            : autoProgress,
      },
    });

    const effectiveStaffId = actorStaffId || task.createdByStaffId;
    if (effectiveStaffId) {
      await this.prisma.taskActivity.create({
        data: {
          taskId,
          staffId: effectiveStaffId,
          action: "CHECKLIST_UPDATED",
          newValue: `${doneCount}/${cleanItems.length} completed`,
        },
      });
    }

    const [hydrated] = await this.hydrateTasks([updated]);
    return hydrated;
  }

  handleAttachmentUpload(file: Express.Multer.File) {
    if (!file) {
      throw new BadRequestException("No file uploaded");
    }
    const ext = path.extname(file.originalname || "").toLowerCase();
    const allowedExts = [
      ".pdf",
      ".xls",
      ".xlsx",
      ".csv",
      ".doc",
      ".docx",
      ".png",
      ".jpg",
      ".jpeg",
      ".webp",
      ".gif",
    ];
    if (!allowedExts.includes(ext)) {
      try {
        fs.unlinkSync(file.path);
      } catch (_) {}
      throw new BadRequestException(
        "Unsupported attachment type. Allowed: PDF, Excel (.xls/.xlsx/.csv), Word (.doc/.docx), and Images (.png/.jpg/.webp).",
      );
    }
    const fileType = [".png", ".jpg", ".jpeg", ".webp", ".gif"].includes(ext)
      ? "IMAGE"
      : ext === ".pdf"
        ? "PDF"
        : [".xls", ".xlsx", ".csv"].includes(ext)
          ? "EXCEL"
          : "WORD";

    return {
      id: path.parse(file.filename).name,
      fileName: file.filename,
      originalName: file.originalname,
      mimeType: file.mimetype,
      fileType,
      sizeBytes: file.size,
      url: `/api/v1/tasks/attachments/${file.filename}`,
      uploadedAt: new Date().toISOString(),
    };
  }

  async authorizeAttachmentAccess(filename: string, actorUser: any) {
    if (!actorUser?.id) {
      throw new ForbiddenException("Authentication required");
    }
    if (this.isAdminUser(actorUser)) return true;

    const matchingTask = await this.prisma.task.findFirst({
      where: { attachmentsJson: { contains: filename } },
      select: {
        id: true,
        assigneeStaffId: true,
        createdByStaffId: true,
        assignedByStaffId: true,
        ownerStaffId: true,
        supportingMemberIdsJson: true,
        blockerMemberIdsJson: true,
        teamId: true,
      },
    });
    if (!matchingTask) {
      throw new NotFoundException("Task attachment not found");
    }
    const staffId = await this.ensureActorStaffId(
      actorUser?.staffId,
      actorUser?.id,
      actorUser?.email,
    );
    const isTeamMember = await this.isMemberOfTaskTeam(
      matchingTask.teamId,
      staffId,
    );
    if (!this.isTaskParticipant(matchingTask, staffId, isTeamMember)) {
      throw new ForbiddenException(
        "Security restriction: You do not have access to this task attachment",
      );
    }
    return true;
  }

  async buildMonthlyTasksExcelExport(
    query: {
      month?: string;
      departmentName?: string;
      status?: string;
      priority?: string;
      assigneeStaffId?: string;
      search?: string;
    },
    actorUser: any,
  ): Promise<{ filename: string; content: string }> {
    if (!this.isAdminUser(actorUser)) {
      throw new ForbiddenException(
        "Only administrators can export monthly task reports across all employees",
      );
    }

    const now = new Date();
    const defaultMonth = `${now.getUTCFullYear()}-${String(now.getUTCMonth() + 1).padStart(2, "0")}`;
    const rawMonth = String(query?.month || defaultMonth).trim();
    if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(rawMonth)) {
      throw new BadRequestException("month must be formatted as YYYY-MM");
    }

    const [yearNum, monthNum] = rawMonth.split("-").map(Number);
    const monthStart = new Date(Date.UTC(yearNum, monthNum - 1, 1, 0, 0, 0, 0));
    const monthEnd = new Date(Date.UTC(yearNum, monthNum, 0, 23, 59, 59, 999));

    const andClauses: any[] = [
      {
        OR: [
          { createdAt: { gte: monthStart, lte: monthEnd } },
          { dueDate: { gte: monthStart, lte: monthEnd } },
          { updatedAt: { gte: monthStart, lte: monthEnd } },
        ],
      },
    ];

    if (query?.status && query.status !== "ALL") {
      andClauses.push({ status: query.status });
    }
    if (query?.priority && query.priority !== "ALL") {
      andClauses.push({ priority: query.priority });
    }
    if (query?.assigneeStaffId && query.assigneeStaffId !== "ALL") {
      andClauses.push({ assigneeStaffId: query.assigneeStaffId });
    }
    if (query?.departmentName && query.departmentName !== "ALL") {
      andClauses.push({
        OR: [
          {
            departmentName: {
              equals: query.departmentName,
              mode: "insensitive",
            },
          },
          {
            department: {
              name: { equals: query.departmentName, mode: "insensitive" },
            },
          },
        ],
      });
    }
    const safeSearch = this.sanitizeText(
      String(query?.search || "").slice(0, 120),
    );
    if (safeSearch) {
      andClauses.push({
        OR: [
          { title: { contains: safeSearch, mode: "insensitive" } },
          { taskNumber: { contains: safeSearch, mode: "insensitive" } },
          { description: { contains: safeSearch, mode: "insensitive" } },
        ],
      });
    }

    const tasks = await this.prisma.task.findMany({
      where: { AND: andClauses },
      include: {
        department: { select: { id: true, name: true } },
        assignee: { select: { id: true, fullName: true, employeeId: true } },
        assigner: { select: { id: true, fullName: true, employeeId: true } },
        creator: { select: { id: true, fullName: true, employeeId: true } },
      },
      orderBy: [{ createdAt: "desc" }, { priority: "desc" }],
    });

    const hydrated = await this.hydrateTasks(tasks);

    const monthNames = [
      "January",
      "February",
      "March",
      "April",
      "May",
      "June",
      "July",
      "August",
      "September",
      "October",
      "November",
      "December",
    ];
    const monthLabel = `${monthNames[monthNum - 1]} ${yearNum}`;

    // Identify all Sundays in that month for clarity in monthly header
    const daysInMonth = monthEnd.getUTCDate();
    const sundayDates: string[] = [];
    for (let day = 1; day <= daysInMonth; day++) {
      const dt = new Date(Date.UTC(yearNum, monthNum - 1, day));
      if (dt.getUTCDay() === 0) {
        sundayDates.push(
          `${rawMonth}-${String(day).padStart(2, "0")}`,
        );
      }
    }

    const total = hydrated.length;
    const completed = hydrated.filter((t) => t.status === "COMPLETED").length;
    const inProgress = hydrated.filter((t) =>
      ["IN_PROGRESS", "REVIEW", "RETURNED"].includes(t.status),
    ).length;
    const pending = hydrated.filter((t) =>
      ["DRAFT", "CREATED", "ASSIGNED", "ACCEPTED", "PENDING"].includes(
        t.status,
      ),
    ).length;
    const blockedCount = hydrated.filter(
      (t) => Array.isArray(t.blockers) && t.blockers.length > 0,
    ).length;
    const overdue = hydrated.filter(
      (t) =>
        t.status !== "COMPLETED" &&
        t.status !== "CANCELLED" &&
        t.status !== "DRAFT" &&
        t.dueDate &&
        new Date(t.dueDate) < now,
    ).length;
    const critical = hydrated.filter(
      (t) =>
        String(t.priority || "").toUpperCase() === "CRITICAL" &&
        t.status !== "COMPLETED" &&
        t.status !== "CANCELLED",
    ).length;

    const escHtml = (val: any) =>
      (val == null ? "" : String(val))
        .replace(/&/g, "&amp;")
        .replace(/</g, "&lt;")
        .replace(/>/g, "&gt;")
        .replace(/"/g, "&quot;")
        .replace(/\r?\n/g, "<br/>");

    const fmtDate = (d: any) => {
      if (!d) return "-";
      const parsed = new Date(d);
      if (Number.isNaN(parsed.getTime())) return "-";
      return parsed.toISOString().slice(0, 10);
    };

    const rowsHtml =
      hydrated.length === 0
        ? `<tr><td colspan="15" style="text-align:center;padding:16px;color:#64748B;">No tasks recorded for ${escHtml(monthLabel)}</td></tr>`
        : hydrated
            .map((t: any, idx: number) => {
              const isOverdue =
                t.status !== "COMPLETED" &&
                t.status !== "CANCELLED" &&
                t.status !== "DRAFT" &&
                t.dueDate &&
                new Date(t.dueDate) < now;
              const isCompleted = t.status === "COMPLETED";
              const blockerNames = Array.isArray(t.blockers)
                ? t.blockers.map((b: any) => b.fullName || b.id).join(", ")
                : "";
              const hasBlockers = blockerNames.length > 0;

              const rowBg = isOverdue
                ? "#FEE2E2"
                : isCompleted
                  ? "#ECFDF5"
                  : hasBlockers
                    ? "#FEF3C7"
                    : idx % 2 === 0
                      ? "#FFFFFF"
                      : "#F8FAFC";

              const statusColor = isOverdue
                ? "#991B1B"
                : isCompleted
                  ? "#065F46"
                  : hasBlockers
                    ? "#92400E"
                    : "#1E293B";

              const senderName =
                t.assigner?.fullName || t.creator?.fullName || "-";
              const deptName = t.department?.name || t.departmentName || "-";

              return `<tr style="background-color:${rowBg};vertical-align:top;">
                <td style="mso-number-format:'\\@';font-weight:700;white-space:nowrap;">${escHtml(t.taskNumber || t.id)}</td>
                <td style="mso-number-format:'\\@';white-space:nowrap;">${escHtml(fmtDate(t.createdAt))}</td>
                <td style="mso-number-format:'\\@';white-space:nowrap;color:${isOverdue ? "#991B1B" : "#111827"};font-weight:${isOverdue ? "700" : "400"};">${escHtml(fmtDate(t.dueDate))}</td>
                <td style="font-weight:600;min-width:220px;">${escHtml(t.title)}</td>
                <td>${escHtml(t.taskCategory || "-")}</td>
                <td>${escHtml(deptName)}</td>
                <td style="font-weight:600;">${escHtml(t.assignee?.fullName || "Unassigned")}</td>
                <td>${escHtml(senderName)}</td>
                <td style="color:${hasBlockers ? "#92400E" : "#475569"};font-weight:${hasBlockers ? "600" : "400"};">${escHtml(blockerNames || "-")}</td>
                <td style="font-weight:600;">${escHtml(t.priority || "MEDIUM")}</td>
                <td style="text-align:right;">${Number(t.progress || 0)}%</td>
                <td style="color:${statusColor};font-weight:700;white-space:nowrap;">${escHtml(isOverdue ? `${t.status} (OVERDUE)` : t.status)}</td>
                <td style="text-align:right;">${Number(t.estimatedHours || 0).toFixed(1)}</td>
                <td style="text-align:right;">${Number(t.actualHours || 0).toFixed(1)}</td>
                <td style="white-space:pre-wrap;min-width:180px;">${escHtml(t.dependenciesBlockers || t.remarks || t.expectedDeliverables || "-")}</td>
              </tr>`;
            })
            .join("\n");

    await this.auditService.log({
      userId: actorUser?.id,
      userEmail: actorUser?.email,
      action: "EXPORT",
      module: "TASKS",
      entityType: "MonthlyTaskReport",
      entityId: rawMonth,
      details: `Exported monthly task report for ${rawMonth} (${total} tasks)`,
    });

    const content = `<html xmlns:o="urn:schemas-microsoft-com:office:office" xmlns:x="urn:schemas-microsoft-com:office:excel" xmlns="http://www.w3.org/TR/REC-html40">
<head>
<meta http-equiv="Content-Type" content="text/html; charset=utf-8" />
<!--[if gte mso 9]><xml>
<x:ExcelWorkbook><x:ExcelWorksheets><x:ExcelWorksheet>
<x:Name>Monthly Task Report</x:Name>
<x:WorksheetOptions><x:DisplayGridlines/></x:WorksheetOptions>
</x:ExcelWorksheet></x:ExcelWorksheets></x:ExcelWorkbook>
</xml><![endif]-->
<style>
  body { font-family: Calibri, Arial, sans-serif; font-size: 11pt; color: #111827; }
  table { border-collapse: collapse; width: 100%; }
  th, td { border: 1px solid #CBD5E1; padding: 6px 8px; text-align: left; }
  th { background-color: #F26522; color: #FFFFFF; font-weight: bold; }
</style>
</head>
<body>
  <table>
    <tr>
      <td colspan="15" style="background-color:#0F172A;color:#FFFFFF;font-size:14pt;font-weight:bold;padding:10px;">
        SAARK EXPLORATION PVT. LTD. — Admin Monthly Task Management Report (${escHtml(monthLabel)})
      </td>
    </tr>
    <tr>
      <td colspan="15" style="background-color:#F1F5F9;color:#334155;font-size:10pt;padding:7px;">
        <strong>Total Tasks:</strong> ${total} &nbsp;|&nbsp;
        <strong>Completed:</strong> ${completed} &nbsp;|&nbsp;
        <strong>In Progress / Review:</strong> ${inProgress} &nbsp;|&nbsp;
        <strong>Pending:</strong> ${pending} &nbsp;|&nbsp;
        <strong>Overdue:</strong> ${overdue} &nbsp;|&nbsp;
        <strong>With Blockers (Locked):</strong> ${blockedCount} &nbsp;|&nbsp;
        <strong>Critical:</strong> ${critical} &nbsp;|&nbsp;
        <strong>Official Holidays (Sundays in ${escHtml(rawMonth)}):</strong> ${escHtml(sundayDates.join(", "))}
      </td>
    </tr>
    <tr>
      <th style="width:110px;">Task ID</th>
      <th style="width:95px;">Created Date</th>
      <th style="width:95px;">Due Date</th>
      <th style="width:240px;">Task Title</th>
      <th style="width:145px;">Category</th>
      <th style="width:130px;">Department</th>
      <th style="width:155px;">Assigned To (Received)</th>
      <th style="width:155px;">Assigned By (Sent)</th>
      <th style="width:165px;">Blockers (Locked By)</th>
      <th style="width:90px;">Priority</th>
      <th style="width:75px;">Progress</th>
      <th style="width:130px;">Status</th>
      <th style="width:75px;">Est. Hrs</th>
      <th style="width:75px;">Actual Hrs</th>
      <th style="width:220px;">Blocker Details / Remarks</th>
    </tr>
    ${rowsHtml}
  </table>
</body>
</html>`;

    return {
      filename: `saark_monthly_task_report_${rawMonth}.xls`,
      content,
    };
  }
}
