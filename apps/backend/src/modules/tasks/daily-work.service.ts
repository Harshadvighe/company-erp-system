import {
  Injectable,
  BadRequestException,
  ForbiddenException,
  NotFoundException,
  OnModuleInit,
  Logger,
} from '@nestjs/common';
import * as fs from 'fs';
import * as path from 'path';
import { PrismaService } from '../../core/database/prisma.service';
import { AuditService } from '../../core/audit/audit.service';

export interface DailyWorkAttachment {
  id: string;
  fileName: string;
  originalName: string;
  mimeType: string;
  mediaType: 'PHOTO' | 'VIDEO';
  sizeBytes: number;
  url: string;
  uploadedAt: string;
}

@Injectable()
export class DailyWorkService implements OnModuleInit {
  private readonly logger = new Logger(DailyWorkService.name);
  private readonly defaultTzOffsetMinutes = 330; // Asia/Kolkata (+05:30)

  constructor(
    private readonly prisma: PrismaService,
    private readonly auditService: AuditService,
  ) {}

  async onModuleInit() {
    try {
      await this.prisma.$executeRawUnsafe(`
        CREATE TABLE IF NOT EXISTS "daily_work_logs" (
          "id" TEXT NOT NULL PRIMARY KEY,
          "user_id" TEXT NOT NULL,
          "staff_id" TEXT,
          "employee_name" TEXT NOT NULL,
          "employee_code" TEXT,
          "department_name" TEXT,
          "work_date" TEXT NOT NULL,
          "shift_name" TEXT NOT NULL DEFAULT 'General',
          "work_category" TEXT NOT NULL DEFAULT 'Operations',
          "hours_worked" DOUBLE PRECISION NOT NULL DEFAULT 8.0,
          "today_work" TEXT NOT NULL,
          "next_day_plan" TEXT NOT NULL,
          "blockers" TEXT,
          "attachments_json" TEXT,
          "status" TEXT NOT NULL DEFAULT 'ON_TIME',
          "is_late" BOOLEAN NOT NULL DEFAULT false,
          "is_backfill" BOOLEAN NOT NULL DEFAULT false,
          "has_alert" BOOLEAN NOT NULL DEFAULT false,
          "alert_message" TEXT,
          "supervisor_status" TEXT NOT NULL DEFAULT 'PENDING_REVIEW',
          "supervisor_remarks" TEXT,
          "reviewed_by_id" TEXT,
          "reviewed_by_name" TEXT,
          "reviewed_at" TIMESTAMP(3),
          "submitted_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
          "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
          "updated_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
        )
      `);
      await this.prisma.$executeRawUnsafe(
        `CREATE UNIQUE INDEX IF NOT EXISTS "daily_work_logs_user_id_work_date_key" ON "daily_work_logs"("user_id", "work_date")`,
      );
      await this.prisma.$executeRawUnsafe(
        `CREATE INDEX IF NOT EXISTS "daily_work_logs_work_date_idx" ON "daily_work_logs"("work_date")`,
      );
      await this.prisma.$executeRawUnsafe(
        `CREATE INDEX IF NOT EXISTS "daily_work_logs_user_id_idx" ON "daily_work_logs"("user_id")`,
      );
    } catch (err: any) {
      this.logger.warn(`daily_work_logs auto-init skipped: ${err?.message || err}`);
    }
  }

  getUploadDir(): string {
    const dir = path.resolve(process.cwd(), 'storage', 'daily_work');
    if (!fs.existsSync(dir)) {
      fs.mkdirSync(dir, { recursive: true });
    }
    return dir;
  }

  private getLocalDateParts(utcDate: Date, tzOffsetMinutes?: number) {
    const offset =
      typeof tzOffsetMinutes === 'number' && !Number.isNaN(tzOffsetMinutes)
        ? tzOffsetMinutes
        : this.defaultTzOffsetMinutes;
    const shifted = new Date(utcDate.getTime() + offset * 60 * 1000);
    const year = shifted.getUTCFullYear();
    const month = String(shifted.getUTCMonth() + 1).padStart(2, '0');
    const day = String(shifted.getUTCDate()).padStart(2, '0');
    const hour = shifted.getUTCHours();
    const minute = shifted.getUTCMinutes();
    return {
      dateStr: `${year}-${month}-${day}`,
      hour,
      minute,
      offset,
    };
  }

