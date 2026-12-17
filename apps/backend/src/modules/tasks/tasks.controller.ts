import {
  Controller,
  Get,
  Post,
  Put,
  Patch,
  Delete,
  Body,
  Param,
  Query,
  UseGuards,
  UseInterceptors,
  UploadedFile,
  Req,
  Res,
  BadRequestException,
  NotFoundException,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { diskStorage } from 'multer';
import * as fs from 'fs';
import * as path from 'path';
import { ApiTags, ApiOperation, ApiBearerAuth } from '@nestjs/swagger';
import { TasksService } from './tasks.service';
import { DailyWorkService } from './daily-work.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { PermissionsGuard } from '../../common/guards/permissions.guard';
import { RequirePermissions } from '../../common/decorators/permissions.decorator';

const dailyWorkUploadDir = path.resolve(process.cwd(), 'storage', 'daily_work');
const taskAttachmentsDir = path.resolve(process.cwd(), 'storage', 'tasks');

@ApiTags('Tasks')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard, PermissionsGuard)
@Controller('api/v1/tasks/attachments')
export class TaskAttachmentsController {
  constructor(private readonly tasksService: TasksService) {}

  @Get(':filename')
  @RequirePermissions('TASKS:VIEW')
  @ApiOperation({ summary: 'Download or preview uploaded task attachment' })
  async getAttachment(
    @Param('filename') filename: string,
    @Req() req: any,
    @Res() res: any,
  ) {
    const safeName = path.basename(filename || '');
    if (!safeName || !/^[a-zA-Z0-9._-]+$/.test(safeName)) {
      throw new BadRequestException('Invalid attachment filename');
    }
    await this.tasksService.authorizeAttachmentAccess(safeName, req.user);
    const fullPath = path.resolve(taskAttachmentsDir, safeName);
    if (!fs.existsSync(fullPath)) {
      throw new NotFoundException('Task attachment not found');
    }
    return res.sendFile(fullPath);
  }
}

@ApiTags('Tasks')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard, PermissionsGuard)
@Controller('api/v1/tasks/daily-work/media')
export class DailyWorkMediaController {
  constructor(private readonly dailyWorkService: DailyWorkService) {}

  @Get(':filename')
  @RequirePermissions('TASKS:VIEW')
  @ApiOperation({ summary: 'Serve uploaded daily work photo or video file' })
  async getMedia(
    @Param('filename') filename: string,
    @Req() req: any,
    @Res() res: any,
  ) {
    const safeName = path.basename(filename || '');
    if (!safeName || !/^[a-zA-Z0-9._-]+$/.test(safeName)) {
      throw new BadRequestException('Invalid media filename');
    }
    await this.dailyWorkService.authorizeMediaAccess(safeName, req.user);
    const fullPath = path.resolve(dailyWorkUploadDir, safeName);
    if (!fs.existsSync(fullPath)) {
      throw new NotFoundException('Media file not found');
    }
    return res.sendFile(fullPath);
  }
}

@ApiTags('Tasks')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard, PermissionsGuard)
@Controller('api/v1/tasks')
export class TasksController {
  constructor(
    private readonly tasksService: TasksService,
    private readonly dailyWorkService: DailyWorkService,
  ) {}

  @Get()
  @RequirePermissions('TASKS:VIEW')
  @ApiOperation({ summary: 'List tasks (Admin sees all employee tasks; Employee sees received, sent, and blocker tasks only)' })
  findAll(@Query() query: any, @Req() req: any) {
    return this.tasksService.findAll(query, req.user);
  }

  @Get('my-tasks')
  @RequirePermissions('TASKS:VIEW')
  @ApiOperation({ summary: 'List tasks assigned to, sent by, or blocked on logged-in user staff profile' })
  findMyTasks(@Req() req: any) {
    return this.tasksService.findMyTasks(req.user?.staffId, req.user);
  }

  @Get('my-led-teams')
  @RequirePermissions('TASKS:VIEW')
  @ApiOperation({ summary: 'List teams led by the logged-in staff member' })
  findMyLedTeams(@Req() req: any) {
    return this.tasksService.findMyLedTeams(req.user?.staffId);
  }

