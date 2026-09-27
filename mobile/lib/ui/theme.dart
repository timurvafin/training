// Design tokens (mobile/docs/design/tokens.md). Widgets use these, never raw hex.

import 'package:flutter/cupertino.dart';

typedef _C = CupertinoDynamicColor;

/// §1 colors, light/dark. Resolve with `CupertinoDynamicColor.resolve(AppColors.x, context)`.
abstract final class AppColors {
  static const background = _C.withBrightness(color: Color(0xFFF2F2F7), darkColor: Color(0xFF000000));
  static const surface = _C.withBrightness(color: Color(0xFFFFFFFF), darkColor: Color(0xFF1C1C1E));
  static const surfaceElevated = _C.withBrightness(color: Color(0xFFFFFFFF), darkColor: Color(0xFF2C2C2E));

  /// §6 bar material (dock, sticky header): elevated at 85% over a blur.
  static const bar = _C.withBrightness(color: Color(0xD9FFFFFF), darkColor: Color(0xD92C2C2E));
  static const fill = _C.withBrightness(color: Color(0xFFF2F2F7), darkColor: Color(0xFF2C2C2E));

  /// Timer dock buttons: on the dark dock (`#2C2C2E`) [fill] would merge with it; light = [fill].
  static const dockButton = _C.withBrightness(color: Color(0xFFF2F2F7), darkColor: Color(0xFF3A3A3C));

  static const label = _C.withBrightness(color: Color(0xFF000000), darkColor: Color(0xFFFFFFFF));
  // Opaque on purpose: the system translucent labels fall below 4.5:1.
  static const secondaryLabel = _C.withBrightness(color: Color(0xFF55555A), darkColor: Color(0xFFAEAEB2));
  static const tertiaryLabel = _C.withBrightness(color: Color(0xFF6C6C70), darkColor: Color(0xFF98989F));
  static const separator = CupertinoColors.opaqueSeparator;
  static const controlBorder = _C.withBrightness(color: Color(0xFF8E8E93), darkColor: Color(0xFF7C7C80));

  static const accent = _C.withBrightness(color: Color(0xFF0058D0), darkColor: Color(0xFF4DA3FF));

  /// Text/icons on accent, success and danger fills.
  static const onAccent = _C.withBrightness(color: Color(0xFFFFFFFF), darkColor: Color(0xFF000000));
  static const success = _C.withBrightness(color: Color(0xFF1E7D34), darkColor: Color(0xFF34D05A));
  /// Background of the «3 из 3 ✓» chip (rows are no longer tinted when done).
  static const doneBackground = _C.withBrightness(color: Color(0xFFEAF6EC), darkColor: Color(0xFF0F2A16));

  /// Next pending set: this tint plus a 4pt [accent] bar and a bold number (tint alone is ~1.1:1).
  static const focusNext = _C.withBrightness(color: Color(0xFFE8F0FC), darkColor: Color(0xFF10233F));

  /// Selected day segment: a raised «thumb» on the [fill] track, as `UISegmentedControl` (review 2026-09-27).
  static const segmentThumb = _C.withBrightness(color: Color(0xFFFFFFFF), darkColor: Color(0xFF636366));

  /// Over-rest text and warnings; [overrestBar] for the progress bar.
  static const warning = _C.withBrightness(color: Color(0xFF8A5A00), darkColor: Color(0xFFFFC53D));
  static const overrestBar = _C.withBrightness(color: Color(0xFFB87A00), darkColor: Color(0xFFFFC53D));
  static const danger = _C.withBrightness(color: Color(0xFFC8001A), darkColor: Color(0xFFFF6B6B));
  static const warmup = _C.withBrightness(color: Color(0xFFB83A00), darkColor: Color(0xFFFF8F4D));
  static const scrim = _C.withBrightness(color: Color(0x66000000), darkColor: Color(0x99000000));

  /// `disabled` = label × 30%, always paired with a lock icon.
  static const disabledOpacity = 0.3;
}

