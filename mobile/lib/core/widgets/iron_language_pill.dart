import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/locale_provider.dart';
import '../services/sound_service.dart';
import '../theme/app_colors.dart';
import 'iron_tactile.dart';

/// Compact bilingual AR / EN language toggle pill for IRON COACH screens.
class IronLanguagePill extends ConsumerWidget {
  const IronLanguagePill({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final isArabic = locale.languageCode == 'ar';

    return IronTactile(
      pressedScale: 0.95,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            SoundService.instance.playTap();
            ref.read(localeProvider.notifier).toggleLocale();
          },
          borderRadius: BorderRadius.circular(999),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 10 : 14,
              vertical: compact ? 6 : 8,
            ),
            decoration: BoxDecoration(
              color: AppColors.charcoal.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AppColors.subtleBorder),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.translate_rounded,
                  size: 16,
                  color: AppColors.kiwiLime,
                ),
                const SizedBox(width: 6),
                Text(
                  isArabic ? 'AR' : 'EN',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: AppColors.offWhite,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  '/',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppColors.secondaryGray,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  isArabic ? 'EN' : 'AR',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppColors.secondaryGray,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