  private parseAttachments(raw?: string | null): DailyWorkAttachment[] {
    if (!raw) return [];
    try {
      const parsed = JSON.parse(raw);
      return Array.isArray(parsed) ? parsed : [];
    } catch {
      return [];
    }
  }

  private formatLog(log: any) {
    return {
      ...log,
      attachments: this.parseAttachments(log.attachmentsJson),
    };
  }

  private isAdminUser(actorUser: any): boolean {
    const roles: string[] = actorUser?.roles || [];
    const username = String(actorUser?.username || '').toLowerCase();
    return (
      username === 'saarkadmin' ||
      username === 'admin' ||
      roles.some((r) =>
        ['ROLE_ADMIN', 'ADMIN', 'SUPER_ADMIN'].includes(
          String(r).toUpperCase(),
        ),
      )
    );
  }

  private validateDateString(dateStr?: string): string {
    const trimmed = (dateStr || '').trim();
    if (!/^\d{4}-\d{2}-\d{2}$/.test(trimmed)) {
      throw new BadRequestException('workDate must be formatted as YYYY-MM-DD');
    }
    return trimmed;
  }

  private enumerateDates(fromStr: string, toStr: string): string[] {
    const start = new Date(`${fromStr}T00:00:00Z`);
    const end = new Date(`${toStr}T00:00:00Z`);
    if (Number.isNaN(start.getTime()) || Number.isNaN(end.getTime()) || start > end) {
      return [toStr];
    }
    const dates: string[] = [];
    const cur = new Date(start);
    let guard = 0;
    while (cur <= end && guard < 45) {
      const y = cur.getUTCFullYear();
      const m = String(cur.getUTCMonth() + 1).padStart(2, '0');
      const d = String(cur.getUTCDate()).padStart(2, '0');
      dates.push(`${y}-${m}-${d}`);
      cur.setUTCDate(cur.getUTCDate() + 1);
      guard++;
    }
    return dates;
  }

  async handleFileUpload(file: Express.Multer.File): Promise<DailyWorkAttachment> {
    if (!file) {
      throw new BadRequestException('No file received for upload');
    }
    const ext = path.extname(file.originalname || '').toLowerCase();
    const isPhoto =
      ['.jpg', '.jpeg', '.png', '.webp', '.gif'].includes(ext) ||
      file.mimetype?.startsWith('image/');
    const isVideo =
      ['.mp4', '.webm', '.mov', '.avi', '.mkv', '.m4v'].includes(ext) ||
      file.mimetype?.startsWith('video/');

    if (!isPhoto && !isVideo) {
      if (file.path && fs.existsSync(file.path)) {
        fs.unlinkSync(file.path);
      }
      throw new BadRequestException(
        'Only image (JPG, PNG, WEBP, GIF) and video (MP4, WEBM, MOV, AVI, MKV) files are supported',
      );
    }

    return {
      id: `${Date.now()}_${Math.random().toString(36).slice(2, 8)}`,
      fileName: file.filename,
      originalName: file.originalname || file.filename,
      mimeType: file.mimetype || (isVideo ? 'video/mp4' : 'image/jpeg'),
      mediaType: isVideo ? 'VIDEO' : 'PHOTO',
      sizeBytes: file.size || 0,
      url: `/api/v1/tasks/daily-work/media/${encodeURIComponent(file.filename)}`,
      uploadedAt: new Date().toISOString(),
    };
  }

