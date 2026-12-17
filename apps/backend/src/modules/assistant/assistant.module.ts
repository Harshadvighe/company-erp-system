import { Module } from '@nestjs/common';
import { TasksModule } from '../tasks/tasks.module';
import { CrmModule } from '../crm/crm.module';
import { AssistantController } from './assistant.controller';
import { AssistantService } from './assistant.service';
import { AssistantActionsService } from './assistant-actions.service';

@Module({
  imports: [TasksModule, CrmModule],
  controllers: [AssistantController],
  providers: [AssistantService, AssistantActionsService],
  exports: [AssistantService],
})
export class AssistantModule {}
