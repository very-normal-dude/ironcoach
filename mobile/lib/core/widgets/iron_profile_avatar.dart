import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Circular athlete avatar framed with a subtle Kiwi Lime (`#C7FF35`) ring
/// and clean fallback to profile icon (or initials when requested).
class IronProfileAvatar extends StatelessWidget {
  const IronProfileAvatar({
    super.key,
    required this.bytes,
    this.size = 44,
    this.ringWidth = 1.6,
    this.displayName,
    this.preferInitials = false,
  });

  final Uint8List? bytes;
  final double size;
  final double ringWidth;
  final String? displayName;
  final bool preferInitials;

  String? _extractInitials() {
    final trimmed = displayName?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    final parts = trimmed
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList(growable: false);
    if (parts.isEmpty) return null;
    if (parts.length == 1) {
      return parts.first.characters.take(1).toString().toUpperCase();
    }
    final first = parts.first.characters.take(1).toString();
    final last = parts.last.characters.take(1).toString();
    return '$first$last'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final hasPhoto = bytes != null && bytes!.isNotEmpty;
    final initials = preferInitials ? _extractInitials() : null;

    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(ringWidth),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.charcoal,
        border: Border.all(
          color: AppColors.kiwiLime.withValues(alpha: hasPhoto ? 0.85 : 0.65),
          width: ringWidth,
        ),
      ),
      child: ClipOval(
        child: Container(
          color: AppColors.charcoalElevated,
          alignment: Alignment.center,
          child: hasPhoto
              ? Image.memory(
                  bytes!,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => _buildFallback(context, initials),
                )
              : _buildFallback(context, initials),
        ),
      ),
    );
  }

  Widget _buildFallback(BuildContext context, String? initials) {
    if (initials != null && initials.isNotEmpty) {
      return Text(
        initials,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          color: AppColors.kiwiLime,
          fontWeight: FontWeight.w800,
          fontSize: size * 0.36,
        ),
      );
    }

    return Icon(
      Icons.person_outline_rounded,
      color: AppColors.offWhite,
      size: size * 0.5,
    );
  }
}