  async getStatus(actorUser: any, tzOffsetMinutes?: number) {
    const now = new Date();
    const localNow = this.getLocalDateParts(now, tzOffsetMinutes);
    const yesterdayDate = new Date(now.getTime() - 24 * 60 * 60 * 1000);
    const localYesterday = this.getLocalDateParts(yesterdayDate, tzOffsetMinutes);

    const [todayLog, yesterdayLog] = await Promise.all([
      this.prisma.dailyWorkLog.findUnique({
        where: {
          userId_workDate: { userId: actorUser.id, workDate: localNow.dateStr },
        },
      }),
      this.prisma.dailyWorkLog.findUnique({
        where: {
          userId_workDate: {
            userId: actorUser.id,
            workDate: localYesterday.dateStr,
          },
        },
      }),
    ]);

    const isAlarmWindow = localNow.hour === 17 && localNow.minute >= 45;
    const isAfterSixPm = localNow.hour >= 18;
    const minutesUntilCutoff =
      localNow.hour < 18 ? (17 - localNow.hour) * 60 + (60 - localNow.minute) : 0;

    return {
      todayDate: localNow.dateStr,
      yesterdayDate: localYesterday.dateStr,
      localHour: localNow.hour,
      localMinute: localNow.minute,
      isAlarmWindow,
      isAfterSixPm,
      minutesUntilCutoff,
      todaySubmitted: Boolean(todayLog),
      yesterdaySubmitted: Boolean(yesterdayLog),
      needsReminder: isAlarmWindow && !todayLog,
      yesterdayNeedsBackfill: !yesterdayLog,
      todayLog: todayLog ? this.formatLog(todayLog) : null,
      yesterdayLog: yesterdayLog ? this.formatLog(yesterdayLog) : null,
    };
  }

