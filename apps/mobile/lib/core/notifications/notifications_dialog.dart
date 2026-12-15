import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:saark_erp_mobile/core/notifications/notifications_provider.dart';
import 'package:saark_erp_mobile/core/theme/app_theme.dart';
import 'package:saark_erp_mobile/core/widgets/birthday_celebration_dialog.dart';

class NotificationsDialog extends ConsumerWidget {
  final Map<String, dynamic>? birthdayData;

  const NotificationsDialog({super.key, this.birthdayData});

  static Future<void> show(
    BuildContext context, {
    Map<String, dynamic>? birthdayData,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => NotificationsDialog(birthdayData: birthdayData),
    );
  }

  String _formatRelativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d/$m/${dt.year}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifState = ref.watch(notificationsProvider);
    final hasBirthday =
        birthdayData != null && birthdayData!['hasCelebrantsToday'] == true;
    final items = notifState.items;
    final unread = notifState.unreadCount;

    return Dialog(
      backgroundColor: AppTheme.surface(context),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppTheme.border(context)),
      ),
      child: SizedBox(
        width: 460,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 580),
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 10, 12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      LucideIcons.bellRing,
                      size: 18,
                      color: AppTheme.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Notifications',
                          style: TextStyle(
                            color: AppTheme.textPrimary(context),
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (unread > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.primary,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '$unread Unread',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => ref
                        .read(notificationsProvider.notifier)
                        .fetchNotifications(),
                    icon: Icon(
                      LucideIcons.refreshCw,
                      size: 16,
                      color: AppTheme.textSecondary(context),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(
                      LucideIcons.x,
                      size: 18,
                      color: AppTheme.textSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: AppTheme.border(context)),

            if (unread > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                child: SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '$unread unread alert${unread == 1 ? '' : 's'}',
                        style: TextStyle(
                          color: AppTheme.textSecondary(context),
                          fontSize: 12,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => ref
                            .read(notificationsProvider.notifier)
                            .markAllAsRead(),
                        icon: const Icon(LucideIcons.checkCheck, size: 14),
                        label: const Text('Mark all read'),
                        style: TextButton.styleFrom(
                          foregroundColor: AppTheme.primary,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          minimumSize: const Size(0, 30),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          textStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Optional Birthday Celebrations shortcut
            if (hasBirthday)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                child: InkWell(
                  onTap: () {
                    Navigator.of(context).pop();
                    BirthdayCelebrationDialog.show(context, birthdayData!);
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppTheme.primary.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.cake_outlined,
                          size: 18,
                          color: AppTheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Birthday Celebrations Today — View details',
                            style: TextStyle(
                              color: AppTheme.textPrimary(context),
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const Icon(
                          LucideIcons.chevronRight,
                          size: 16,
                          color: AppTheme.primary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // Body List
            Flexible(
              child: notifState.isLoading && items.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(36),
                      child: Center(
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: AppTheme.primary,
                        ),
                      ),
                    )
                  : items.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 42,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LucideIcons.bellOff,
                            size: 36,
                            color: AppTheme.textMuted(context),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'All caught up',
                            style: TextStyle(
                              color: AppTheme.textPrimary(context),
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Assigned tasks and system alerts will appear here.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppTheme.textSecondary(context),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(14),
                      shrinkWrap: true,
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final item = items[index];
                        final isTask =
                            item.module.toUpperCase() == 'TASK' &&
                            (item.entityId?.isNotEmpty ?? false);
                        final isBlocker = item.isBlockerAlert;
                        final accent = isBlocker
                            ? AppTheme.error
                            : (isTask ? AppTheme.primary : AppTheme.info);

                        return InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () async {
                            if (!item.isRead) {
                              await ref
                                  .read(notificationsProvider.notifier)
                                  .markAsRead(item.id);
                            }
                            if (!context.mounted) return;
                            Navigator.of(context).pop();
                            if (isTask) {
                              context.go('/tasks/${item.entityId}');
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: item.isRead
                                  ? AppTheme.card(context)
                                  : AppTheme.surface(context),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: item.isRead
                                    ? AppTheme.border(context)
                                    : accent.withValues(alpha: 0.55),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  margin: const EdgeInsets.only(top: 2),
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: accent.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Icon(
                                    isBlocker
                                        ? LucideIcons.shieldAlert
                                        : (isTask
                                              ? LucideIcons.clipboardCheck
                                              : LucideIcons.bell),
                                    size: 16,
                                    color: accent,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          if (!item.isRead)
                                            Container(
                                              width: 7,
                                              height: 7,
                                              margin: const EdgeInsets.only(
                                                right: 6,
                                              ),
                                              decoration: BoxDecoration(
                                                color: accent,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                          Expanded(
                                            child: Text(
                                              item.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color:
                                                    AppTheme.textPrimary(context),
                                                fontSize: 13.5,
                                                fontWeight: item.isRead
                                                    ? FontWeight.w500
                                                    : FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            _formatRelativeTime(item.createdAt),
                                            style: TextStyle(
                                              color: AppTheme.textMuted(context),
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (isTask) ...[
                                        const SizedBox(height: 5),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: accent.withValues(alpha: 0.15),
                                            borderRadius: BorderRadius.circular(5),
                                            border: Border.all(
                                              color: accent.withValues(alpha: 0.45),
                                            ),
                                          ),
                                          child: Text(
                                            item.roleLabel,
                                            style: TextStyle(
                                              color: isBlocker &&
                                                      AppTheme.isDark(context)
                                                  ? const Color(0xFFFCA5A5)
                                                  : accent,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 0.4,
                                            ),
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 4),
                                      Text(
                                        item.message,
                                        maxLines: 3,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: AppTheme.textSecondary(context),
                                          fontSize: 12.5,
                                          height: 1.35,
                                        ),
                                      ),
                                      if (isTask || !item.isRead) ...[
                                        const SizedBox(height: 8),
                                        SizedBox(
                                          width: double.infinity,
                                          child: Wrap(
                                            spacing: 10,
                                            runSpacing: 4,
                                            alignment:
                                                WrapAlignment.spaceBetween,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
                                              if (isTask)
                                                const Text(
                                                  'Open Task →',
                                                  style: TextStyle(
                                                    color: AppTheme.primary,
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              if (!item.isRead)
                                                GestureDetector(
                                                  onTap: () => ref
                                                      .read(
                                                        notificationsProvider
                                                            .notifier,
                                                      )
                                                      .markAsRead(item.id),
                                                  child: Text(
                                                    'Mark read',
                                                    style: TextStyle(
                                                      color: AppTheme.textMuted(
                                                        context,
                                                      ),
                                                      fontSize: 11.5,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}