  @Get('assignees')
  @RequirePermissions('TASKS:VIEW')
  @ApiOperation({ summary: 'List active staff available for task assignment' })
  getAssignableStaff(@Req() req: any) {
    return this.tasksService.getAssignableStaff(req.user?.staffId, req.user);
  }

  @Get('stats/summary')
  @RequirePermissions('TASKS:VIEW')
  @ApiOperation({ summary: 'Get task analytics scoped by user role (Admin: all employees, Employee: own received/sent/blocker)' })
  getTaskStats(@Req() req: any) {
    return this.tasksService.getTaskStats(req.user?.staffId, req.user);
  }

  @Get('form-options')
  @RequirePermissions('TASKS:VIEW')
  @ApiOperation({ summary: 'Get task creation metadata options (staff, projects, milestones, departments, teams)' })
  getFormOptions(@Req() req: any) {
    return this.tasksService.getFormOptions(req.user?.staffId, req.user);
  }

  @Get('export/monthly')
  @RequirePermissions('TASKS:VIEW')
  @ApiOperation({ summary: 'Export monthly all-employee task report in formatted Excel (.xls) (Admin only)' })
  async exportMonthlyTasks(
    @Req() req: any,
    @Res() res: any,
    @Query('month') month?: string,
    @Query('departmentName') departmentName?: string,
    @Query('status') status?: string,
    @Query('priority') priority?: string,
    @Query('assigneeStaffId') assigneeStaffId?: string,
    @Query('search') search?: string,
  ) {
    const { filename, content } =
      await this.tasksService.buildMonthlyTasksExcelExport(
        {
          month,
          departmentName,
          status,
          priority,
          assigneeStaffId,
          search,
        },
        req.user,
      );
    res.setHeader('Content-Type', 'application/vnd.ms-excel; charset=utf-8');
    res.setHeader('Content-Disposition', `attachment; filename="${filename}"`);
    return res.send('\uFEFF' + content);
  }

  @Post('upload')
  @RequirePermissions('TASKS:CREATE')
  @ApiOperation({ summary: 'Upload task attachment (PDF, Excel, Word, Image)' })
  @UseInterceptors(
    FileInterceptor('file', {
      storage: diskStorage({
        destination: (_req, _file, cb) => {
          if (!fs.existsSync(taskAttachmentsDir)) {
            fs.mkdirSync(taskAttachmentsDir, { recursive: true });
          }
          cb(null, taskAttachmentsDir);
        },
        filename: (_req, file, cb) => {
          const ext = path.extname(file.originalname || '').toLowerCase();
          const safeExt = /^[a-z0-9.]+$/i.test(ext) ? ext : '';
          cb(null, `tsk_${Date.now()}_${Math.random().toString(36).slice(2, 8)}${safeExt}`);
        },
      }),
      limits: { fileSize: 25 * 1024 * 1024 },
    }),
  )
  uploadTaskAttachment(@UploadedFile() file: Express.Multer.File) {
    return this.tasksService.handleAttachmentUpload(file);
  }

  // ─── MY DAILY WORK ──────────────────────────────────────────────────────────

  @Get('daily-work/status')
  @RequirePermissions('TASKS:VIEW')
  @ApiOperation({ summary: 'Get daily work submission status and 5:45-6:00 PM alarm window' })
  getDailyWorkStatus(
    @Req() req: any,
    @Query('tzOffsetMinutes') tzOffsetMinutes?: string,
  ) {
    const parsedOffset =
      tzOffsetMinutes !== undefined ? Number(tzOffsetMinutes) : undefined;
    return this.dailyWorkService.getStatus(req.user, parsedOffset);
  }

