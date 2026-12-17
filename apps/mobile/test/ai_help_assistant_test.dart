import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:saark_erp_mobile/core/assistant/ai_help_dialog.dart';
import 'package:saark_erp_mobile/core/assistant/assistant_provider.dart';
import 'package:saark_erp_mobile/core/theme/app_theme.dart';

class _FakeAssistantRepository extends AssistantRepository {
  _FakeAssistantRepository() : super(Dio());

  final List<String> askedQuestions = [];
  final List<String> requestedLanguages = [];
  final List<List<Map<String, String>>> sentHistories = [];

  static const _salesEn = AssistantModuleOption(
    id: 'SALES',
    name: 'Sales & Marketing / CRM',
    overview: 'Manage leads, quotations, follow-ups, orders, and invoices.',
    howToUse: [
      'Open CRM -> Leads to create a prospect.',
      'Generate GST Quotations from CRM -> Quotations.',
      'Track calls and customer follow-ups.',
    ],
    quickQuestions: [
      'How do I add a new Lead and convert it to a Quotation?',
      'How do I bulk import customers or leads from Excel?',
    ],
  );

  static const _salesMr = AssistantModuleOption(
    id: 'SALES',
    name: 'सेल्स आणि मार्केटिंग / सीआरएम (Sales & CRM)',
    overview: 'लीड्स, कोटेशन, फॉलोअप आणि बिल व्यवस्थापित करा.',
    howToUse: [
      'CRM -> Leads मध्ये नवीन ग्राहक जोडा.',
      'CRM -> Quotations मधून जीएसटी कोटेशन बनवा.',
    ],
    quickQuestions: [
      'नवीन लीड (Lead) कसा जोडायचा आणि कोटेशन कसे बनवायचे?',
    ],
  );

  static const _tasksEn = AssistantModuleOption(
    id: 'TASKS',
    name: 'Task Manager & My Daily Work',
    overview: 'Assign tasks by drag & drop, track blockers, and fill Daily Work.',
    howToUse: [
      'Click + New Task to assign tasks.',
      'Drag a user card onto a task to assign or mark as Blocker.',
    ],
    quickQuestions: [
      'How do I use Drag & Drop to assign a task or add a blocker?',
    ],
  );

  @override
  Future<List<AssistantLiveChip>> fetchLiveSummary({
    String language = 'en',
  }) async {
    return const [
      AssistantLiveChip(
        id: 'tasks',
        label: 'Pending Tasks',
        value: '4',
        prompt: 'Show my pending and overdue tasks',
        route: '/tasks',
        tone: 'red',
      ),
      AssistantLiveChip(
        id: 'daily-work',
        label: 'Daily Work Today',
        value: 'Pending',
        prompt: 'Did I submit my daily work today?',
        route: '/tasks?tab=daily',
        tone: 'orange',
      ),
    ];
  }

  @override
  Future<AssistantContextBundle> fetchContext({
    String? route,
    String? moduleHint,
    String language = 'en',
  }) async {
    requestedLanguages.add(language);
    if (language == 'mr') {
      return const AssistantContextBundle(
        language: 'mr',
        activeModule: _salesMr,
        modules: [_salesMr],
      );
    }
    final active = moduleHint == 'TASKS' ? _tasksEn : _salesEn;
    return AssistantContextBundle(
      language: 'en',
      activeModule: active,
      modules: const [_salesEn, _tasksEn],
    );
  }

