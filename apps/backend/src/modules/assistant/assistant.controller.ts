import { Body, Controller, Get, Post, Query, Req, UseGuards } from '@nestjs/common';
import { ApiOperation, ApiTags } from '@nestjs/swagger';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { AssistantHistoryTurn, AssistantService } from './assistant.service';

@ApiTags('AI Help Assistant')
@UseGuards(JwtAuthGuard)
@Controller('api/v1/assistant')
export class AssistantController {
  constructor(private readonly assistantService: AssistantService) {}

  @Get('context')
  @ApiOperation({
    summary: 'Get module-aware software guide, steps, and starter prompts',
  })
  getContext(
    @Query('route') route?: string,
    @Query('module') moduleHint?: string,
    @Query('language') language?: string,
    @Req() req?: any,
  ) {
    return this.assistantService.getModuleContext(
      route,
      moduleHint,
      language,
      req?.user,
    );
  }

  @Get('live-summary')
  @ApiOperation({
    summary: 'Get role-aware live ERP insights and status chips for the logged-in user',
  })
  getLiveSummary(
    @Query('language') language?: string,
    @Req() req?: any,
  ) {
    return this.assistantService.getLiveSummary(req?.user, language);
  }

  @Post('ask')
  @ApiOperation({
    summary: 'Ask SAARK AI Help Assistant by text or transcribed voice',
  })
  async ask(
    @Body()
    body: {
      question?: string;
      currentRoute?: string;
      moduleContext?: string;
      language?: string;
      history?: AssistantHistoryTurn[];
    },
    @Req() req: any,
  ) {
    return this.assistantService.ask({
      question: body?.question ?? '',
      currentRoute: body?.currentRoute,
      moduleContext: body?.moduleContext,
      language: body?.language,
      history: Array.isArray(body?.history) ? body.history : [],
      user: req.user,
    });
  }
}