  async submitDailyWork(
    dto: {
      workDate?: string;
      shiftName?: string;
      workCategory?: string;
      hoursWorked?: number;
      todayWork: string;
      nextDayPlan: string;
      blockers?: string;
      attachments?: DailyWorkAttachment[];
      tzOffsetMinutes?: number;
    },
    actorUser: any,
  ) {
    const now = new Date();
    const localNow = this.getLocalDateParts(now, dto.tzOffsetMinutes);
    const targetDate = dto.workDate
      ? this.validateDateString(dto.workDate)
      : localNow.dateStr;

    if (targetDate > localNow.dateStr) {
      throw new BadRequestException('Cannot submit daily work for a future date');
    }

    const todayWork = (dto.todayWork || '').replace(/<[^>]*>/g, '').trim();
    const nextDayPlan = (dto.nextDayPlan || '').replace(/<[^>]*>/g, '').trim();
    const blockers = (dto.blockers || '').replace(/<[^>]*>/g, '').trim() || null;

    const allowedShifts = ['General', 'Day Shift', 'Night Shift'];
    const shiftName = allowedShifts.includes((dto.shiftName || '').trim())
      ? (dto.shiftName || '').trim()
      : 'General';

    const allowedCategories = [
      'Operations',
      'Production',
      'Engineering',
      'Quality',
      'Maintenance',
      'Project Site',
      'Administration',
    ];
    const workCategory = allowedCategories.includes((dto.workCategory || '').trim())
      ? (dto.workCategory || '').trim()
      : 'Operations';

    const parsedHours =
      typeof dto.hoursWorked === 'number' && !Number.isNaN(dto.hoursWorked)
        ? dto.hoursWorked
        : Number(dto.hoursWorked);
    const hoursWorked =
      !Number.isNaN(parsedHours) && parsedHours > 0
        ? Math.min(24, Math.max(0.5, Math.round(parsedHours * 2) / 2))
        : 8.0;

    if (todayWork.length < 3) {
      throw new BadRequestException(
        "Please enter today's completed work (at least 3 characters)",
      );
    }
    if (nextDayPlan.length < 3) {
      throw new BadRequestException(
        "Please enter next day's planned work (at least 3 characters)",
      );
    }

    const attachments: DailyWorkAttachment[] = Array.isArray(dto.attachments)
      ? dto.attachments
          .filter((a) => a && typeof a === 'object' && a.fileName)
          .slice(0, 12)
      : [];

    const isBackfill = targetDate < localNow.dateStr;
    const isAfterCutoffSameDay =
      targetDate === localNow.dateStr && localNow.hour >= 18;
    const isLate = isBackfill || isAfterCutoffSameDay;
    const hasAlert = isLate;

    const hh = String(localNow.hour).padStart(2, '0');
    const mm = String(localNow.minute).padStart(2, '0');

    let status = 'ON_TIME';
    let alertMessage: string | null = null;
    if (isBackfill) {
      status = 'PREVIOUS_DAY_BACKFILL';
      alertMessage = `ALERT: Previous day update filled late on ${localNow.dateStr} at ${hh}:${mm}`;
    } else if (isAfterCutoffSameDay) {
      status = 'LATE_AFTER_6PM';
      alertMessage = `ALERT: Submitted after 6:00 PM cutoff (${hh}:${mm})`;
    }

    const userRecord = await this.prisma.user.findUnique({
      where: { id: actorUser.id },
      include: {
        department: { select: { name: true } },
        staff: { select: { id: true, employeeId: true } },
      },
    });

    const employeeName =
      userRecord?.fullName || actorUser.fullName || actorUser.username || 'Employee';
    const employeeCode = userRecord?.staff?.employeeId || null;
    const departmentName =
      userRecord?.department?.name || actorUser.department || null;
    const staffId = userRecord?.staff?.id || actorUser.staffId || null;

    const existing = await this.prisma.dailyWorkLog.findUnique({
      where: {
        userId_workDate: { userId: actorUser.id, workDate: targetDate },
      },
    });

    const log = existing
      ? await this.prisma.dailyWorkLog.update({
          where: { id: existing.id },
          data: {
            staffId,
            employeeName,
            employeeCode,
            departmentName,
            shiftName,
            workCategory,
            hoursWorked,
            todayWork,
            nextDayPlan,
            blockers,
            attachmentsJson: JSON.stringify(attachments),
            status,
            isLate,
            isBackfill,
            hasAlert,
            alertMessage,
            supervisorStatus: 'PENDING_REVIEW',
            submittedAt: now,
          },
        })
      : await this.prisma.dailyWorkLog.create({
          data: {
            userId: actorUser.id,
            staffId,
            employeeName,
            employeeCode,
            departmentName,
            workDate: targetDate,
            shiftName,
            workCategory,
            hoursWorked,
            todayWork,
            nextDayPlan,
            blockers,
            attachmentsJson: JSON.stringify(attachments),
            status,
            isLate,
            isBackfill,
            hasAlert,
            alertMessage,
            supervisorStatus: 'PENDING_REVIEW',
            submittedAt: now,
          },
        });

    await this.auditService.log({
      userId: actorUser.id,
      userEmail: actorUser.email,
      action: existing ? 'UPDATE' : 'CREATE',
      module: 'TASKS',
      entityType: 'DailyWorkLog',
      entityId: log.id,
      details: `Daily work ${existing ? 'updated' : 'submitted'} for ${targetDate} (${status})${alertMessage ? ' - ' + alertMessage : ''}`,
    });

    return this.formatLog(log);
  }

  async authorizeMediaAccess(fileName: string, actorUser: any): Promise<void> {
    if (!actorUser?.id) {
      throw new ForbiddenException('Authentication required to view attachments');
    }
    if (this.isAdminUser(actorUser)) {
      return;
    }
    const referencingLogs = await this.prisma.dailyWorkLog.findMany({
      where: {
        attachmentsJson: { contains: fileName },
      },
      select: { userId: true },
    });
    if (
      referencingLogs.length > 0 &&
      referencingLogs.every((entry) => entry.userId !== actorUser.id)
    ) {
      throw new ForbiddenException(
        'You do not have permission to access another employee’s daily work attachment',
      );
    }
  }

