import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
import 'user_avatar_image_io.dart'
    if (dart.library.js_interop) 'user_avatar_image_web.dart';

/// Avatar lingkaran profil pengguna dengan fallback inisial nama.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    this.imageUrl,
    required this.name,
    this.size = 40,
  });

  final String? imageUrl;
  final String name;
  final double size;

  String _extractInitials(String rawName) {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) return '?';

    final parts = trimmed.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return parts.first[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim();
    final hasImage = url != null && url.isNotEmpty;
    final initials = _extractInitials(name);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.primaryTealSoft,
        border: Border.all(
          color: AppColors.primaryTeal.withValues(alpha: 0.25),
          width: AppSizes.borderMedium,
        ),
      ),
      child: ClipOval(
        child: hasImage
            ? buildAvatarNetworkImage(
                url: url,
                size: size,
                fallback: _InitialsFallback(
                  initials: initials,
                  size: size,
                ),
              )
            : _InitialsFallback(
                initials: initials,
                size: size,
              ),
      ),
    );
  }
}

class _InitialsFallback extends StatelessWidget {
  const _InitialsFallback({
    required this.initials,
    required this.size,
  });

  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    final baseStyle = Theme.of(context).textTheme.labelLarge;
    final fontSize = size == 40 ? AppFontSizes.md : size * 0.35;

    return Center(
      child: Text(
        initials,
        maxLines: 1,
        style: (baseStyle ?? const TextStyle()).copyWith(
          color: AppColors.primaryTealDark,
          fontWeight: FontWeight.w700,
          fontSize: fontSize,
          height: 1,
        ),
      ),
    );
  }
}
