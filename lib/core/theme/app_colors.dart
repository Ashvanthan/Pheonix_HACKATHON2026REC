import 'package:flutter/material.dart';

/// SolarNexus palette.
///
/// The identity comes from the material the product is about: silicon under
/// sun. The ground is an indigo night (a rooftop before dawn), surfaces are the
/// blue-violet of an anti-reflective coating, and energy is amber — the one
/// warm colour, spent only on generation and on the single most important
/// number on any screen.
///
/// Status colours are semantic and fixed: the same amber that means "energy"
/// never doubles as a warning, so a user learns one meaning per colour.
class AppColors {
  const AppColors._();

  // ── Ground and surfaces ────────────────────────────────────────────────
  /// Page background — indigo night, not neutral black.
  static const Color night = Color(0xFF0B1026);

  /// Raised card surface, the blue-violet of a coated PV cell.
  static const Color panel = Color(0xFF141C3A);

  /// A second elevation for nested surfaces (rows inside a card).
  static const Color panelHigh = Color(0xFF1C2650);

  /// Hairline borders and the unlit cells of the panel-grid motif.
  static const Color grid = Color(0xFF2A3566);

  // ── Energy ─────────────────────────────────────────────────────────────
  /// The signature colour. Generation, live output, the hero figure.
  static const Color amber = Color(0xFFFFB627);

  /// Amber's deeper end, for gradient falloff in the panel grid.
  static const Color amberDeep = Color(0xFFE8890B);

  // ── Status ─────────────────────────────────────────────────────────────
  /// `normal`, `verified` — healthy.
  static const Color teal = Color(0xFF2DD4A7);

  /// `warning`, `discrepancy` — needs attention but not urgent.
  static const Color saffron = Color(0xFFFF9F45);

  /// `critical` — act now.
  static const Color coral = Color(0xFFFF6B5B);

  /// `info` — neutral notice.
  static const Color sky = Color(0xFF5AA9FF);

  // ── Text ───────────────────────────────────────────────────────────────
  static const Color textPrimary = Color(0xFFF2F4FF);
  static const Color textSecondary = Color(0xFFA3ACD9);
  static const Color textMuted = Color(0xFF6B76A8);

  /// Text placed on top of amber fills.
  static const Color onAmber = Color(0xFF2B1A00);

  // ── Consumption ────────────────────────────────────────────────────────
  /// Usage lines in the forecast chart — deliberately cool and recessive so
  /// generation stays the figure and consumption stays the ground.
  static const Color consumption = Color(0xFF7C6BFF);

  /// Translucent overlays for scrims and pressed states.
  static const Color scrim = Color(0x99070B1C);
}