  async reviewDailyWork(
    id: string,
    dto: { status: string; remarks?: string },
    actorUser: any,
  ) {
    if (!this.isAdminUser(actorUser)) {
      throw new ForbiddenException(
        'Only Admin can sign off or review daily work logs',
      );
    }
    const existing = await this.prisma.dailyWorkLog.findUnique({ where: { id } });
    if (!existing) throw new NotFoundException('Daily work entry not found');

    const normalizedStatus = (dto.status || '').trim().toUpperCase();
    if (!['APPROVED', 'FLAGGED', 'PENDING_REVIEW'].includes(normalizedStatus)) {
      throw new BadRequestException(
        'Review status must be APPROVED, FLAGGED, or PENDING_REVIEW',
      );
    }

    const remarks = (dto.remarks || '').replace(/<[^>]*>/g, '').trim() || null;
    const reviewerName =
      actorUser.fullName || actorUser.username || 'Admin';

    const updated = await this.prisma.dailyWorkLog.update({
      where: { id },
      data: {
        supervisorStatus: normalizedStatus,
        supervisorRemarks: remarks,
        reviewedById: actorUser.id,
        reviewedByName: reviewerName,
        reviewedAt: new Date(),
      },
    });

    await this.auditService.log({
      userId: actorUser.id,
      userEmail: actorUser.email,
      action: 'UPDATE',
      module: 'TASKS',
      entityType: 'DailyWorkLog',
      entityId: id,
      details: `Admin ${reviewerName} marked daily work (${existing.workDate}) as ${normalizedStatus}${remarks ? ' - ' + remarks : ''}`,
    });

    return this.formatLog(updated);
  }

  async deleteDailyWork(id: string, actorUser: any) {
    const log = await this.prisma.dailyWorkLog.findUnique({ where: { id } });
    if (!log) throw new NotFoundException('Daily work entry not found');
    if (log.userId !== actorUser.id && !this.isAdminUser(actorUser)) {
      throw new ForbiddenException('You can only delete your own daily work entry');
    }
    await this.prisma.dailyWorkLog.delete({ where: { id } });
    return { success: true };
  }