  @override
  Future<AssistantAskResponse> ask({
    required String question,
    String? currentRoute,
    String? moduleContext,
    String language = 'en',
    List<Map<String, String>> history = const [],
  }) async {
    askedQuestions.add(question);
    requestedLanguages.add(language);
    sentHistories.add(history);

    if (question.contains('analytics') || question.contains('विश्लेषण')) {
      return const AssistantAskResponse(
        moduleId: 'GENERAL',
        moduleName: 'Live ERP Analytics',
        language: 'en',
        answer: 'Organization Live ERP Analytics ready.',
        spokenSummary: 'Task completion is 75 percent.',
        metrics: [
          AssistantMetricTile(
              label: 'Task Completion', value: '75% (6/8)', tone: 'green'),
          AssistantMetricTile(
              label: 'Active Pipeline', value: 'INR 4,50,000', tone: 'orange'),
        ],
        source: 'live_erp',
      );
    }

    if (question.startsWith('/task')) {
      return const AssistantAskResponse(
        moduleId: 'TASKS',
        moduleName: 'Task Manager & My Daily Work',
        language: 'en',
        answer: 'Created task TSK-2026-099!\nTitle: Check VFD Panel',
        spokenSummary: 'Created task Check VFD Panel.',
        cards: [
          AssistantEntityCard(
            title: 'TSK-2026-099 • Check VFD Panel',
            subtitle: 'Assigned to Rohit',
            badge: 'HIGH',
            tone: 'green',
            route: '/tasks/t-99',
          ),
        ],
        actions: [
          AssistantActionLink(label: 'TSK-2026-099', route: '/tasks/t-99'),
        ],
        source: 'action_executed',
      );
    }

    if (language == 'mr' || question.contains('लीड')) {
      return const AssistantAskResponse(
        moduleId: 'SALES',
        moduleName: 'सेल्स आणि मार्केटिंग / सीआरएम (Sales & CRM)',
        language: 'mr',
        answer:
            'Sales & Marketing मध्ये नवीन लीड जोडण्यासाठी CRM -> Leads उघडून "+ New Lead" वर क्लिक करा.',
        spokenSummary:
            'सेल्स आणि मार्केटिंग मध्ये नवीन लीड जोडण्यासाठी सीआरएम लीड्स उघडा.',
        steps: [
          'CRM -> Leads उघडा.',
        ],
        actions: [
          AssistantActionLink(label: 'CRM लीड्स उघडा', route: '/crm/leads'),
        ],
      );
    }

    return const AssistantAskResponse(
      moduleId: 'SALES',
      moduleName: 'Sales & Marketing / CRM',
      language: 'en',
      answer: 'Open CRM -> Leads to create a prospect.',
      spokenSummary: 'Open CRM Leads to create a prospect.',
      actions: [
        AssistantActionLink(label: 'Open CRM Leads', route: '/crm/leads'),
      ],
    );
  }
}

Widget _wrapApp({
  required ThemeMode themeMode,
  required _FakeAssistantRepository repo,
  required Widget child,
}) {
  return ProviderScope(
    overrides: [
      assistantRepositoryProvider.overrideWithValue(repo),
    ],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'AiHelpAssistantDialog supports Analytics KPIs, /task Action Cards, Speech Rate, Pins, Marathi, and Light/Dark viewports without overflow',
    (tester) async {
      final repo = _FakeAssistantRepository();

      for (final mode in [ThemeMode.dark, ThemeMode.light]) {
        for (final size in [
          const Size(1280, 800),
          const Size(390, 844),
          const Size(360, 780),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            _wrapApp(
              themeMode: mode,
              repo: _FakeAssistantRepository(),
              child: const Center(
                child: AiHelpTriggerButton(
                  currentRoute: '/sales-marketing',
                  moduleHint: 'SALES',
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.byKey(const Key('ai-help-trigger-button')));
          await tester.pumpAndSettle();

          expect(find.byKey(const Key('ai-help-live-chips-bar')), findsOneWidget);
          expect(find.byKey(const Key('ai-help-analytics-btn')), findsOneWidget);
          expect(find.byKey(const Key('ai-help-speech-rate')), findsOneWidget);
          expect(tester.takeException(), isNull);

          await tester.tap(find.byIcon(Icons.close));
          await tester.pumpAndSettle();
        }
      }

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        _wrapApp(
          themeMode: ThemeMode.light,
          repo: repo,
          child: const AiHelpAssistantDialog(
            currentRoute: '/sales-marketing',
            moduleHint: 'SALES',
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1) Analytics KPI tiles
      await tester.tap(find.byKey(const Key('ai-help-analytics-btn')));
      await tester.pumpAndSettle();
      expect(find.text('Task Completion'), findsOneWidget);
      expect(find.text('75% (6/8)'), findsOneWidget);

      // 2) Speech rate cycle (1.0x -> 1.15x) & persisted
      await tester.tap(find.byKey(const Key('ai-help-speech-rate')));
      await tester.pumpAndSettle();
      expect(find.text('1.15x'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getDouble('saark_ai_speech_rate'), 1.15);

      // 3) + Task quick command & ACTION DONE card
      await tester.tap(find.byKey(const Key('ai-cmd-task')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('ai-help-text-input')),
        '/task Check VFD Panel HIGH tomorrow',
      );
      await tester.tap(find.byKey(const Key('ai-help-send-button')));
      await tester.pumpAndSettle();
      expect(find.text('ACTION DONE'), findsOneWidget);
      expect(find.text('TSK-2026-099 • Check VFD Panel'), findsOneWidget);

      // 4) Pin answer & open Saved Guides view
      await tester.tap(find.byIcon(Icons.star_outline_rounded).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ai-help-pinned-toggle')));
      await tester.pumpAndSettle();
      expect(find.textContaining('TSK-2026-099'), findsWidgets);

      // Close Saved Guides view back to chat and verify Marathi + Gents
      await tester.tap(find.byKey(const Key('ai-help-pinned-toggle')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ai-help-lang-mr')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ai-help-voice-male')));
      await tester.pumpAndSettle();
      expect(prefs.getString('saark_ai_language'), 'mr');
      expect(prefs.getString('saark_ai_voice_gender'), 'male');
      expect(tester.takeException(), isNull);
    },
  );
}