/// §2 iOS text styles at the default Dynamic Type size; `Text` scales them by `MediaQuery.textScalerOf`.
abstract final class AppText {
  static const _text = 'CupertinoSystemText';
  static const _display = 'CupertinoSystemDisplay';
  static const _tabular = [FontFeature.tabularFigures()];

  static const largeTitle = TextStyle(fontFamily: _display, fontSize: 34, fontWeight: FontWeight.w400);
  static const title2 = TextStyle(fontFamily: _display, fontSize: 22, fontWeight: FontWeight.w700);
  static const title3 = TextStyle(fontFamily: _display, fontSize: 20, fontWeight: FontWeight.w600);
  static const headline = TextStyle(fontFamily: _text, fontSize: 17, fontWeight: FontWeight.w600);
  static const body = TextStyle(fontFamily: _text, fontSize: 17, fontWeight: FontWeight.w400);
  static const callout = TextStyle(fontFamily: _text, fontSize: 16, fontWeight: FontWeight.w400);
  static const subheadline = TextStyle(fontFamily: _text, fontSize: 15, fontWeight: FontWeight.w400);
  static const footnote = TextStyle(fontFamily: _text, fontSize: 13, fontWeight: FontWeight.w400);
  static const caption1 = TextStyle(fontFamily: _text, fontSize: 12, fontWeight: FontWeight.w400);
  static const caption2 = TextStyle(fontFamily: _text, fontSize: 11, fontWeight: FontWeight.w400);

  /// Rest timer digits in the dock.
  static const timerDisplay =
      TextStyle(fontFamily: _display, fontSize: 48, fontWeight: FontWeight.w600, fontFeatures: _tabular);

  /// Reps and weight in a set row.
  static const setValue = TextStyle(fontFamily: _display, fontSize: 20, fontWeight: FontWeight.w600, fontFeatures: _tabular);

  /// Any style showing numbers (RPE, counters, `+M:SS`, HR): digits do not jump.
  static TextStyle numeric(TextStyle s) => s.copyWith(fontFeatures: _tabular);

  /// The dock caps Dynamic Type at 1.6×, otherwise it covers half the screen on AX sizes.
  /// Wrap the dock in `MediaQuery(data: …copyWith(textScaler: AppText.dockScaler(context)))`.
  static TextScaler dockScaler(BuildContext context) => MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.6);
}

/// §3 spacing, 4pt grid.
abstract final class AppSpace {
  static const s1 = 4.0;
  static const s2 = 8.0;
  static const s3 = 12.0;
  static const s4 = 16.0; // screen gutter, card padding
  static const s5 = 20.0;
  static const s6 = 24.0;
  static const s8 = 32.0;
}

/// §4 continuous corners: use with `RoundedSuperellipseBorder`.
abstract final class AppRadius {
  static const small = 8.0;
  static const medium = 12.0;
  static const large = 16.0;
  static const full = 999.0;
}

/// §5 touch targets and icon sizes.
abstract final class AppTouch {
  static const min = 44.0;
  static const primary = 52.0;
  static const dock = 56.0;
  static const gap = 8.0;
  static const iconSm = 17.0;
  static const iconMd = 22.0;
  static const iconLg = 28.0;
}

/// One theme for both appearances: dynamic colors resolve by the platform brightness.
const appTheme = CupertinoThemeData(
  primaryColor: AppColors.accent,
  primaryContrastingColor: AppColors.onAccent,
  scaffoldBackgroundColor: AppColors.background,
  barBackgroundColor: AppColors.bar,
  textTheme: CupertinoTextThemeData(
    primaryColor: AppColors.accent,
    textStyle: TextStyle(
      inherit: false,
      fontFamily: 'CupertinoSystemText',
      fontSize: 17,
      letterSpacing: -0.41,
      color: AppColors.label,
      decoration: TextDecoration.none,
    ),
  ),
);