  async getReport(
    query: {
      from?: string;
      to?: string;
      scope?: string;
      alertOnly?: boolean;
      search?: string;
      department?: string;
      statusFilter?: string;
      tzOffsetMinutes?: number;
    },
    actorUser: any,
  ) {
    const now = new Date();
    const localNow = this.getLocalDateParts(now, query.tzOffsetMinutes);
    const yesterdayStr = this.getLocalDateParts(
      new Date(now.getTime() - 24 * 60 * 60 * 1000),
      query.tzOffsetMinutes,
    ).dateStr;
    const defaultFrom = this.getLocalDateParts(
      new Date(now.getTime() - 6 * 24 * 60 * 60 * 1000),
      query.tzOffsetMinutes,
    ).dateStr;

    const from = query.from ? this.validateDateString(query.from) : defaultFrom;
    const to = query.to ? this.validateDateString(query.to) : localNow.dateStr;
    const canViewAll = this.isAdminUser(actorUser);
    const scope = query.scope === 'all' && canViewAll ? 'all' : 'mine';
    const searchQ = (query.search || '').trim().toLowerCase();
    const deptFilter = (query.department || '').trim().toLowerCase();
    const statusFilter = (query.statusFilter || '').trim().toUpperCase();

    const logs = await this.prisma.dailyWorkLog.findMany({
      where: {
        ...(scope === 'mine' ? { userId: actorUser.id } : {}),
        workDate: { gte: from, lte: to },
      },
      orderBy: [{ workDate: 'desc' }, { submittedAt: 'desc' }],
    });

    // Determine baseline date so we don't flag unsubmitted historical dates before tracking started
    const earliestLog = await this.prisma.dailyWorkLog.findFirst({
      orderBy: { workDate: 'asc' },
      select: { workDate: true },
    });
    const missedFloorDate =
      earliestLog && earliestLog.workDate < yesterdayStr
        ? earliestLog.workDate
        : yesterdayStr;

    const dates = this.enumerateDates(from, to).filter(
      (d) => d <= localNow.dateStr,
    );

    const employees =
      scope === 'all'
        ? await this.prisma.user.findMany({
            where: { status: 'ACTIVE' },
            select: {
              id: true,
              fullName: true,
              username: true,
              department: { select: { name: true } },
              staff: { select: { employeeId: true } },
            },
            orderBy: { fullName: 'asc' },
          })
        : [
            {
              id: actorUser.id,
              fullName: actorUser.fullName || actorUser.username,
              username: actorUser.username,
              department: { name: actorUser.department || null },
              staff: { employeeId: actorUser.employeeId || null },
            },
          ];

    const logMap = new Map<string, any>();
    for (const l of logs) {
      logMap.set(`${l.userId}__${l.workDate}`, this.formatLog(l));
    }

    const reportRows: any[] = [];
    const departmentSet = new Set<string>();
    let alertCount = 0;
    let onTimeCount = 0;
    let missedCount = 0;
    let lateCount = 0;
    let totalSubmitted = 0;
    let totalHours = 0;
    let approvedCount = 0;

    for (const d of [...dates].reverse()) {
      const cutoffPassedForDate =
        d < localNow.dateStr || (d === localNow.dateStr && localNow.hour >= 18);
      const isAlarmWindowNow =
        d === localNow.dateStr && localNow.hour === 17 && localNow.minute >= 45;
      const shouldTrackMissed = d >= missedFloorDate;

      for (const emp of employees) {
        const key = `${emp.id}__${d}`;
        const existing = logMap.get(key);
        let row: any = null;

        if (existing) {
          totalSubmitted++;
          const hrs =
            typeof existing.hoursWorked === 'number'
              ? existing.hoursWorked
              : 8.0;
          totalHours += hrs;
          if (existing.supervisorStatus === 'APPROVED') {
            approvedCount++;
          }
          if (existing.hasAlert) {
            alertCount++;
            lateCount++;
          } else {
            onTimeCount++;
          }
          const deptName = existing.departmentName || emp.department?.name || '';
          if (deptName) departmentSet.add(deptName);
          row = {
            id: existing.id,
            workDate: d,
            userId: emp.id,
            employeeName: existing.employeeName,
            employeeCode: existing.employeeCode || emp.staff?.employeeId || '',
            departmentName: deptName,
            shiftName: existing.shiftName || 'General',
            workCategory: existing.workCategory || 'Operations',
            hoursWorked: hrs,
            todayWork: existing.todayWork,
            nextDayPlan: existing.nextDayPlan,
            blockers: existing.blockers || null,
            attachments: existing.attachments,
            attachmentCount: existing.attachments.length,
            status: existing.status,
            isLate: existing.isLate,
            isBackfill: existing.isBackfill,
            hasAlert: existing.hasAlert,
            alertMessage: existing.alertMessage,
            supervisorStatus: existing.supervisorStatus || 'PENDING_REVIEW',
            supervisorRemarks: existing.supervisorRemarks || null,
            reviewedByName: existing.reviewedByName || null,
            reviewedAt: existing.reviewedAt || null,
            submittedAt: existing.submittedAt,
          };
        } else if (d === localNow.dateStr || shouldTrackMissed) {
          const hasAlert =
            (cutoffPassedForDate && shouldTrackMissed) || isAlarmWindowNow;
          const status = cutoffPassedForDate
            ? 'MISSED'
            : isAlarmWindowNow
              ? 'DUE_SOON'
              : 'PENDING';
          const alertMessage = cutoffPassedForDate
            ? 'ALERT: Work update missed before 6:00 PM'
            : isAlarmWindowNow
              ? 'REMINDER: Fill before 6:00 PM'
              : null;
          if (cutoffPassedForDate && shouldTrackMissed) {
            alertCount++;
            missedCount++;
          } else if (isAlarmWindowNow) {
            alertCount++;
          }
          const deptName = emp.department?.name || '';
          if (deptName) departmentSet.add(deptName);

          row = {
            id: null,
            workDate: d,
            userId: emp.id,
            employeeName: emp.fullName || emp.username,
            employeeCode: emp.staff?.employeeId || '',
            departmentName: deptName,
            shiftName: '-',
            workCategory: '-',
            hoursWorked: 0,
            todayWork: '',
            nextDayPlan: '',
            blockers: null,
            attachments: [],
            attachmentCount: 0,
            status,
            isLate: cutoffPassedForDate,
            isBackfill: false,
            hasAlert,
            alertMessage,
            supervisorStatus: 'NONE',
            supervisorRemarks: null,
            reviewedByName: null,
            reviewedAt: null,
            submittedAt: null,
          };
        }

        if (!row) continue;
        if (query.alertOnly && !row.hasAlert) continue;
        if (
          deptFilter &&
          deptFilter !== 'all' &&
          (row.departmentName || '').toLowerCase() !== deptFilter
        ) {
          continue;
        }
        if (statusFilter && statusFilter !== 'ALL') {
          if (statusFilter === 'APPROVED') {
            if (row.supervisorStatus !== 'APPROVED') continue;
          } else if (statusFilter === 'FLAGGED') {
            if (row.supervisorStatus !== 'FLAGGED') continue;
          } else if (statusFilter === 'LATE') {
            if (!['LATE_AFTER_6PM', 'PREVIOUS_DAY_BACKFILL'].includes(row.status)) {
              continue;
            }
          } else if (row.status !== statusFilter) {
            continue;
          }
        }
        if (searchQ) {
          const hay = [
            row.employeeName,
            row.employeeCode,
            row.departmentName,
            row.shiftName,
            row.workCategory,
            row.todayWork,
            row.nextDayPlan,
            row.blockers || '',
            row.workDate,
          ]
            .join(' ')
            .toLowerCase();
          if (!hay.includes(searchQ)) continue;
        }
        reportRows.push(row);
      }
    }

    const trackableCount = onTimeCount + lateCount + missedCount;
    const complianceRate =
      trackableCount > 0 ? Math.round((onTimeCount / trackableCount) * 100) : 100;

    return {
      from,
      to,
      scope,
      canViewAll,
      departments: [...departmentSet].sort((a, b) => a.localeCompare(b)),
      summary: {
        totalRows: reportRows.length,
        totalSubmitted,
        onTimeCount,
        lateCount,
        missedCount,
        alertCount,
        totalHours: Math.round(totalHours * 10) / 10,
        approvedCount,
        complianceRate,
      },
      rows: reportRows,
    };
  }

