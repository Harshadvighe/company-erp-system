import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:saark_erp_mobile/core/assistant/assistant_provider.dart';
import 'package:saark_erp_mobile/core/theme/app_theme.dart';
import 'package:saark_erp_mobile/core/utils/web_utils.dart' as web_utils;

class AiHelpTriggerButton extends StatelessWidget {
  final String? currentRoute;
  final String? moduleHint;
  final bool compact;
  final bool onOrangeHeader;
  final Color? iconColor;

  const AiHelpTriggerButton({
    super.key,
    this.currentRoute,
    this.moduleHint,
    this.compact = false,
    this.onOrangeHeader = false,
    this.iconColor,
  });

  String _resolveRoute(BuildContext context) {
    if (currentRoute != null && currentRoute!.trim().isNotEmpty) {
      return currentRoute!.trim();
    }
    try {
      return GoRouterState.of(context).matchedLocation;
    } catch (_) {
      return '/dashboard';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);

    if (compact) {
      final fg = onOrangeHeader
          ? Colors.white
          : (iconColor ?? AppTheme.primary);
      return Tooltip(
        message: 'SAARK AI Help (Voice & Text)',
        child: InkWell(
          key: const Key('ai-help-trigger-compact'),
          borderRadius: BorderRadius.circular(8),
          onTap: () => AiHelpAssistantDialog.show(
            context,
            currentRoute: _resolveRoute(context),
            moduleHint: moduleHint,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: onOrangeHeader
                  ? Colors.white.withOpacity(0.16)
                  : AppTheme.primary.withOpacity(isDark ? 0.14 : 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: onOrangeHeader
                    ? Colors.white.withOpacity(0.28)
                    : AppTheme.primary.withOpacity(0.35),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.smart_toy_outlined, size: 16, color: fg),
                const SizedBox(width: 4),
                Text(
                  'AI',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final bgColor = onOrangeHeader
        ? Colors.white.withOpacity(0.16)
        : AppTheme.primary.withOpacity(isDark ? 0.14 : 0.1);
    final borderColor = onOrangeHeader
        ? Colors.white.withOpacity(0.3)
        : AppTheme.primary.withOpacity(0.38);
    final textColor = onOrangeHeader ? Colors.white : AppTheme.primary;

    return Tooltip(
      message: 'Ask SAARK AI Assistant by Voice or Text',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const Key('ai-help-trigger-button'),
          borderRadius: BorderRadius.circular(8),
          onTap: () => AiHelpAssistantDialog.show(
            context,
            currentRoute: _resolveRoute(context),
            moduleHint: moduleHint,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.smart_toy_outlined, size: 15, color: textColor),
                const SizedBox(width: 6),
                Text(
                  'AI Help',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(Icons.mic_none_rounded, size: 14, color: textColor),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AiHelpAssistantDialog extends ConsumerStatefulWidget {
  final String currentRoute;
  final String? moduleHint;

  const AiHelpAssistantDialog({
    super.key,
    required this.currentRoute,
    this.moduleHint,
  });

  static Future<void> show(
    BuildContext context, {
    String? currentRoute,
    String? moduleHint,
  }) {
    String resolved = currentRoute ?? '';
    if (resolved.isEmpty) {
      try {
        resolved = GoRouterState.of(context).matchedLocation;
      } catch (_) {
        resolved = '/dashboard';
      }
    }
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => AiHelpAssistantDialog(
        currentRoute: resolved,
        moduleHint: moduleHint,
      ),
    );
  }

  @override
  ConsumerState<AiHelpAssistantDialog> createState() =>
      _AiHelpAssistantDialogState();
}

class _AiHelpAssistantDialogState
    extends ConsumerState<AiHelpAssistantDialog> {
  final TextEditingController _inputCtrl = TextEditingController();
  final FocusNode _inputFocus = FocusNode();
  final ScrollController _scrollCtrl = ScrollController();
  int _lastMessageCount = 0;
  bool _showPinnedView = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(assistantProvider.notifier).initializeForRoute(
            widget.currentRoute,
            moduleHint: widget.moduleHint,
          );
    });
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _inputFocus.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _prefillCommand(String template) {
    setState(() {
      _showPinnedView = false;
      _inputCtrl.text = template;
      _inputCtrl.selection = TextSelection.collapsed(offset: template.length);
    });
    _inputFocus.requestFocus();
  }

  void _exportTranscript(AssistantNotifier notifier) {
    final transcript = notifier.buildExportTranscript();
    Clipboard.setData(ClipboardData(text: transcript));
    web_utils.openPrintableDocument(
      '<pre style="font-family:monospace;white-space:pre-wrap;padding:24px;">${transcript.replaceAll('<', '&lt;')}</pre>',
      'SAARK_AI_Transcript',
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          content: Text('AI transcript copied & ready to print/save'),
        ),
      );
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _submitText() {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty) return;
    _inputCtrl.clear();
    ref.read(assistantProvider.notifier).askQuestion(text);
  }

  void _navigateToRoute(String route) {
    final router = GoRouter.maybeOf(context);
    Navigator.of(context).pop();
    if (router != null) {
      router.go(route);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(assistantProvider);
    final notifier = ref.read(assistantProvider.notifier);

    if (state.messages.length != _lastMessageCount) {
      _lastMessageCount = state.messages.length;
      _scrollToBottom();
    }

    final mq = MediaQuery.of(context);
    final isMobile = mq.size.width < 600;
    final dialogWidth = isMobile ? mq.size.width * 0.95 : 680.0;
    final dialogHeight = (mq.size.height * (isMobile ? 0.88 : 0.84))
        .clamp(420.0, 700.0);

    final surfaceColor = AppTheme.surface(context);
    final cardColor = AppTheme.card(context);
    final borderColor = AppTheme.border(context);
    final textPrimary = AppTheme.textPrimary(context);
    final textSecondary = AppTheme.textSecondary(context);

    final quickQuestions = state.activeModule?.quickQuestions ?? const [];

    return Dialog(
      backgroundColor: surfaceColor,
      insetPadding: EdgeInsets.symmetric(
        horizontal: isMobile ? 10 : 24,
        vertical: isMobile ? 14 : 24,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: borderColor),
      ),
      child: SizedBox(
        width: dialogWidth,
        height: dialogHeight,
        child: Column(
          children: [
            // Header
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: isMobile ? 12 : 16,
                vertical: 12,
              ),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(14)),
                border: Border(bottom: BorderSide(color: borderColor)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(
                      Icons.smart_toy_outlined,
                      size: 18,
                      color: AppTheme.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'SAARK AI Help Assistant',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                        Text(
                          state.isMarathi
                              ? 'मराठी व इंग्रजी व्हॉइस / टेक्स्ट मदत (Ladies & Gents)'
                              : 'Voice & Text ERP guide • Ladies & Gents Voice',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Tooltip(
                    message: state.isMarathi
                        ? 'जतन केलेली उत्तरे (${state.pinnedGuides.length})'
                        : 'Saved / Pinned Guides (${state.pinnedGuides.length})',
                    child: IconButton(
                      key: const Key('ai-help-pinned-toggle'),
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        setState(() => _showPinnedView = !_showPinnedView);
                      },
                      icon: Icon(
                        _showPinnedView
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        size: 19,
                        color: (_showPinnedView || state.pinnedGuides.isNotEmpty)
                            ? AppTheme.primary
                            : textSecondary,
                      ),
                    ),
                  ),
                  Tooltip(
                    message: state.isMarathi
                        ? 'संवाद एक्सपोर्ट / प्रिंट करा'
                        : 'Export / Print Transcript',
                    child: IconButton(
                      key: const Key('ai-help-export-button'),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _exportTranscript(notifier),
                      icon: Icon(
                        Icons.download_outlined,
                        size: 18,
                        color: textSecondary,
                      ),
                    ),
                  ),
                  Tooltip(
                    message: state.voiceReplyEnabled
                        ? 'Auto voice reply ON (click to mute)'
                        : 'Auto voice reply OFF (click to enable)',
                    child: IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: notifier.toggleVoiceReply,
                      icon: Icon(
                        state.voiceReplyEnabled
                            ? Icons.volume_up_rounded
                            : Icons.volume_off_rounded,
                        size: 18,
                        color: state.voiceReplyEnabled
                            ? AppTheme.primary
                            : textSecondary,
                      ),
                    ),
                  ),
                  Tooltip(
                    message: 'New Chat',
                    child: IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: notifier.clearConversation,
                      icon: Icon(
                        Icons.refresh_rounded,
                        size: 18,
                        color: textSecondary,
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      notifier.stopVoiceInput();
                      notifier.stopSpeech();
                      Navigator.of(context).pop();
                    },
                    icon: Icon(Icons.close, size: 19, color: textSecondary),
                  ),
                ],
              ),
            ),

            // Module, Language & Voice Persona Bar
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(
                horizontal: isMobile ? 12 : 16,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: surfaceColor,
                border: Border(bottom: BorderSide(color: borderColor)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.layers_outlined,
                          size: 15, color: textSecondary),
                      const SizedBox(width: 6),
                      Text(
                        state.isMarathi ? 'मॉड्यूल:' : 'Module:',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: textSecondary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Container(
                          height: 34,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: borderColor),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              isExpanded: true,
                              value: state.modules.any(
                                      (m) => m.id == state.selectedModuleId)
                                  ? state.selectedModuleId
                                  : null,
                              hint: Text(
                                state.activeModule?.name ??
                                    (state.isMarathi
                                        ? 'मॉड्यूल लोड होत आहे...'
                                        : 'Loading module...'),
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 12, color: textPrimary),
                              ),
                              dropdownColor: cardColor,
                              style:
                                  TextStyle(fontSize: 12, color: textPrimary),
                              items: state.modules
                                  .map(
                                    (m) => DropdownMenuItem<String>(
                                      value: m.id,
                                      child: Text(
                                        m.name,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: textPrimary,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) notifier.selectModule(val);
                              },
                            ),
                          ),
                        ),
                      ),
                      if (state.isContextLoading) ...[
                        const SizedBox(width: 8),
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppTheme.primary,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _OptionSwitchGroup(
                        cardColor: cardColor,
                        borderColor: borderColor,
                        textPrimary: textPrimary,
                        textSecondary: textSecondary,
                        options: [
                          _SwitchOption(
                            itemKey: const Key('ai-help-lang-en'),
                            label: 'English',
                            icon: Icons.translate_rounded,
                            selected: !state.isMarathi,
                            onTap: () => notifier.setLanguage('en'),
                          ),
                          _SwitchOption(
                            itemKey: const Key('ai-help-lang-mr'),
                            label: 'मराठी',
                            icon: Icons.record_voice_over_outlined,
                            selected: state.isMarathi,
                            onTap: () => notifier.setLanguage('mr'),
                          ),
                        ],
                      ),
                      _OptionSwitchGroup(
                        cardColor: cardColor,
                        borderColor: borderColor,
                        textPrimary: textPrimary,
                        textSecondary: textSecondary,
                        options: [
                          _SwitchOption(
                            itemKey: const Key('ai-help-voice-female'),
                            label: state.isMarathi ? 'महिला' : 'Ladies',
                            icon: Icons.woman_rounded,
                            selected: state.voiceGender == 'female',
                            onTap: () => notifier.setVoiceGender('female'),
                          ),
                          _SwitchOption(
                            itemKey: const Key('ai-help-voice-male'),
                            label: state.isMarathi ? 'पुरुष' : 'Gents',
                            icon: Icons.man_rounded,
                            selected: state.voiceGender == 'male',
                            onTap: () => notifier.setVoiceGender('male'),
                          ),
                        ],
                      ),
                      Tooltip(
                        message: state.isMarathi
                            ? 'आवाजाचा वेग (${state.speechRateLabel})'
                            : 'Voice Speed (${state.speechRateLabel})',
                        child: InkWell(
                          key: const Key('ai-help-speech-rate'),
                          borderRadius: BorderRadius.circular(8),
                          onTap: notifier.cycleSpeechRate,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: cardColor,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: borderColor),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.speed_rounded,
                                  size: 13.5,
                                  color: AppTheme.primary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  state.speechRateLabel,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Tooltip(
                        message: state.voiceProfileLabel,
                        child: InkWell(
                          key: const Key('ai-help-voice-sample'),
                          borderRadius: BorderRadius.circular(8),
                          onTap: state.isSpeaking
                              ? notifier.stopSpeech
                              : notifier.playVoiceSample,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: cardColor,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: borderColor),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  state.isSpeaking
                                      ? Icons.stop_rounded
                                      : Icons.campaign_outlined,
                                  size: 14,
                                  color: AppTheme.primary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  state.isSpeaking
                                      ? (state.isMarathi ? 'थांबवा' : 'Stop')
                                      : (state.isMarathi
                                          ? 'आवाज तपासा'
                                          : 'Test Voice'),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      InkWell(
                        key: const Key('ai-help-live-briefing'),
                        borderRadius: BorderRadius.circular(8),
                        onTap: state.isSending
                            ? null
                            : notifier.requestLiveBriefing,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: AppTheme.primary.withValues(alpha: 0.38),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.insights_rounded,
                                size: 14,
                                color: AppTheme.primary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                state.isMarathi
                                    ? 'आजचा सारांश'
                                    : 'My Briefing',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      InkWell(
                        key: const Key('ai-help-analytics-btn'),
                        borderRadius: BorderRadius.circular(8),
                        onTap: state.isSending
                            ? null
                            : notifier.requestAnalytics,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: borderColor),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.bar_chart_rounded,
                                size: 14,
                                color: AppTheme.info,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                state.isMarathi ? 'विश्लेषण' : 'Analytics',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      _CommandTemplateChip(
                        itemKey: const Key('ai-cmd-search'),
                        icon: Icons.search_rounded,
                        label: state.isMarathi ? 'शोध' : 'Search ERP',
                        cardColor: cardColor,
                        borderColor: borderColor,
                        textColor: textPrimary,
                        onTap: () => _prefillCommand('/search '),
                      ),
                      _CommandTemplateChip(
                        itemKey: const Key('ai-cmd-task'),
                        icon: Icons.add_task_rounded,
                        label: state.isMarathi ? '+ टास्क' : '+ Task',
                        cardColor: cardColor,
                        borderColor: borderColor,
                        textColor: textPrimary,
                        onTap: () => _prefillCommand('/task '),
                      ),
                      _CommandTemplateChip(
                        itemKey: const Key('ai-cmd-daily'),
                        icon: Icons.fact_check_outlined,
                        label: state.isMarathi ? '+ दैनिक काम' : '+ Daily Work',
                        cardColor: cardColor,
                        borderColor: borderColor,
                        textColor: textPrimary,
                        onTap: () => _prefillCommand(
                          state.isMarathi
                              ? '/daily आज:  | उद्या: '
                              : '/daily today:  | next: ',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Live ERP Insights bar
            if (state.liveChips.isNotEmpty)
              Container(
                key: const Key('ai-help-live-chips-bar'),
                width: double.infinity,
                padding: EdgeInsets.symmetric(
                  horizontal: isMobile ? 12 : 16,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: cardColor.withValues(alpha: 0.55),
                  border: Border(bottom: BorderSide(color: borderColor)),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: state.liveChips.map((chip) {
                      final chipColor = switch (chip.tone) {
                        'red' => AppTheme.error,
                        'green' => AppTheme.success,
                        'orange' => AppTheme.primary,
                        _ => AppTheme.info,
                      };
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: InkWell(
                          key: Key('ai-live-chip-${chip.id}'),
                          borderRadius: BorderRadius.circular(8),
                          onTap: state.isSending
                              ? null
                              : () => notifier.askQuestion(chip.prompt),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: chipColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: chipColor.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${chip.label}: ',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: textPrimary,
                                  ),
                                ),
                                Text(
                                  chip.value,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: chipColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),

            // Conversation OR Pinned Guides list
            Expanded(
              child: _showPinnedView
                  ? _PinnedGuidesView(
                      pinned: state.pinnedGuides,
                      isMarathi: state.isMarathi,
                      cardColor: cardColor,
                      borderColor: borderColor,
                      textPrimary: textPrimary,
                      textSecondary: textSecondary,
                      onSpeak: (text, lang) => notifier.speakMessage(
                        text,
                        localeOverride: lang == 'mr' ? 'mr-IN' : 'en-IN',
                      ),
                      onRemove: (item) => notifier.togglePinMessage(
                        AssistantMessage(
                          id: 'pin-rm',
                          isUser: false,
                          text: item.text,
                          language: item.language,
                          timestamp: DateTime.now(),
                        ),
                      ),
                      onCloseView: () =>
                          setState(() => _showPinnedView = false),
                    )
                  : ListView.builder(
                      controller: _scrollCtrl,
                      padding: EdgeInsets.all(isMobile ? 12 : 16),
                      itemCount:
                          state.messages.length + (state.isSending ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index >= state.messages.length) {
                          return _TypingBubble(
                              cardColor: cardColor, borderColor: borderColor);
                        }
                        final msg = state.messages[index];
                        return _MessageBubble(
                          message: msg,
                          isSpeaking: state.isSpeaking,
                          isPinned: notifier.isPinned(msg),
                          onTogglePin: () => notifier.togglePinMessage(msg),
                          onSpeak: () {
                            final text = msg.spokenSummary ?? msg.text;
                            notifier.speakMessage(
                              text,
                              localeOverride:
                                  msg.language == 'mr' ? 'mr-IN' : 'en-IN',
                            );
                          },
                          onStopSpeech: notifier.stopSpeech,
                          onOpenRoute: _navigateToRoute,
                          onFollowUpTap: (q) => notifier.askQuestion(q),
                        );
                      },
                    ),
            ),

            // Quick starter questions bar
            if (quickQuestions.isNotEmpty)
              Container(
                width: double.infinity,
                padding: EdgeInsets.fromLTRB(
                  isMobile ? 10 : 14,
                  6,
                  isMobile ? 10 : 14,
                  6,
                ),
                decoration: BoxDecoration(
                  color: cardColor.withOpacity(0.6),
                  border: Border(top: BorderSide(color: borderColor)),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: quickQuestions
                        .map(
                          (q) => Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ActionChip(
                              backgroundColor: surfaceColor,
                              side: BorderSide(color: borderColor),
                              labelStyle: TextStyle(
                                fontSize: 11,
                                color: textPrimary,
                                fontWeight: FontWeight.w500,
                              ),
                              avatar: const Icon(
                                Icons.auto_awesome,
                                size: 13,
                                color: AppTheme.primary,
                              ),
                              label: Text(q),
                              onPressed: state.isSending
                                  ? null
                                  : () => notifier.askQuestion(q),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ),

            // Voice active / error banner
            if (state.isListening || state.voiceError != null)
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                color: state.isListening
                    ? AppTheme.primary.withOpacity(0.14)
                    : AppTheme.error.withOpacity(0.12),
                child: Row(
                  children: [
                    Icon(
                      state.isListening ? Icons.mic : Icons.info_outline,
                      size: 16,
                      color: state.isListening
                          ? AppTheme.primary
                          : AppTheme.error,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        state.isListening
                            ? (state.liveTranscript.isEmpty
                                ? 'Listening... Speak your ERP question clearly'
                                : 'Heard: "${state.liveTranscript}"')
                            : (state.voiceError ?? ''),
                        style: TextStyle(
                          fontSize: 12,
                          color: textPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    if (state.isListening) ...[
                      if (state.liveTranscript.trim().isNotEmpty)
                        TextButton(
                          onPressed: () {
                            final txt = state.liveTranscript.trim();
                            notifier.stopVoiceInputKeepDraft();
                            _prefillCommand(txt);
                          },
                          child: Text(
                            state.isMarathi ? 'सुधारा' : 'Edit',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: textSecondary,
                            ),
                          ),
                        ),
                      TextButton(
                        onPressed: notifier.stopVoiceInput,
                        child: Text(
                          state.isMarathi ? 'पाठवा' : 'Send Voice',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

            // Composer bar (Mic + Text + Send)
            Container(
              padding: EdgeInsets.fromLTRB(
                isMobile ? 10 : 14,
                10,
                isMobile ? 10 : 14,
                10,
              ),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius:
                    const BorderRadius.vertical(bottom: Radius.circular(14)),
                border: Border(top: BorderSide(color: borderColor)),
              ),
              child: Row(
                children: [
                  Tooltip(
                    message: state.isListening
                        ? 'Stop & Send Voice'
                        : 'Ask by Voice (Microphone)',
                    child: InkWell(
                      key: const Key('ai-help-voice-button'),
                      borderRadius: BorderRadius.circular(10),
                      onTap: notifier.startVoiceInput,
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: state.isListening
                              ? AppTheme.error
                              : AppTheme.primary.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: state.isListening
                                ? AppTheme.error
                                : AppTheme.primary.withOpacity(0.4),
                          ),
                        ),
                        child: Icon(
                          state.isListening
                              ? Icons.stop_rounded
                              : Icons.mic_rounded,
                          size: 20,
                          color: state.isListening
                              ? Colors.white
                              : AppTheme.primary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      key: const Key('ai-help-text-input'),
                      controller: _inputCtrl,
                      focusNode: _inputFocus,
                      textInputAction: TextInputAction.send,
                      style: TextStyle(fontSize: 13, color: textPrimary),
                      onSubmitted: (_) => _submitText(),
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        filled: true,
                        fillColor: AppTheme.inputFill(context),
                        hintText: state.isMarathi
                            ? 'मराठी किंवा इंग्रजीत विचारा (उदा. लीड व कोटेशन कसे बनवायचे)...'
                            : 'Ask how to create leads, quotations, tasks, daily work...',
                        hintStyle: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted(context),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: borderColor),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: borderColor),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(
                            color: AppTheme.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 40,
                    child: ElevatedButton(
                      key: const Key('ai-help-send-button'),
                      onPressed: state.isSending ? null : _submitText,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Icon(Icons.send_rounded, size: 18),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  final Color cardColor;
  final Color borderColor;

  const _TypingBubble({
    required this.cardColor,
    required this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppTheme.primary,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'Checking SAARK ERP guide...',
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.textSecondary(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final AssistantMessage message;
  final bool isSpeaking;
  final bool isPinned;
  final VoidCallback onTogglePin;
  final VoidCallback onSpeak;
  final VoidCallback onStopSpeech;
  final ValueChanged<String> onOpenRoute;
  final ValueChanged<String> onFollowUpTap;

  const _MessageBubble({
    required this.message,
    required this.isSpeaking,
    required this.isPinned,
    required this.onTogglePin,
    required this.onSpeak,
    required this.onStopSpeech,
    required this.onOpenRoute,
    required this.onFollowUpTap,
  });

  Color _toneColor(String tone) {
    return switch (tone) {
      'red' => AppTheme.error,
      'green' => AppTheme.success,
      'orange' => AppTheme.primary,
      _ => AppTheme.info,
    };
  }

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;
    final cardColor = AppTheme.card(context);
    final borderColor = AppTheme.border(context);
    final textPrimary = AppTheme.textPrimary(context);
    final textSecondary = AppTheme.textSecondary(context);

    if (isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 480),
          margin: const EdgeInsets.only(bottom: 10, left: 36),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
          decoration: BoxDecoration(
            color: AppTheme.primary.withOpacity(0.15),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.primary.withOpacity(0.4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (message.viaVoice)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.mic,
                        size: 11,
                        color: AppTheme.primary,
                      ),
                      const SizedBox(width: 3),
                      const Text(
                        'Voice Question',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              Text(
                message.text,
                style: TextStyle(
                  fontSize: 13,
                  color: textPrimary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 560),
        margin: const EdgeInsets.only(bottom: 12, right: 20),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (message.moduleName != null)
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.info.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        message.moduleName!,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.info,
                        ),
                      ),
                    ),
                  ),
                if (message.source == 'live_erp' ||
                    message.source == 'llm' ||
                    message.source == 'action_executed') ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: (message.source == 'action_executed'
                              ? AppTheme.primary
                              : AppTheme.success)
                          .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      message.source == 'action_executed'
                          ? (message.language == 'mr'
                              ? 'कृती पूर्ण'
                              : 'ACTION DONE')
                          : message.source == 'live_erp'
                              ? (message.language == 'mr'
                                  ? 'थेट ERP'
                                  : 'LIVE ERP')
                              : 'AI',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: message.source == 'action_executed'
                            ? AppTheme.primary
                            : AppTheme.success,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                Tooltip(
                  message: message.language == 'mr'
                      ? (isPinned ? 'पिन काढा' : 'जतन करा (Pin)')
                      : (isPinned ? 'Unpin Guide' : 'Pin / Save Guide'),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: onTogglePin,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 3,
                      ),
                      child: Icon(
                        isPinned
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        size: 15,
                        color: isPinned ? AppTheme.primary : textSecondary,
                      ),
                    ),
                  ),
                ),
                Tooltip(
                  message: message.language == 'mr' ? 'कॉपी करा' : 'Copy answer',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: message.text));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          duration: const Duration(seconds: 2),
                          content: Text(
                            message.language == 'mr'
                                ? 'माहिती कॉपी केली आहे'
                                : 'Copied to clipboard',
                          ),
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 3,
                      ),
                      child: Icon(
                        Icons.copy_rounded,
                        size: 13.5,
                        color: textSecondary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: isSpeaking ? onStopSpeech : onSpeak,
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isSpeaking
                              ? Icons.stop_circle_outlined
                              : Icons.volume_up_outlined,
                          size: 14,
                          color: isSpeaking
                              ? AppTheme.primary
                              : textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isSpeaking
                              ? (message.language == 'mr' ? 'थांबवा' : 'Stop Voice')
                              : (message.language == 'mr' ? 'ऐका' : 'Listen'),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: isSpeaking
                                ? AppTheme.primary
                                : textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SelectableText(
              message.text,
              style: TextStyle(
                fontSize: 13,
                height: 1.45,
                color: textPrimary,
              ),
            ),
            if (message.metrics.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: message.metrics.map((m) {
                  final c = _toneColor(m.tone);
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: c.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: c.withValues(alpha: 0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          m.label,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: textSecondary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          m.value,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: c,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
            if (message.cards.isNotEmpty) ...[
              const SizedBox(height: 10),
              ...message.cards.map((card) {
                final c = _toneColor(card.tone);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: card.route != null
                        ? () => onOpenRoute(card.route!)
                        : null,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.surface(context),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 4,
                            height: 26,
                            decoration: BoxDecoration(
                              color: c,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  card.title,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: textPrimary,
                                  ),
                                ),
                                if (card.subtitle != null &&
                                    card.subtitle!.isNotEmpty)
                                  Text(
                                    card.subtitle!,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: textSecondary,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (card.badge != null) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: c.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                card.badge!,
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: c,
                                ),
                              ),
                            ),
                          ],
                          if (card.route != null) ...[
                            const SizedBox(width: 4),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: textSecondary,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
            if (message.steps.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                message.language == 'mr'
                    ? 'सोपी कार्यपद्धती (Steps):'
                    : 'Quick Workflow Steps:',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              ...message.steps.asMap().entries.map(
                    (entry) => Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${entry.key + 1}. ',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.primary,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              entry.value,
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.35,
                                color: textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
            if (message.actions.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: message.actions
                    .map(
                      (a) => OutlinedButton.icon(
                        onPressed: () => onOpenRoute(a.route),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.primary,
                          side: BorderSide(
                            color: AppTheme.primary.withOpacity(0.45),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(Icons.open_in_new_rounded, size: 13),
                        label: Text(
                          a.label,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
            if (message.followUpQuestions.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: message.followUpQuestions
                    .take(2)
                    .map(
                      (q) => InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: () => onFollowUpTap(q),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.surface(context),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: borderColor),
                          ),
                          child: Text(
                            q,
                            style: TextStyle(
                              fontSize: 11,
                              color: textSecondary,
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SwitchOption {
  final Key itemKey;
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _SwitchOption({
    required this.itemKey,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });
}

class _OptionSwitchGroup extends StatelessWidget {
  final Color cardColor;
  final Color borderColor;
  final Color textPrimary;
  final Color textSecondary;
  final List<_SwitchOption> options;

  const _OptionSwitchGroup({
    required this.cardColor,
    required this.borderColor,
    required this.textPrimary,
    required this.textSecondary,
    required this.options,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor),
      ),
      child: Wrap(
        spacing: 2,
        runSpacing: 2,
        children: options.map((opt) {
          return InkWell(
            key: opt.itemKey,
            borderRadius: BorderRadius.circular(6),
            onTap: opt.onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
              decoration: BoxDecoration(
                color: opt.selected
                    ? AppTheme.primary.withValues(alpha: 0.16)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                border: opt.selected
                    ? Border.all(color: AppTheme.primary.withValues(alpha: 0.5))
                    : null,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    opt.icon,
                    size: 13,
                    color: opt.selected ? AppTheme.primary : textSecondary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    opt.label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight:
                          opt.selected ? FontWeight.w700 : FontWeight.w500,
                      color: opt.selected ? AppTheme.primary : textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _CommandTemplateChip extends StatelessWidget {
  final Key itemKey;
  final IconData icon;
  final String label;
  final Color cardColor;
  final Color borderColor;
  final Color textColor;
  final VoidCallback onTap;

  const _CommandTemplateChip({
    required this.itemKey,
    required this.icon,
    required this.label,
    required this.cardColor,
    required this.borderColor,
    required this.textColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: itemKey,
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13.5, color: AppTheme.primary),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PinnedGuidesView extends StatelessWidget {
  final List<AssistantPinnedItem> pinned;
  final bool isMarathi;
  final Color cardColor;
  final Color borderColor;
  final Color textPrimary;
  final Color textSecondary;
  final void Function(String text, String lang) onSpeak;
  final ValueChanged<AssistantPinnedItem> onRemove;
  final VoidCallback onCloseView;

  const _PinnedGuidesView({
    required this.pinned,
    required this.isMarathi,
    required this.cardColor,
    required this.borderColor,
    required this.textPrimary,
    required this.textSecondary,
    required this.onSpeak,
    required this.onRemove,
    required this.onCloseView,
  });

  @override
  Widget build(BuildContext context) {
    if (pinned.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.star_outline_rounded, size: 36, color: textSecondary),
              const SizedBox(height: 10),
              Text(
                isMarathi
                    ? 'अद्याप कोणतेही उत्तर पिन केलेले नाही. उपयुक्त मार्गदर्शक सेव्ह करण्यासाठी ★ आयकॉनवर क्लिक करा.'
                    : 'No saved guides yet. Tap the star icon on any AI answer to pin it here for quick reference.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: textSecondary),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: onCloseView,
                child: Text(isMarathi ? 'चॅटवर परत जा' : 'Back to Chat'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: pinned.length,
      itemBuilder: (context, index) {
        final item = pinned[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.star_rounded,
                    size: 14,
                    color: AppTheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      item.title,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => onSpeak(item.text, item.language),
                    icon: Icon(
                      Icons.volume_up_outlined,
                      size: 16,
                      color: textSecondary,
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => onRemove(item),
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 16,
                      color: AppTheme.error,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SelectableText(
                item.text,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: textPrimary,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
