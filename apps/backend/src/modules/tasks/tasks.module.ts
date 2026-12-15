import { Module } from '@nestjs/common';
import { TasksController, DailyWorkMediaController, TaskAttachmentsController } from './tasks.controller';
import { TasksService } from './tasks.service';
import { DailyWorkService } from './daily-work.service';
import { PrismaService } from '../../core/database/prisma.service';
import { SequenceService } from '../../core/database/sequence.service';
import { AuditService } from '../../core/audit/audit.service';
import { NotificationService } from '../../core/notifications/notification.service';

@Module({
  controllers: [DailyWorkMediaController, TaskAttachmentsController, TasksController],
  providers: [TasksService, DailyWorkService, PrismaService, AuditService, NotificationService, SequenceService],
  exports: [TasksService, DailyWorkService],
})
export class TasksModule {}