  @Get('daily-work/report')
  @RequirePermissions('TASKS:VIEW')
  @ApiOperation({ summary: 'Get daily work report rows with late/missed alerts' })
  getDailyWorkReport(
    @Req() req: any,
    @Query('from') from?: string,
    @Query('to') to?: string,
    @Query('scope') scope?: string,
    @Query('alertOnly') alertOnly?: string,
    @Query('search') search?: string,
    @Query('department') department?: string,
    @Query('status') status?: string,
    @Query('tzOffsetMinutes') tzOffsetMinutes?: string,
  ) {
    const parsedOffset =
      tzOffsetMinutes !== undefined ? Number(tzOffsetMinutes) : undefined;
    return this.dailyWorkService.getReport(
      {
        from,
        to,
        scope,
        alertOnly: alertOnly === 'true',
        search,
        department,
        statusFilter: status,
        tzOffsetMinutes: parsedOffset,
      },
      req.user,
    );
  }

  @Get('daily-work/export')
  @RequirePermissions('TASKS:VIEW')
  @ApiOperation({ summary: 'Export daily work report in formatted Excel (.xls) or CSV format with Sunday holidays' })
  async exportDailyWorkReport(
    @Req() req: any,
    @Res() res: any,
    @Query('from') from?: string,
    @Query('to') to?: string,
    @Query('scope') scope?: string,
    @Query('alertOnly') alertOnly?: string,
    @Query('search') search?: string,
    @Query('department') department?: string,
    @Query('status') status?: string,
    @Query('format') format?: string,
    @Query('tzOffsetMinutes') tzOffsetMinutes?: string,
  ) {
    const parsedOffset =
      tzOffsetMinutes !== undefined ? Number(tzOffsetMinutes) : undefined;
    const filterQuery = {
      from,
      to,
      scope,
      alertOnly: alertOnly === 'true',
      search,
      department,
      statusFilter: status,
      tzOffsetMinutes: parsedOffset,
    };

    const normalizedFormat = String(format || '').trim().toLowerCase();
    if (normalizedFormat === 'xls' || normalizedFormat === 'excel') {
      const { filename, content } = await this.dailyWorkService.buildExcelExport(
        filterQuery,
        req.user,
      );
      res.setHeader('Content-Type', 'application/vnd.ms-excel; charset=utf-8');
      res.setHeader('Content-Disposition', `attachment; filename="${filename}"`);
      return res.send('\uFEFF' + content);
    }

    const { filename, csv } = await this.dailyWorkService.buildCsvExport(
      filterQuery,
      req.user,
    );
    res.setHeader('Content-Type', 'text/csv; charset=utf-8');
    res.setHeader('Content-Disposition', `attachment; filename="${filename}"`);
    return res.send('\uFEFF' + csv);
  }

  @Post('daily-work/upload')
  @RequirePermissions('TASKS:CREATE')
  @ApiOperation({ summary: 'Upload photo or video attachment for daily work update' })
  @UseInterceptors(
    FileInterceptor('file', {
      storage: diskStorage({
        destination: (_req, _file, cb) => {
          if (!fs.existsSync(dailyWorkUploadDir)) {
            fs.mkdirSync(dailyWorkUploadDir, { recursive: true });
          }
          cb(null, dailyWorkUploadDir);
        },
        filename: (_req, file, cb) => {
          const ext = path.extname(file.originalname || '').toLowerCase();
          const safeExt = /^[a-z0-9.]+$/i.test(ext) ? ext : '';
          cb(null, `dw_${Date.now()}_${Math.random().toString(36).slice(2, 8)}${safeExt}`);
        },
      }),
      limits: { fileSize: 50 * 1024 * 1024 },
    }),
  )
  uploadDailyWorkMedia(@UploadedFile() file: Express.Multer.File) {
    return this.dailyWorkService.handleFileUpload(file);
  }

  @Post('daily-work')
  @RequirePermissions('TASKS:CREATE')
  @ApiOperation({ summary: 'Submit or update daily work entry (today or previous day backfill)' })
  submitDailyWork(@Body() dto: any, @Req() req: any) {
    return this.dailyWorkService.submitDailyWork(dto, req.user);
  }

