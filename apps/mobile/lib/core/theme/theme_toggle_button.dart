import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:saark_erp_mobile/core/theme/app_theme.dart';
import 'package:saark_erp_mobile/core/theme/theme_provider.dart';

class ThemeModeToggleButton extends ConsumerWidget {
  final bool compact;

  const ThemeModeToggleButton({super.key, this.compact = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    final isDark = mode == ThemeMode.dark;

    if (compact) {
      return IconButton(
        tooltip: isDark ? 'Switch to White Mode' : 'Switch to Dark Mode',
        onPressed: () => ref.read(themeModeProvider.notifier).toggleTheme(),
        icon: Icon(
          isDark ? LucideIcons.sun : LucideIcons.moon,
          size: 19,
          color: isDark ? const Color(0xFFFBBF24) : AppTheme.lightText,
        ),
      );
    }

    return Tooltip(
      message: isDark ? 'Switch to White Screen Mode' : 'Switch to Dark Mode',
      child: InkWell(
        onTap: () => ref.read(themeModeProvider.notifier).toggleTheme(),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: AppTheme.card(context),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppTheme.border(context)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isDark ? LucideIcons.sun : LucideIcons.moon,
                size: 15,
                color: isDark ? const Color(0xFFFBBF24) : AppTheme.primary,
              ),
              const SizedBox(width: 6),
              Text(
                isDark ? 'White View' : 'Dark View',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
