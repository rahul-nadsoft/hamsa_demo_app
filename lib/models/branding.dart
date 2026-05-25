import 'package:flutter/material.dart';

/// Branding configuration returned from GET /v2/share-links/{token}.
/// All nullable fields use null to mean "use the client default".
class Branding {
  /// Orb gradient — [gradientStart, gradientEnd] hex strings.
  final List<String>? colors;

  final String? backgroundColor;
  final String? backgroundColorLight;
  final String? backgroundImageUrl;

  final String? accentColor;
  final String? accentColorLight;

  final String? logoUrl;
  final String? ctaText;

  /// 'light' | 'dark' — null defaults to 'dark'.
  final String? theme;
  final bool allowThemeSwitch;
  final bool showAgentName;
  final bool hidePoweredBy;

  /// 'orb' | 'wave' | 'bar' | 'radial' | 'grid' | 'aura' — null defaults to 'orb'.
  final String? visualizerType;
  final String? visualizerColor;
  final int? visualizerBarCount;
  final double? visualizerColorShift;
  final double? visualizerLineWidth;
  final double? visualizerRadius;
  final double? visualizerRadialRadius;

  /// When true the voice agent can call client-side UI tools during the call.
  final bool interactiveAgent;

  /// 'web' | 'kiosk' — null treated as 'web'.
  final String? surfaceType;

  const Branding({
    this.colors,
    this.backgroundColor,
    this.backgroundColorLight,
    this.backgroundImageUrl,
    this.accentColor,
    this.accentColorLight,
    this.logoUrl,
    this.ctaText,
    this.theme,
    this.allowThemeSwitch = false,
    this.showAgentName = false,
    this.hidePoweredBy = false,
    this.visualizerType,
    this.visualizerColor,
    this.visualizerBarCount,
    this.visualizerColorShift,
    this.visualizerLineWidth,
    this.visualizerRadius,
    this.visualizerRadialRadius,
    this.interactiveAgent = false,
    this.surfaceType,
  });

  factory Branding.fromJson(Map<String, dynamic> json) {
    List<String>? colors;
    final rawColors = json['colors'];
    if (rawColors is List && rawColors.length == 2) {
      colors = [rawColors[0] as String, rawColors[1] as String];
    }

    return Branding(
      colors: colors,
      backgroundColor: json['backgroundColor'] as String?,
      backgroundColorLight: json['backgroundColorLight'] as String?,
      backgroundImageUrl: json['backgroundImageUrl'] as String?,
      accentColor: json['accentColor'] as String?,
      accentColorLight: json['accentColorLight'] as String?,
      logoUrl: json['logoUrl'] as String?,
      ctaText: json['ctaText'] as String?,
      theme: json['theme'] as String?,
      allowThemeSwitch: (json['allowThemeSwitch'] as bool?) ?? false,
      showAgentName: (json['showAgentName'] as bool?) ?? false,
      hidePoweredBy: (json['hidePoweredBy'] as bool?) ?? false,
      visualizerType: json['visualizerType'] as String?,
      visualizerColor: json['visualizerColor'] as String?,
      visualizerBarCount: json['visualizerBarCount'] as int?,
      visualizerColorShift: (json['visualizerColorShift'] as num?)?.toDouble(),
      visualizerLineWidth: (json['visualizerLineWidth'] as num?)?.toDouble(),
      visualizerRadius: (json['visualizerRadius'] as num?)?.toDouble(),
      visualizerRadialRadius:
          (json['visualizerRadialRadius'] as num?)?.toDouble(),
      interactiveAgent: (json['interactiveAgent'] as bool?) ?? false,
      surfaceType: json['surfaceType'] as String?,
    );
  }

  // ── Resolved helpers ────────────────────────────────────────────────────────

  /// Resolved orb gradient — falls back to the app default purple/blue.
  List<Color> get resolvedOrbColors {
    if (colors != null && colors!.length == 2) {
      return [_hexToColor(colors![0]), _hexToColor(colors![1])];
    }
    return const [Color(0xFF7B4FFF), Color(0xFF4F8FFF)];
  }

  Color get resolvedAccentColor {
    if (accentColor != null) return _hexToColor(accentColor!);
    return resolvedOrbColors.last;
  }

  bool get isDarkTheme => (theme ?? 'dark') == 'dark';

  static Color _hexToColor(String hex) {
    final cleaned = hex.replaceFirst('#', '');
    final value = int.tryParse(
      cleaned.length == 6 ? 'FF$cleaned' : cleaned,
      radix: 16,
    );
    return Color(value ?? 0xFF7B4FFF);
  }
}