  @Patch('daily-work/:id/review')
  @RequirePermissions('TASKS:VIEW')
  @ApiOperation({ summary: 'Supervisor sign-off (APPROVED / FLAGGED / PENDING_REVIEW) for daily work entry' })
  reviewDailyWork(
    @Param('id') id: string,
    @Body() dto: { status: string; remarks?: string },
    @Req() req: any,
  ) {
    return this.dailyWorkService.reviewDailyWork(id, dto, req.user);
  }

  @Delete('daily-work/:id')
  @RequirePermissions('TASKS:VIEW')
  @ApiOperation({ summary: 'Delete a daily work entry' })
  deleteDailyWork(@Param('id') id: string, @Req() req: any) {
    return this.dailyWorkService.deleteDailyWork(id, req.user);
  }

  @Get(':id')
  @RequirePermissions('TASKS:VIEW')
  @ApiOperation({ summary: 'Get full task details with comments, assignees & activity log' })
  findOne(@Param('id') id: string, @Req() req: any) {
    return this.tasksService.findOne(id, req.user?.staffId, req.user);
  }

  @Post()
  @RequirePermissions('TASKS:CREATE')
  @ApiOperation({ summary: 'Create new task (auto-generates TSK code, records activity)' })
  create(@Body() dto: any, @Req() req: any) {
    return this.tasksService.create(
      dto,
      req.user?.staffId,
      req.user?.id,
      req.user?.email,
      req.user,
    );
  }

  @Put(':id')
  @RequirePermissions('TASKS:EDIT')
  @ApiOperation({ summary: 'Update task details, due date, estimated hours' })
  update(@Param('id') id: string, @Body() dto: any, @Req() req: any) {
    return this.tasksService.update(
      id,
      dto,
      req.user?.staffId,
      req.user?.id,
      req.user?.email,
      req.user,
    );
  }

  @Patch(':id/status')
  @RequirePermissions('TASKS:VIEW')
  @ApiOperation({ summary: 'Transition task status along lifecycle (ACCEPTED, IN_PROGRESS, REVIEW, COMPLETED, RETURNED)' })
  updateStatus(
    @Param('id') id: string,
    @Body('status') status: string,
    @Body('notes') notes: string,
    @Req() req: any,
  ) {
    return this.tasksService.updateStatus(id, status, notes, req.user?.staffId, req.user);
  }

  @Patch(':id/progress')
  @RequirePermissions('TASKS:VIEW')
  @ApiOperation({ summary: 'Update task completion percentage by the assignee' })
  updateProgress(
    @Param('id') id: string,
    @Body('progress') progress: number,
    @Req() req: any,
  ) {
    return this.tasksService.updateProgress(id, progress, req.user?.staffId, req.user);
  }

  @Patch(':id/checklist')
  @RequirePermissions('TASKS:VIEW')
  @ApiOperation({ summary: 'Update task execution checklist items' })
  updateChecklist(
    @Param('id') id: string,
    @Body('checklist') checklist: any[],
    @Req() req: any,
  ) {
    return this.tasksService.updateChecklist(id, checklist, req.user?.staffId, req.user);
  }

  @Post(':id/comments')
  @RequirePermissions('TASKS:VIEW')
  @ApiOperation({ summary: 'Add progress comment or feedback to task' })
  addComment(@Param('id') id: string, @Body('comment') comment: string, @Req() req: any) {
    return this.tasksService.addComment(id, comment, req.user?.staffId, req.user);
  }

  @Post(':id/log-hours')
  @RequirePermissions('TASKS:VIEW')
  @ApiOperation({ summary: 'Log hours worked on task with optional notes' })
  logHours(
    @Param('id') id: string,
    @Body('hours') hours: number,
    @Body('notes') notes: string,
    @Req() req: any,
  ) {
    return this.tasksService.logHours(id, hours, notes, req.user?.staffId, req.user);
  }

  @Delete(':id')
  @ApiOperation({ summary: 'Delete task (Admins or Task Creators/Assigners)' })
  remove(@Param('id') id: string, @Req() req: any) {
    return this.tasksService.remove(id, req.user?.staffId, req.user);
  }
}
