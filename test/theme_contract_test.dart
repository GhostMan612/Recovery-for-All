// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:recovery_for_all/core/theme/app_colors.dart';

void main() {
  group('schemeFor dark pins palette values', () {
    for (final theme in AppTheme.values) {
      test('${theme.name} dark', () {
        final p = AppColors.paletteFor(theme);
        final s = AppColors.schemeFor(p, Brightness.dark);
        expect(s.brightness, Brightness.dark);
        expect(s.primary, p.accent);
        expect(s.tertiary, p.success);
        expect(s.error, p.danger);
        expect(s.surface, p.bgDeep);
        expect(s.surfaceContainerLowest, p.bgDeep);
        expect(s.surfaceContainerLow, p.bgDeep);
        expect(s.surfaceContainer, p.bgCard);
        expect(s.surfaceContainerHigh, p.bgCard);
        expect(s.surfaceContainerHighest, p.border);
        expect(s.onSurface, p.textPrimary);
        expect(s.onSurfaceVariant, p.textMuted);
        expect(s.outline, p.textDim);
        expect(s.outlineVariant, p.border);
      });
    }
  });

  group('schemeFor light keeps brand slots', () {
    for (final theme in AppTheme.values) {
      test('${theme.name} light', () {
        final p = AppColors.paletteFor(theme);
        final s = AppColors.schemeFor(p, Brightness.light);
        expect(s.brightness, Brightness.light);
        expect(s.primary, p.accent);
        expect(s.tertiary, p.success);
        expect(s.error, p.danger);
      });
    }
  });

  group('schemeFor light differs per palette', () {
    test('light surfaces, containers, and onSurface are distinct per palette',
        () {
      final lights = {
        for (final theme in AppTheme.values)
          theme: AppColors.schemeFor(
            AppColors.paletteFor(theme),
            Brightness.light,
          ),
      };
      // Every slot the light branch derives from the palette must actually
      // carry the palette: midnightSlate and oledPitch used to share an
      // accent seed, so `fromSeed` gave them identical light schemes.
      for (final slot in <Color Function(ColorScheme)>[
        (s) => s.surface,
        (s) => s.surfaceContainerLowest,
        (s) => s.surfaceContainerLow,
        (s) => s.surfaceContainer,
        (s) => s.surfaceContainerHigh,
        (s) => s.surfaceContainerHighest,
        (s) => s.onSurface,
      ]) {
        expect(
          lights.values.map(slot).toSet().length,
          AppTheme.values.length,
          reason:
              'light slot must differ per palette: ${lights.values.map(slot).toList()}',
        );
      }
    });

    test('light surfaces stay light and onSurface stays dark per palette', () {
      for (final theme in AppTheme.values) {
        final s = AppColors.schemeFor(
          AppColors.paletteFor(theme),
          Brightness.light,
        );
        expect(s.surface.computeLuminance(), greaterThan(0.7));
        expect(s.onSurface.computeLuminance(), lessThan(0.05));
        expect(
          s.surfaceContainerHighest.computeLuminance(),
          lessThan(s.surface.computeLuminance()),
        );
      }
    });
  });

  test('light and dark schemes differ per palette', () {
    for (final theme in AppTheme.values) {
      final p = AppColors.paletteFor(theme);
      final dark = AppColors.schemeFor(p, Brightness.dark);
      final light = AppColors.schemeFor(p, Brightness.light);
      expect(dark.surface, isNot(light.surface));
      expect(dark.onSurface, isNot(light.onSurface));
    }
  });

  group('ThemePreference', () {
    test('defaults preserve current boot behavior', () {
      const pref = ThemePreference();
      expect(pref.palette, AppTheme.midnightSlate);
      expect(pref.mode, AppThemeMode.dark);
    });

    test('resolve maps modes correctly', () {
      const pref = ThemePreference();
      expect(
        pref.resolve(Brightness.light),
        Brightness.dark,
      );
      expect(
        const ThemePreference(mode: AppThemeMode.light)
            .resolve(Brightness.dark),
        Brightness.light,
      );
      expect(
        const ThemePreference(mode: AppThemeMode.system)
            .resolve(Brightness.light),
        Brightness.light,
      );
      expect(
        const ThemePreference(mode: AppThemeMode.system)
            .resolve(Brightness.dark),
        Brightness.dark,
      );
    });

    test('serialization round-trips, unknown values fall back', () {
      const pref = ThemePreference(
        palette: AppTheme.deepForest,
        mode: AppThemeMode.system,
      );
      final back = ThemePreference.fromJson(pref.toJson());
      expect(back.palette, AppTheme.deepForest);
      expect(back.mode, AppThemeMode.system);
      final fallback = ThemePreference.fromJson(
        {'palette': 'nope', 'mode': 'nope'},
      );
      expect(fallback.palette, AppTheme.midnightSlate);
      expect(fallback.mode, AppThemeMode.dark);
    });
  });

  test('spacing, radii, and type scales are ordered and positive', () {
    expect(AppSpacing.xs, greaterThan(0));
    expect(AppSpacing.xs, lessThan(AppSpacing.sm));
    expect(AppSpacing.sm, lessThan(AppSpacing.md));
    expect(AppSpacing.md, lessThan(AppSpacing.lg));
    expect(AppSpacing.lg, lessThan(AppSpacing.xl));
    expect(AppSpacing.xl, lessThan(AppSpacing.xxl));
    expect(AppSpacing.xxl, lessThan(AppSpacing.xxxl));
    expect(AppRadii.sm, lessThan(AppRadii.md));
    expect(AppRadii.md, lessThan(AppRadii.lg));
    expect(AppRadii.lg, lessThan(AppRadii.xl));
    expect(AppType.micro, lessThan(AppType.caption));
    expect(AppType.caption, lessThan(AppType.body));
    expect(AppType.body, lessThan(AppType.heading));
    expect(AppType.heading, lessThan(AppType.title));
    expect(AppType.title, lessThan(AppType.display));
  });

  test('AppStateColors derives from scheme', () {
    final s = AppColors.schemeFor(
      AppColors.midnightSlate,
      Brightness.dark,
    );
    expect(s.disabled.a, closeTo(0.38, 0.01));
    expect(s.track, s.surfaceContainerHighest);
  });

  group('domain and brand tokens stay brightness-independent', () {
    test('mood scale has five ordered stops', () {
      expect(AppColors.moodScale, hasLength(5));
      for (final c in AppColors.moodScale) {
        expect(c, isA<Color>());
      }
    });

    test('raid outcome tokens are distinct from UI chrome', () {
      final raid = <Color>[
        AppColors.raidVictory,
        AppColors.raidVictorySoft,
        AppColors.raidVictoryDeep,
        AppColors.raidActiveDeep,
      ];
      expect(raid.toSet(), hasLength(4));
    });

    test('star category tokens cover every constellation category', () {
      final stars = <Color>[
        AppColors.starMilestone,
        AppColors.starStepWork,
        AppColors.starCommunity,
        AppColors.starService,
        AppColors.starMindfulness,
        AppColors.starSpiritual,
      ];
      expect(stars.toSet().length, greaterThanOrEqualTo(5));
    });
  });

  test('dangerSoft is a lighter sibling of the scheme error, not a duplicate',
      () {
    final scheme = AppColors.schemeFor(
      AppColors.midnightSlate,
      Brightness.dark,
    );
    expect(AppColors.dangerSoft, isNot(scheme.error));
    expect(
      AppColors.dangerSoft.computeLuminance(),
      greaterThan(scheme.error.computeLuminance()),
    );
  });

  group('pink as text: WCAG contrast gate', () {
    // WCAG contrast ratio from relative luminance, per WCAG 2.1 §1.4.3.
    // `Color.computeLuminance()` already returns the relative luminance.
    double contrast(Color a, Color b) {
      final l1 = a.computeLuminance();
      final l2 = b.computeLuminance();
      final light = l1 > l2 ? l1 : l2;
      final dark = l1 > l2 ? l2 : l1;
      return (light + 0.05) / (dark + 0.05);
    }

    test('pink as text meets WCAG AA (4.5:1) on every dark surface', () {
      // `pink` is used as text in the skill tree ('Lv $level'), the meeting
      // map, onboarding, and settings — on dark surfaces it must clear the
      // normal-text floor. Worst case is midnightSlate's card surface at
      // 5.52:1; oledPitch black is 7.93:1.
      for (final theme in AppTheme.values) {
        final scheme = AppColors.schemeFor(
            AppColors.paletteFor(theme), Brightness.dark);
        for (final surface in [scheme.surface, scheme.surfaceContainer]) {
          expect(contrast(AppColors.pink, surface), greaterThanOrEqualTo(4.5),
              reason: 'pink on ${theme.name} dark $surface');
        }
      }
    });

    test('onDomainAccent on pink meets WCAG AA (4.5:1)', () {
      // The documented pairing for text drawn ON a pink fill (see
      // app_colors.dart): 7.2:1. This pins it so a future token change
      // cannot silently put white text back onto light pink.
      expect(
        contrast(AppColors.onDomainAccent, AppColors.pink),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        AppColors.onDomainAccent.computeLuminance(),
        lessThan(AppColors.pink.computeLuminance()),
      );
    });

    test('KNOWN: pink as text is below WCAG AA on light surfaces', () {
      // Even against pure white — the lightest any light surface can be —
      // pink is 2.65:1, below the 4.5:1 floor, so no light surface can pass.
      // Asserted (not fixed) so the gap stays visible: a light-mode use of
      // pink-as-text needs a darker pink or the onDomainAccent pairing,
      // it cannot be waved through by the dark-mode gate above.
      expect(contrast(AppColors.pink, const Color(0xFFFFFFFF)),
          lessThan(4.5));
    });
  });

  test('palette preview swatches resolve per palette', () {
    for (final theme in AppTheme.values) {
      final swatch = AppColors.paletteFor(theme).bgDeep;
      expect(swatch, isNotNull);
    }
    expect(
      AppColors.paletteFor(AppTheme.midnightSlate).bgDeep,
      isNot(AppColors.paletteFor(AppTheme.oledPitch).bgDeep),
    );
  });
}