  async buildCsvExport(
    query: {
      from?: string;
      to?: string;
      scope?: string;
      alertOnly?: boolean;
      search?: string;
      department?: string;
      statusFilter?: string;
      tzOffsetMinutes?: number;
    },
    actorUser: any,
  ): Promise<{ filename: string; csv: string }> {
    const report = await this.getReport(query, actorUser);
    const escape = (val: any) => {
      const str = val == null ? '' : String(val);
      return `"${str.replace(/"/g, '""').replace(/\r?\n/g, ' ')}"`;
    };

    const headers = [
      'Date',
      'Employee',
      'Employee Code',
      'Department',
      'Shift',
      'Category',
      'Hours',
      "Today's Work",
      'Next Day Plan',
      'Blockers / Risks',
      'Attachments',
      'Compliance Status',
      'Alert',
      'Alert Details',
      'Supervisor Sign-Off',
      'Supervisor Remarks',
      'Submitted At',
    ];

    const lines = [headers.map(escape).join(',')];
    for (const row of report.rows) {
      lines.push(
        [
          row.workDate,
          row.employeeName,
          row.employeeCode,
          row.departmentName,
          row.shiftName,
          row.workCategory,
          row.hoursWorked || 0,
          row.todayWork || '(Not Submitted)',
          row.nextDayPlan || '-',
          row.blockers || '-',
          row.attachmentCount,
          row.status,
          row.hasAlert ? 'ALERT' : 'OK',
          row.alertMessage || '-',
          row.supervisorStatus || '-',
          row.supervisorRemarks || '-',
          row.submittedAt ? new Date(row.submittedAt).toISOString() : '-',
        ]
          .map(escape)
          .join(','),
      );
    }

    return {
      filename: `daily_work_report_${report.from}_to_${report.to}.csv`,
      csv: lines.join('\r\n'),
    };
  }
}
