import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saark_erp_mobile/core/auth/auth_provider.dart';
import 'package:saark_erp_mobile/core/network/dio_client.dart';

class AppNotificationItem {
  final String id;
  final String title;
  final String message;
  final String module;
  final String? entityId;
  final bool isRead;
  final DateTime createdAt;

  const AppNotificationItem({
    required this.id,
    required this.title,
    required this.message,
    required this.module,
    this.entityId,
    required this.isRead,
    required this.createdAt,
  });

  factory AppNotificationItem.fromJson(Map<String, dynamic> json) {
    return AppNotificationItem(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Notification',
      message: json['message']?.toString() ?? '',
      module: json['module']?.toString() ?? 'GENERAL',
      entityId: json['entityId']?.toString(),
      isRead: json['isRead'] == true,
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }

  bool get isBlockerAlert {
    final t = title.toLowerCase();
    final m = message.toLowerCase();
    return t.contains('blocker') || m.contains('marked you as a blocker') || m.contains('marked as blocker');
  }

  String get roleLabel {
    if (isBlockerAlert) return 'YOU ARE BLOCKER';
    final t = title.toLowerCase();
    if (t.contains('owner')) return 'TASK OWNER';
    if (t.contains('team')) return 'TEAM TASK';
    if (module.toUpperCase() == 'TASK') return 'TASK ASSIGNEE';
    return 'ALERT';
  }

  AppNotificationItem copyWith({bool? isRead}) {
    return AppNotificationItem(
      id: id,
      title: title,
      message: message,
      module: module,
      entityId: entityId,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
    );
  }
}

class NotificationsState {
  final List<AppNotificationItem> items;
  final bool isLoading;
  final bool hasLoadedOnce;
  final String? error;
  final AppNotificationItem? pendingAlert;

  const NotificationsState({
    this.items = const [],
    this.isLoading = false,
    this.hasLoadedOnce = false,
    this.error,
    this.pendingAlert,
  });

  int get unreadCount => items.where((item) => !item.isRead).length;

  NotificationsState copyWith({
    List<AppNotificationItem>? items,
    bool? isLoading,
    bool? hasLoadedOnce,
    String? error,
    AppNotificationItem? pendingAlert,
    bool clearError = false,
    bool clearPendingAlert = false,
  }) {
    return NotificationsState(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      hasLoadedOnce: hasLoadedOnce ?? this.hasLoadedOnce,
      error: clearError ? null : (error ?? this.error),
      pendingAlert: clearPendingAlert
          ? null
          : (pendingAlert ?? this.pendingAlert),
    );
  }
}

class NotificationsNotifier extends StateNotifier<NotificationsState> {
  final Dio _dio;
  final String? Function() _readUserId;
  final Set<String> _announcedIds = <String>{};
  String? _activeUserId;

  NotificationsNotifier(
    this._dio,
    this._readUserId, {
    NotificationsState initialState = const NotificationsState(),
  }) : super(initialState);

  List<dynamic> _extractList(dynamic body) {
    if (body is List) return body;
    if (body is Map<String, dynamic>) {
      final inner = body['data'];
      if (inner is List) return inner;
    }
    return const [];
  }

  void resetForLogout() {
    _activeUserId = null;
    _announcedIds.clear();
    state = const NotificationsState();
  }

  Future<void> fetchNotifications({bool silent = false}) async {
    final userId = _readUserId();
    if (userId == null || userId.isEmpty) {
      resetForLogout();
      return;
    }
    if (_activeUserId != userId) {
      _activeUserId = userId;
      _announcedIds.clear();
      state = const NotificationsState();
    }

    if (!silent) {
      state = state.copyWith(isLoading: true, clearError: true);
    }

    try {
      final res = await _dio.get('/notifications');
      final rawList = _extractList(res.data);
      final parsed = rawList
          .whereType<Map>()
          .map((e) => AppNotificationItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      AppNotificationItem? nextAlert;
      final unseenUnread = parsed
          .where((item) => !item.isRead && !_announcedIds.contains(item.id))
          .toList();

      if (unseenUnread.isNotEmpty) {
        nextAlert = unseenUnread.first;
        for (final item in unseenUnread) {
          _announcedIds.add(item.id);
        }
      }

      state = state.copyWith(
        items: parsed,
        isLoading: false,
        hasLoadedOnce: true,
        pendingAlert: nextAlert,
        clearError: true,
      );
    } catch (e) {
      if (!silent) {
        state = state.copyWith(
          isLoading: false,
          error: 'Failed to load notifications',
        );
      }
    }
  }

  void dismissPendingAlert() {
    if (state.pendingAlert != null) {
      state = state.copyWith(clearPendingAlert: true);
    }
  }

  Future<void> markAsRead(String notificationId) async {
    final previous = state.items;
    state = state.copyWith(
      items: [
        for (final item in previous)
          if (item.id == notificationId) item.copyWith(isRead: true) else item,
      ],
      clearPendingAlert: state.pendingAlert?.id == notificationId,
    );

    try {
      await _dio.put('/notifications/$notificationId/read');
    } catch (_) {
      state = state.copyWith(items: previous);
    }
  }

  Future<void> markAllAsRead() async {
    final previous = state.items;
    if (previous.every((item) => item.isRead)) return;

    state = state.copyWith(
      items: [for (final item in previous) item.copyWith(isRead: true)],
      clearPendingAlert: true,
    );

    try {
      await _dio.put('/notifications/read-all');
    } catch (_) {
      state = state.copyWith(items: previous);
    }
  }
}

final notificationsProvider =
    StateNotifierProvider<NotificationsNotifier, NotificationsState>((ref) {
      final dio = ref.watch(dioProvider);
      final notifier = NotificationsNotifier(
        dio,
        () => ref.read(currentUserProvider)?.id,
      );

      ref.listen<AuthUser?>(currentUserProvider, (previous, next) {
        if (next == null) {
          notifier.resetForLogout();
        } else if (previous?.id != next.id) {
          notifier.fetchNotifications();
        }
      });

      return notifier;
    });
