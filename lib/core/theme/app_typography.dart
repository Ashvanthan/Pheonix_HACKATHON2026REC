import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Type system for SolarNexus.
///
/// Two roles carry the personality. Energy figures are set in a tabular,
/// tightly-tracked treatment so a changing kW reading does not wobble — the
/// numbers are the product, so they get the display treatment. Everything else
/// uses the platform UI face, which keeps Tamil rendering correct on every
/// device without shipping a font that lacks the script.
class AppText {
  const AppText._();

  /// Fallback chain covering Latin and Tamil on all target platforms. Listing
  /// Tamil faces explicitly stops Android from substituting a face with the
  /// wrong weight mid-sentence.
  static const List<String> fallback = [
    'Noto Sans Tamil',
    'Latha',
    'Nirmala UI',
    'Roboto',
    'Segoe UI',
    'sans-serif',
  ];

  /// Hero energy readings. Tabular figures and negative tracking so large
  /// numbers read as one shape.
  static const TextStyle hero = TextStyle(
    fontSize: 56,
    height: 1.0,
    fontWeight: FontWeight.w300,
    letterSpacing: -2.0,
    color: AppColors.textPrimary,
    fontFeatures: [FontFeature.tabularFigures()],
    fontFamilyFallback: fallback,
  );

  /// Secondary metric figures, used in stat tiles.
  static const TextStyle metric = TextStyle(
    fontSize: 26,
    height: 1.1,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.6,
    color: AppColors.textPrimary,
    fontFeatures: [FontFeature.tabularFigures()],
    fontFamilyFallback: fallback,
  );

  static const TextStyle titleLarge = TextStyle(
    fontSize: 24,
    height: 1.25,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.4,
    color: AppColors.textPrimary,
    fontFamilyFallback: fallback,
  );

  static const TextStyle title = TextStyle(
    fontSize: 18,
    height: 1.3,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
    color: AppColors.textPrimary,
    fontFamilyFallback: fallback,
  );

  static const TextStyle body = TextStyle(
    fontSize: 15,
    height: 1.45,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    fontFamilyFallback: fallback,
  );

  static const TextStyle bodyStrong = TextStyle(
    fontSize: 15,
    height: 1.45,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    fontFamilyFallback: fallback,
  );

  static const TextStyle caption = TextStyle(
    fontSize: 13,
    height: 1.35,
    fontWeight: FontWeight.w400,
    color: AppColors.textMuted,
    fontFamilyFallback: fallback,
  );

  /// Small uppercase labels used as section eyebrows and stat-tile captions.
  /// Wide tracking is what makes them read as labels rather than small body.
  static const TextStyle label = TextStyle(
    fontSize: 11,
    height: 1.2,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.1,
    color: AppColors.textMuted,
    fontFamilyFallback: fallback,
  );

  /// Unit suffixes trailing a figure (kW, kWh, ₹).
  static const TextStyle unit = TextStyle(
    fontSize: 15,
    height: 1.2,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
    color: AppColors.textMuted,
    fontFamilyFallback: fallback,
  );

  static const TextStyle button = TextStyle(
    fontSize: 15,
    height: 1.2,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
    fontFamilyFallback: fallback,
  );
}

/// Spacing scale. One source of truth so rhythm stays consistent; values are
/// multiples of 4 with the common gaps named.
class AppSpace {
  const AppSpace._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;

  /// Horizontal page margin on compact widths.
  static const double page = 20;

  /// Widest a single content column is allowed to grow on desktop web, so text
  /// lines stay readable instead of stretching across a monitor.
  static const double maxContentWidth = 1100;
}

/// Corner radii. Panels are gently rounded; the grid motif stays sharp.
class AppRadius {
  const AppRadius._();

  static const Radius smR = Radius.circular(8);
  static const Radius mdR = Radius.circular(14);
  static const Radius lgR = Radius.circular(20);
  static const Radius pillR = Radius.circular(999);

  static const BorderRadius sm = BorderRadius.all(smR);
  static const BorderRadius md = BorderRadius.all(mdR);
  static const BorderRadius lg = BorderRadius.all(lgR);
  static const BorderRadius pill = BorderRadius.all(pillR);
}
