import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:saark_erp_mobile/core/network/dio_client.dart';
import 'package:saark_erp_mobile/core/utils/web_utils.dart' as web_utils;

class AssistantActionLink {
  final String label;
  final String route;

  const AssistantActionLink({
    required this.label,
    required this.route,
  });

  factory AssistantActionLink.fromJson(Map<String, dynamic> json) {
    return AssistantActionLink(
      label: (json['label'] ?? 'Open Module').toString(),
      route: (json['route'] ?? '/dashboard').toString(),
    );
  }
}

class AssistantLiveChip {
  final String id;
  final String label;
  final String value;
  final String prompt;
  final String route;
  final String tone;

  const AssistantLiveChip({
    required this.id,
    required this.label,
    required this.value,
    required this.prompt,
    required this.route,
    this.tone = 'blue',
  });

  factory AssistantLiveChip.fromJson(Map<String, dynamic> json) {
    return AssistantLiveChip(
      id: (json['id'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
      value: (json['value'] ?? '0').toString(),
      prompt: (json['prompt'] ?? '').toString(),
      route: (json['route'] ?? '/dashboard').toString(),
      tone: (json['tone'] ?? 'blue').toString(),
    );
  }
}

class AssistantModuleOption {
  final String id;
  final String name;
  final String overview;
  final List<String> howToUse;
  final List<String> quickQuestions;

  const AssistantModuleOption({
    required this.id,
    required this.name,
    this.overview = '',
    this.howToUse = const [],
    this.quickQuestions = const [],
  });

  factory AssistantModuleOption.fromJson(Map<String, dynamic> json) {
    return AssistantModuleOption(
      id: (json['id'] ?? 'GENERAL').toString(),
      name: (json['name'] ?? 'SAARK ERP').toString(),
      overview: (json['overview'] ?? '').toString(),
      howToUse: ((json['howToUse'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      quickQuestions: ((json['quickQuestions'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class AssistantEntityCard {
  final String title;
  final String? subtitle;
  final String? badge;
  final String tone;
  final String? route;

  const AssistantEntityCard({
    required this.title,
    this.subtitle,
    this.badge,
    this.tone = 'blue',
    this.route,
  });

  factory AssistantEntityCard.fromJson(Map<String, dynamic> json) {
    return AssistantEntityCard(
      title: (json['title'] ?? '').toString(),
      subtitle: json['subtitle']?.toString(),
      badge: json['badge']?.toString(),
      tone: (json['tone'] ?? 'blue').toString(),
      route: json['route']?.toString(),
    );
  }
}

class AssistantMetricTile {
  final String label;
  final String value;
  final String tone;

  const AssistantMetricTile({
    required this.label,
    required this.value,
    this.tone = 'blue',
  });

  factory AssistantMetricTile.fromJson(Map<String, dynamic> json) {
    return AssistantMetricTile(
      label: (json['label'] ?? '').toString(),
      value: (json['value'] ?? '0').toString(),
      tone: (json['tone'] ?? 'blue').toString(),
    );
  }
}

class AssistantPinnedItem {
  final String title;
  final String text;
  final String language;

  const AssistantPinnedItem({
    required this.title,
    required this.text,
    this.language = 'en',
  });

  Map<String, dynamic> toJson() => {
        'title': title,
        'text': text,
        'language': language,
      };

  factory AssistantPinnedItem.fromJson(Map<String, dynamic> json) {
    return AssistantPinnedItem(
      title: (json['title'] ?? 'Saved Note').toString(),
      text: (json['text'] ?? '').toString(),
      language: (json['language'] ?? 'en').toString(),
    );
  }
}

class AssistantMessage {
  final String id;
  final bool isUser;
  final bool viaVoice;
  final String text;
  final String? spokenSummary;
  final String? moduleId;
  final String? moduleName;
  final String language;
  final List<String> steps;
  final List<AssistantActionLink> actions;
  final List<AssistantEntityCard> cards;
  final List<AssistantMetricTile> metrics;
  final List<String> followUpQuestions;
  final String? source;
  final DateTime timestamp;

  const AssistantMessage({
    required this.id,
    required this.isUser,
    this.viaVoice = false,
    required this.text,
    this.spokenSummary,
    this.moduleId,
    this.moduleName,
    this.language = 'en',
    this.steps = const [],
    this.actions = const [],
    this.cards = const [],
    this.metrics = const [],
    this.followUpQuestions = const [],
    this.source,
    required this.timestamp,
  });
}

class AssistantContextBundle {
  final String language;
  final AssistantModuleOption activeModule;
  final List<AssistantModuleOption> modules;

  const AssistantContextBundle({
    this.language = 'en',
    required this.activeModule,
    required this.modules,
  });
}

class AssistantAskResponse {
  final String moduleId;
  final String moduleName;
  final String language;
  final String answer;
  final String spokenSummary;
  final List<String> steps;
  final List<AssistantActionLink> actions;
  final List<AssistantEntityCard> cards;
  final List<AssistantMetricTile> metrics;
  final List<String> followUpQuestions;
  final String source;

  const AssistantAskResponse({
    required this.moduleId,
    required this.moduleName,
    this.language = 'en',
    required this.answer,
    required this.spokenSummary,
    this.steps = const [],
    this.actions = const [],
    this.cards = const [],
    this.metrics = const [],
    this.followUpQuestions = const [],
    this.source = 'knowledge_engine',
  });

  factory AssistantAskResponse.fromJson(Map<String, dynamic> json) {
    return AssistantAskResponse(
      moduleId: (json['moduleId'] ?? 'GENERAL').toString(),
      moduleName: (json['moduleName'] ?? 'SAARK ERP').toString(),
      language: (json['language'] ?? 'en').toString(),
      answer: (json['answer'] ?? '').toString(),
      spokenSummary: (json['spokenSummary'] ?? json['answer'] ?? '').toString(),
      steps: ((json['steps'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      actions: ((json['actions'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => AssistantActionLink.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      cards: ((json['cards'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => AssistantEntityCard.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      metrics: ((json['metrics'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => AssistantMetricTile.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      followUpQuestions: ((json['followUpQuestions'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      source: (json['source'] ?? 'knowledge_engine').toString(),
    );
  }
}

class AssistantRepository {
  final Dio _dio;

  AssistantRepository(this._dio);

  Map<String, dynamic> _unwrap(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      if (raw['data'] is Map) {
        return Map<String, dynamic>.from(raw['data'] as Map);
      }
      return raw;
    }
    return const {};
  }

  Future<AssistantContextBundle> fetchContext({
    String? route,
    String? moduleHint,
    String language = 'en',
  }) async {
    final res = await _dio.get(
      '/assistant/context',
      queryParameters: {
        if (route != null && route.isNotEmpty) 'route': route,
        if (moduleHint != null && moduleHint.isNotEmpty) 'module': moduleHint,
        'language': language,
      },
    );
    final payload = _unwrap(res.data);
    final activeJson = payload['activeModule'] is Map
        ? Map<String, dynamic>.from(payload['activeModule'] as Map)
        : <String, dynamic>{};
    final modulesList = ((payload['modules'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => AssistantModuleOption.fromJson(Map<String, dynamic>.from(e)))
        .toList();

    return AssistantContextBundle(
      language: (payload['language'] ?? language).toString(),
      activeModule: AssistantModuleOption.fromJson(activeJson),
      modules: modulesList,
    );
  }

  Future<List<AssistantLiveChip>> fetchLiveSummary({
    String language = 'en',
  }) async {
    final res = await _dio.get(
      '/assistant/live-summary',
      queryParameters: {'language': language},
    );
    final payload = _unwrap(res.data);
    return ((payload['chips'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => AssistantLiveChip.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<AssistantAskResponse> ask({
    required String question,
    String? currentRoute,
    String? moduleContext,
    String language = 'en',
    List<Map<String, String>> history = const [],
  }) async {
    final res = await _dio.post(
      '/assistant/ask',
      data: {
        'question': question,
        if (currentRoute != null && currentRoute.isNotEmpty)
          'currentRoute': currentRoute,
        if (moduleContext != null && moduleContext.isNotEmpty)
          'moduleContext': moduleContext,
        'language': language,
        if (history.isNotEmpty) 'history': history,
      },
    );
    return AssistantAskResponse.fromJson(_unwrap(res.data));
  }
}

final assistantRepositoryProvider = Provider<AssistantRepository>((ref) {
  return AssistantRepository(ref.watch(dioProvider));
});

class AssistantState {
  final bool isContextLoading;
  final bool isSending;
  final bool isListening;
  final bool isSpeaking;
  final bool voiceReplyEnabled;
  final String language; // 'en' | 'mr'
  final String voiceGender; // 'female' | 'male'
  final String currentRoute;
  final String selectedModuleId;
  final AssistantModuleOption? activeModule;
  final List<AssistantModuleOption> modules;
  final List<AssistantLiveChip> liveChips;
  final List<AssistantMessage> messages;
  final List<AssistantPinnedItem> pinnedGuides;
  final double speechRate;
  final String liveTranscript;
  final String? voiceError;

  const AssistantState({
    this.isContextLoading = false,
    this.isSending = false,
    this.isListening = false,
    this.isSpeaking = false,
    this.voiceReplyEnabled = true,
    this.language = 'en',
    this.voiceGender = 'female',
    this.speechRate = 1.0,
    this.currentRoute = '/dashboard',
    this.selectedModuleId = 'GENERAL',
    this.activeModule,
    this.modules = const [],
    this.liveChips = const [],
    this.messages = const [],
    this.pinnedGuides = const [],
    this.liveTranscript = '',
    this.voiceError,
  });

  bool get isMarathi => language == 'mr';
  String get speechLocale => isMarathi ? 'mr-IN' : 'en-IN';
  String get speechRateLabel =>
      speechRate < 0.95 ? '0.85x' : (speechRate > 1.05 ? '1.15x' : '1.0x');
  String get voiceProfileLabel => web_utils.describeAssistantVoice(
        locale: speechLocale,
        voiceGender: voiceGender,
      );
  bool get voiceInputSupported => web_utils.isVoiceInputSupported();
  bool get voiceOutputSupported => web_utils.isVoiceOutputSupported();

  AssistantState copyWith({
    bool? isContextLoading,
    bool? isSending,
    bool? isListening,
    bool? isSpeaking,
    bool? voiceReplyEnabled,
    String? language,
    String? voiceGender,
    double? speechRate,
    String? currentRoute,
    String? selectedModuleId,
    AssistantModuleOption? activeModule,
    List<AssistantModuleOption>? modules,
    List<AssistantLiveChip>? liveChips,
    List<AssistantMessage>? messages,
    List<AssistantPinnedItem>? pinnedGuides,
    String? liveTranscript,
    String? voiceError,
    bool clearVoiceError = false,
  }) {
    return AssistantState(
      isContextLoading: isContextLoading ?? this.isContextLoading,
      isSending: isSending ?? this.isSending,
      isListening: isListening ?? this.isListening,
      isSpeaking: isSpeaking ?? this.isSpeaking,
      voiceReplyEnabled: voiceReplyEnabled ?? this.voiceReplyEnabled,
      language: language ?? this.language,
      voiceGender: voiceGender ?? this.voiceGender,
      speechRate: speechRate ?? this.speechRate,
      currentRoute: currentRoute ?? this.currentRoute,
      selectedModuleId: selectedModuleId ?? this.selectedModuleId,
      activeModule: activeModule ?? this.activeModule,
      modules: modules ?? this.modules,
      liveChips: liveChips ?? this.liveChips,
      messages: messages ?? this.messages,
      pinnedGuides: pinnedGuides ?? this.pinnedGuides,
      liveTranscript: liveTranscript ?? this.liveTranscript,
      voiceError: clearVoiceError ? null : (voiceError ?? this.voiceError),
    );
  }
}

class AssistantNotifier extends StateNotifier<AssistantState> {
  static const _prefLangKey = 'saark_ai_language';
  static const _prefVoiceGenderKey = 'saark_ai_voice_gender';
  static const _prefSpeechRateKey = 'saark_ai_speech_rate';
  static const _prefPinnedKey = 'saark_ai_pinned_guides';

  final AssistantRepository _repo;
  int _msgSeq = 0;
  int _requestEpoch = 0;
  bool _prefsLoaded = false;

  AssistantNotifier(this._repo) : super(const AssistantState());

  String _nextId() {
    _msgSeq += 1;
    return 'ai-msg-$_msgSeq';
  }

  Future<void> _restorePreferences() async {
    if (_prefsLoaded) return;
    _prefsLoaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedLang = prefs.getString(_prefLangKey);
      final savedGender = prefs.getString(_prefVoiceGenderKey);
      final savedRate = prefs.getDouble(_prefSpeechRateKey);
      final savedPinsRaw = prefs.getString(_prefPinnedKey);

      var pins = const <AssistantPinnedItem>[];
      if (savedPinsRaw != null && savedPinsRaw.isNotEmpty) {
        final decoded = jsonDecode(savedPinsRaw);
        if (decoded is List) {
          pins = decoded
              .whereType<Map>()
              .map((m) =>
                  AssistantPinnedItem.fromJson(Map<String, dynamic>.from(m)))
              .toList();
        }
      }

      state = state.copyWith(
        language: (savedLang == 'mr' || savedLang == 'en') ? savedLang : null,
        voiceGender: (savedGender == 'male' || savedGender == 'female')
            ? savedGender
            : null,
        speechRate:
            (savedRate != null && savedRate >= 0.7 && savedRate <= 1.5)
                ? savedRate
                : null,
        pinnedGuides: pins,
      );
    } catch (_) {}
  }

  Future<void> _savePref(String key, String value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, value);
    } catch (_) {}
  }

  Future<void> initializeForRoute(String route, {String? moduleHint}) async {
    await _restorePreferences();
    final epoch = ++_requestEpoch;
    final previousModuleId = state.activeModule?.id;
    final normalizedRoute = route.trim().isEmpty ? '/dashboard' : route.trim();
    state = state.copyWith(
      isContextLoading: true,
      currentRoute: normalizedRoute,
      clearVoiceError: true,
    );
    try {
      final results = await Future.wait([
        _repo.fetchContext(
          route: normalizedRoute,
          moduleHint: moduleHint,
          language: state.language,
        ),
        _repo
            .fetchLiveSummary(language: state.language)
            .catchError((_) => const <AssistantLiveChip>[]),
      ]);
      if (epoch != _requestEpoch) return;
      final bundle = results[0] as AssistantContextBundle;
      final chips = results[1] as List<AssistantLiveChip>;
      final welcomeMessages = List<AssistantMessage>.from(state.messages);
      if (welcomeMessages.isEmpty) {
        final isMr = bundle.language == 'mr';
        final sampleQ = bundle.activeModule.quickQuestions.isNotEmpty
            ? bundle.activeModule.quickQuestions.first
            : (isMr
                ? 'हे मॉड्यूल कसे वापरायचे?'
                : 'How do I use this module?');
        welcomeMessages.add(
          AssistantMessage(
            id: _nextId(),
            isUser: false,
            language: bundle.language,
            text: isMr
                ? 'नमस्कार! मी ${bundle.activeModule.name} साठी तुमचा SAARK AI मदतनीस आहे.\n\n${bundle.activeModule.overview}\n\nतुम्ही टाईप करून किंवा माईक बटणावर क्लिक करून प्रश्न विचारू शकता — उदाहरणार्थ: "$sampleQ".'
                : 'Hi! I am your SAARK ERP AI Help Assistant for ${bundle.activeModule.name}.\n\n${bundle.activeModule.overview}\n\nAsk me by text or tap the Mic button to ask by voice — for example: "$sampleQ".',
            spokenSummary: isMr
                ? 'नमस्कार! मी ${bundle.activeModule.name} साठी तुमचा सार्क एआय मदतनीस आहे. ${bundle.activeModule.overview}'
                : 'Hello! I am your SAARK ERP Assistant for ${bundle.activeModule.name}. ${bundle.activeModule.overview}',
            moduleId: bundle.activeModule.id,
            moduleName: bundle.activeModule.name,
            steps: bundle.activeModule.howToUse,
            followUpQuestions: bundle.activeModule.quickQuestions,
            timestamp: DateTime.now(),
          ),
        );
      } else if (previousModuleId != null &&
          previousModuleId != bundle.activeModule.id) {
        final isMrSwitch = bundle.language == 'mr';
        welcomeMessages.add(
          AssistantMessage(
            id: _nextId(),
            isUser: false,
            language: bundle.language,
            text: isMrSwitch
                ? 'तुम्ही आता ${bundle.activeModule.name} विभागात आहात.\n\n${bundle.activeModule.overview}'
                : 'Switched context to your current page: ${bundle.activeModule.name}.\n\n${bundle.activeModule.overview}',
            spokenSummary: isMrSwitch
                ? 'आता ${bundle.activeModule.name} विभागासाठी मदत तयार आहे.'
                : 'Context updated to ${bundle.activeModule.name}.',
            moduleId: bundle.activeModule.id,
            moduleName: bundle.activeModule.name,
            steps: bundle.activeModule.howToUse,
            followUpQuestions: bundle.activeModule.quickQuestions,
            timestamp: DateTime.now(),
          ),
        );
      }

      state = state.copyWith(
        isContextLoading: false,
        language: bundle.language,
        selectedModuleId: bundle.activeModule.id,
        activeModule: bundle.activeModule,
        modules: bundle.modules,
        liveChips: chips,
        messages: welcomeMessages,
      );
    } catch (_) {
      state = state.copyWith(
        isContextLoading: false,
        messages: state.messages.isEmpty
            ? [
                AssistantMessage(
                  id: _nextId(),
                  isUser: false,
                  language: state.language,
                  text: state.isMarathi
                      ? 'SAARK AI मदतनीस तयार आहे. सेल्स, टास्क मॅनेजर, दैनिक काम, प्रॉडक्शन, HR किंवा Admin बद्दल प्रश्न विचारा.'
                      : 'SAARK AI Help Assistant is ready. Type or speak your question about Sales, Tasks & Daily Work, Production, HR, Admin, Purchase, or Accounts.',
                  timestamp: DateTime.now(),
                ),
              ]
            : state.messages,
      );
    }
  }

  Future<void> setLanguage(String language) async {
    final nextLang = language == 'mr' ? 'mr' : 'en';
    if (nextLang == state.language) return;
    final epoch = ++_requestEpoch;
    stopVoiceInput();
    stopSpeech();
    state = state.copyWith(
      language: nextLang,
      isContextLoading: true,
      clearVoiceError: true,
    );
    await _savePref(_prefLangKey, nextLang);

    try {
      final results = await Future.wait([
        _repo.fetchContext(
          route: state.currentRoute,
          moduleHint: state.selectedModuleId,
          language: nextLang,
        ),
        _repo
            .fetchLiveSummary(language: nextLang)
            .catchError((_) => const <AssistantLiveChip>[]),
      ]);
      if (epoch != _requestEpoch) return;

      final bundle = results[0] as AssistantContextBundle;
      final chips = results[1] as List<AssistantLiveChip>;
      final isMr = nextLang == 'mr';
      final langMsg = AssistantMessage(
        id: _nextId(),
        isUser: false,
        language: nextLang,
        text: isMr
            ? 'भाषा मराठीवर बदलली आहे (${bundle.activeModule.name}). आता तुम्ही मराठीतून बोलून किंवा टाईप करून माहिती विचारू शकता.'
            : 'Switched assistant language to English (${bundle.activeModule.name}). Ask your questions by voice or text.',
        spokenSummary: isMr
            ? 'भाषा मराठीवर बदलली आहे. आता तुम्ही मराठीतून विचारू शकता.'
            : 'Switched assistant language to English.',
        moduleId: bundle.activeModule.id,
        moduleName: bundle.activeModule.name,
        steps: bundle.activeModule.howToUse,
        followUpQuestions: bundle.activeModule.quickQuestions,
        timestamp: DateTime.now(),
      );
      state = state.copyWith(
        isContextLoading: false,
        activeModule: bundle.activeModule,
        modules: bundle.modules,
        liveChips: chips,
        messages: [...state.messages, langMsg],
      );
    } catch (_) {
      if (epoch != _requestEpoch) return;
      state = state.copyWith(isContextLoading: false);
    }
  }

  Future<void> setVoiceGender(String gender) async {
    final nextGender = gender == 'male' ? 'male' : 'female';
    if (nextGender == state.voiceGender) return;
    stopSpeech();
    state = state.copyWith(voiceGender: nextGender);
    await _savePref(_prefVoiceGenderKey, nextGender);
  }

  void playVoiceSample() {
    final sampleText = state.isMarathi
        ? (state.voiceGender == 'male'
            ? 'नमस्कार! मी तुमचा सार्क एआय पुरुष मदतनीस आहे. आज तुम्हाला काय मदत हवी आहे?'
            : 'नमस्कार! मी तुमची सार्क एआय महिला मदतनीस आहे. आज तुम्हाला काय मदत हवी आहे?')
        : (state.voiceGender == 'male'
            ? 'Hello! I am your SAARK ERP Gents voice assistant. How can I help you today?'
            : 'Hello! I am your SAARK ERP Ladies voice assistant. How can I help you today?');
    speakMessage(sampleText);
  }

  Future<void> requestLiveBriefing() {
    final prompt = state.isMarathi
        ? 'माझा आजचा सारांश द्या'
        : 'Give me my today ERP briefing & pending work';
    return askQuestion(prompt);
  }

  Future<void> selectModule(String moduleId) async {
    state = state.copyWith(
      selectedModuleId: moduleId,
      isContextLoading: true,
      clearVoiceError: true,
    );
    try {
      final bundle = await _repo.fetchContext(
        route: state.currentRoute,
        moduleHint: moduleId,
        language: state.language,
      );
      final isMr = state.isMarathi;
      final switchedMsg = AssistantMessage(
        id: _nextId(),
        isUser: false,
        language: state.language,
        text: isMr
            ? 'मदत मार्गदर्शक "${bundle.activeModule.name}" वर बदलला आहे.\n\n${bundle.activeModule.overview}'
            : 'Switched guidance to ${bundle.activeModule.name}.\n\n${bundle.activeModule.overview}',
        spokenSummary: isMr
            ? 'मदत मार्गदर्शक ${bundle.activeModule.name} वर बदलला आहे.'
            : 'Switched help guide to ${bundle.activeModule.name}.',
        moduleId: bundle.activeModule.id,
        moduleName: bundle.activeModule.name,
        steps: bundle.activeModule.howToUse,
        followUpQuestions: bundle.activeModule.quickQuestions,
        timestamp: DateTime.now(),
      );
      state = state.copyWith(
        isContextLoading: false,
        selectedModuleId: bundle.activeModule.id,
        activeModule: bundle.activeModule,
        modules: bundle.modules,
        messages: [...state.messages, switchedMsg],
      );
    } catch (_) {
      state = state.copyWith(isContextLoading: false);
    }
  }

  Future<void> askQuestion(String rawText, {bool viaVoice = false}) async {
    final question = rawText.trim();
    if (question.isEmpty || state.isSending) return;

    stopSpeech();
    final historyTurns = state.messages
        .where((m) => m.text.trim().isNotEmpty)
        .toList()
        .reversed
        .take(6)
        .toList()
        .reversed
        .map((m) => {
              'role': m.isUser ? 'user' : 'assistant',
              'text': m.text,
            })
        .toList();

    final userMsg = AssistantMessage(
      id: _nextId(),
      isUser: true,
      viaVoice: viaVoice,
      language: state.language,
      text: question,
      timestamp: DateTime.now(),
    );

    state = state.copyWith(
      isSending: true,
      liveTranscript: '',
      clearVoiceError: true,
      messages: [...state.messages, userMsg],
    );

    try {
      final reply = await _repo.ask(
        question: question,
        currentRoute: state.currentRoute,
        moduleContext: state.selectedModuleId,
        language: state.language,
        history: historyTurns,
      );

      final assistantMsg = AssistantMessage(
        id: _nextId(),
        isUser: false,
        language: reply.language,
        text: reply.answer,
        spokenSummary: reply.spokenSummary,
        moduleId: reply.moduleId,
        moduleName: reply.moduleName,
        steps: reply.steps,
        actions: reply.actions,
        cards: reply.cards,
        metrics: reply.metrics,
        followUpQuestions: reply.followUpQuestions,
        source: reply.source,
        timestamp: DateTime.now(),
      );

      state = state.copyWith(
        isSending: false,
        language: reply.language,
        selectedModuleId: reply.moduleId,
        messages: [...state.messages, assistantMsg],
      );

      if (reply.source == 'action_executed') {
        _repo.fetchLiveSummary(language: reply.language).then((chips) {
          if (mounted) state = state.copyWith(liveChips: chips);
        }).catchError((_) {});
      }

      if (state.voiceReplyEnabled && viaVoice && state.voiceOutputSupported) {
        speakMessage(
          reply.spokenSummary,
          localeOverride: reply.language == 'mr' ? 'mr-IN' : 'en-IN',
        );
      }
    } catch (e) {
      final errMsg = AssistantMessage(
        id: _nextId(),
        isUser: false,
        language: state.language,
        text: state.isMarathi
            ? 'क्षमस्व, SAARK AI सर्व्हरशी संपर्क होऊ शकला नाही (${parseDioError(e)}). कृपया पुन्हा प्रयत्न करा.'
            : 'Sorry, I could not reach the SAARK AI Help server (${parseDioError(e)}). Please check your connection and try again.',
        timestamp: DateTime.now(),
      );
      state = state.copyWith(
        isSending: false,
        messages: [...state.messages, errMsg],
      );
    }
  }

  void startVoiceInput() {
    if (!state.voiceInputSupported) {
      state = state.copyWith(
        voiceError: state.isMarathi
            ? 'व्हॉइस इनपुटसाठी Chrome/Edge ब्राउझर आणि मायक्रोफोन परवानगी आवश्यक आहे. तुम्ही खाली टाईप करू शकता.'
            : 'Voice input requires a Chrome/Edge browser with microphone permission. You can type your question below.',
      );
      return;
    }
    if (state.isListening) {
      stopVoiceInput();
      return;
    }
    stopSpeech();
    state = state.copyWith(
      isListening: true,
      liveTranscript: '',
      clearVoiceError: true,
    );

    var submittedFromVoice = false;
    web_utils.startVoiceRecognition(
      locale: state.speechLocale,
      onResult: (transcript, isFinal) {
        state = state.copyWith(liveTranscript: transcript);
        if (isFinal && !submittedFromVoice && transcript.trim().isNotEmpty) {
          submittedFromVoice = true;
          state = state.copyWith(isListening: false);
          askQuestion(transcript, viaVoice: true);
        }
      },
      onError: (err) {
        state = state.copyWith(
          isListening: false,
          voiceError: err,
        );
      },
      onEnd: () {
        final pending = state.liveTranscript.trim();
        state = state.copyWith(isListening: false);
        if (!submittedFromVoice && pending.isNotEmpty) {
          submittedFromVoice = true;
          askQuestion(pending, viaVoice: true);
        }
      },
    );
  }

  void stopVoiceInput() {
    web_utils.stopVoiceRecognition();
    final pending = state.liveTranscript.trim();
    state = state.copyWith(isListening: false);
    if (pending.isNotEmpty) {
      askQuestion(pending, viaVoice: true);
    }
  }

  void stopVoiceInputKeepDraft() {
    web_utils.stopVoiceRecognition();
    state = state.copyWith(isListening: false);
  }

  Future<void> cycleSpeechRate() async {
    final nextRate =
        state.speechRate < 0.95 ? 1.0 : (state.speechRate < 1.05 ? 1.15 : 0.85);
    stopSpeech();
    state = state.copyWith(speechRate: nextRate);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_prefSpeechRateKey, nextRate);
    } catch (_) {}
  }

  Future<void> togglePinMessage(AssistantMessage msg) async {
    final exists = state.pinnedGuides.any((p) => p.text == msg.text);
    final updated = exists
        ? state.pinnedGuides.where((p) => p.text != msg.text).toList()
        : [
            AssistantPinnedItem(
              title: msg.moduleName ?? 'SAARK AI Note',
              text: msg.text,
              language: msg.language,
            ),
            ...state.pinnedGuides.take(11),
          ];
    state = state.copyWith(pinnedGuides: updated);
    await _savePref(
      _prefPinnedKey,
      jsonEncode(updated.map((e) => e.toJson()).toList()),
    );
  }

  bool isPinned(AssistantMessage msg) {
    return state.pinnedGuides.any((p) => p.text == msg.text);
  }

  String buildExportTranscript() {
    final buf = StringBuffer();
    buf.writeln('SAARK ERP AI Assistant Transcript');
    buf.writeln('Generated: ${DateTime.now().toIso8601String()}');
    buf.writeln('---');
    for (final m in state.messages) {
      final speaker = m.isUser ? 'USER' : 'SAARK AI (${m.moduleName ?? 'ERP'})';
      buf.writeln('[$speaker]');
      buf.writeln(m.text);
      buf.writeln('');
    }
    return buf.toString();
  }

  Future<void> requestAnalytics() {
    final prompt =
        state.isMarathi ? 'विश्लेषण दाखवा' : 'Show ERP analytics';
    return askQuestion(prompt);
  }

  void speakMessage(String text, {String? localeOverride}) {
    final clean = text.trim();
    if (clean.isEmpty) return;
    if (!state.voiceOutputSupported) {
      state = state.copyWith(
        voiceError: state.isMarathi
            ? 'व्हॉइस आउटपुट फक्त समर्थित वेब ब्राउझरमध्ये उपलब्ध आहे.'
            : 'Voice playback is only available in supported browsers.',
      );
      return;
    }
    state = state.copyWith(isSpeaking: true, clearVoiceError: true);
    web_utils.speakAssistantText(
      clean,
      locale: localeOverride ?? state.speechLocale,
      voiceGender: state.voiceGender,
      speechRate: state.speechRate,
      onDone: () {
        if (mounted) {
          state = state.copyWith(isSpeaking: false);
        }
      },
    );
  }

  void stopSpeech() {
    web_utils.stopAssistantSpeech();
    if (state.isSpeaking) {
      state = state.copyWith(isSpeaking: false);
    }
  }

  void toggleVoiceReply() {
    final next = !state.voiceReplyEnabled;
    if (!next) {
      stopSpeech();
    }
    state = state.copyWith(voiceReplyEnabled: next);
  }

  void clearConversation() {
    stopVoiceInput();
    stopSpeech();
    final mod = state.activeModule;
    state = state.copyWith(
      messages: [
        AssistantMessage(
          id: _nextId(),
          isUser: false,
          language: state.language,
          text: state.isMarathi
              ? (mod != null
                  ? '${mod.name} साठी नवीन मदत संवाद सुरू केला आहे. मराठीत टाईप किंवा व्हॉइसद्वारे प्रश्न विचारा!'
                  : 'नवीन मदत संवाद सुरू केला आहे. मराठीत टाईप किंवा व्हॉइसद्वारे प्रश्न विचारा!')
              : (mod != null
                  ? 'Started a fresh help chat for ${mod.name}. Ask any question by typing or using voice!'
                  : 'Started a fresh help chat. Ask any question by typing or using voice!'),
          moduleId: mod?.id,
          moduleName: mod?.name,
          followUpQuestions: mod?.quickQuestions ?? const [],
          timestamp: DateTime.now(),
        ),
      ],
    );
  }

  @override
  void dispose() {
    web_utils.stopVoiceRecognition();
    web_utils.stopAssistantSpeech();
    super.dispose();
  }
}

final assistantProvider =
    StateNotifierProvider<AssistantNotifier, AssistantState>((ref) {
  return AssistantNotifier(ref.watch(assistantRepositoryProvider));
});
