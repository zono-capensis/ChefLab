import 'package:material_ui/material_ui.dart';

/// Origin platform of a recipe in ChefLab.
enum SourcePlatform {
  api,
  youtube,
  tiktok,
  instagram,
  facebook,
  web,
  manual;

  String get label => switch (this) {
    SourcePlatform.api => 'Recetario ChefLab',
    SourcePlatform.youtube => 'YouTube',
    SourcePlatform.tiktok => 'TikTok',
    SourcePlatform.instagram => 'Instagram',
    SourcePlatform.facebook => 'Facebook',
    SourcePlatform.web => 'Web / Blog',
    SourcePlatform.manual => 'Creación manual',
  };

  String get shortLabel => switch (this) {
    SourcePlatform.api => 'ChefLab',
    SourcePlatform.youtube => 'YouTube',
    SourcePlatform.tiktok => 'TikTok',
    SourcePlatform.instagram => 'Instagram',
    SourcePlatform.facebook => 'Facebook',
    SourcePlatform.web => 'Web',
    SourcePlatform.manual => 'Manual',
  };

  IconData get icon => switch (this) {
    SourcePlatform.api => Icons.auto_awesome_outlined,
    SourcePlatform.youtube => Icons.play_circle_outline,
    SourcePlatform.tiktok => Icons.music_note_outlined,
    SourcePlatform.instagram => Icons.photo_camera_outlined,
    SourcePlatform.facebook => Icons.public_outlined,
    SourcePlatform.web => Icons.language_rounded,
    SourcePlatform.manual => Icons.edit_note_outlined,
  };

  Color get accentColor => switch (this) {
    SourcePlatform.api => const Color(0xFFC85A28),
    SourcePlatform.youtube => const Color(0xFFD93025),
    SourcePlatform.tiktok => const Color(0xFF1F2421),
    SourcePlatform.instagram => const Color(0xFFC13584),
    SourcePlatform.facebook => const Color(0xFF1877F2),
    SourcePlatform.web => const Color(0xFF0B6E7D),
    SourcePlatform.manual => const Color(0xFF4F7552),
  };

  /// Detects a supported video platform or public web/blog URL using safe URI parsing.
  static SourcePlatform? detectFromUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return null;

    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.userInfo.isNotEmpty ||
        trimmed.contains('@')) {
      return null;
    }

    final host = uri.host.trim().toLowerCase();
    if (host.isEmpty ||
        host == 'localhost' ||
        host.endsWith('.local') ||
        !host.contains('.')) {
      return null;
    }

    if (host == 'youtube.com' ||
        host.endsWith('.youtube.com') ||
        host == 'youtu.be' ||
        host.endsWith('.youtu.be')) {
      return SourcePlatform.youtube;
    }
    if (host == 'instagram.com' ||
        host.endsWith('.instagram.com') ||
        host == 'instagr.am' ||
        host.endsWith('.instagr.am')) {
      return SourcePlatform.instagram;
    }
    if (host == 'tiktok.com' || host.endsWith('.tiktok.com')) {
      return SourcePlatform.tiktok;
    }
    if (host == 'facebook.com' ||
        host.endsWith('.facebook.com') ||
        host == 'fb.watch' ||
        host.endsWith('.fb.watch')) {
      return SourcePlatform.facebook;
    }
    return SourcePlatform.web;
  }
}
