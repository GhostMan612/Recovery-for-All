// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// test/map_pin_legend_test.dart
//
// U12: the map-pin legend shows one row per pin type the map renders, with
// swatches that match the real pin fills. The legend is a standalone
// widget ([MapPinLegend]), so it is tested on its own — no map, no tiles,
// no location — while `meeting_map_denied_forever_test.dart` covers the
// screen that hosts it.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/core/theme/app_colors.dart';
import 'package:recovery_for_all/screens/meeting_map_screen.dart';

void main() {
  group('map pin legend (U12)', () {
    Future<void> pumpLegend(WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: MapPinLegend())),
      );
      await tester.pump();
    }

    /// The 20dp pin swatch with a given fill.
    Finder swatch(Color fill) => find.byWidgetPredicate(
      (w) =>
          w is Container &&
          w.decoration is BoxDecoration &&
          (w.decoration as BoxDecoration).shape == BoxShape.circle &&
          (w.decoration as BoxDecoration).color == fill,
    );

    testWidgets('shows one row per pin type the map renders', (tester) async {
      await pumpLegend(tester);
      expect(find.byKey(const Key('map_pin_legend')), findsOneWidget);
      // The four fills from `_pinColor` + the user pin from
      // `_rebuildMarkers` — and nothing else.
      for (final label in const [
        'Live now',
        'Online',
        'Starting soon',
        'Meeting',
        'You',
      ]) {
        expect(
          find.text(label),
          findsOneWidget,
          reason: 'the legend must name every pin the map renders',
        );
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('swatch fills match the pin fills', (tester) async {
      await pumpLegend(tester);
      // Fixed domain tokens: the legend must use the same values the pins
      // do, not a look-alike.
      expect(swatch(AppColors.pinOnline), findsOneWidget);
      expect(swatch(AppColors.pinSoon), findsOneWidget);
      // Scheme roles: live is tertiary, the default meeting pin is primary.
      // The user pin is primary at 0.3 alpha, so the solid primary fill
      // below is the default-meeting row only.
      final scheme = Theme.of(tester.element(find.byType(MapPinLegend)))
          .colorScheme;
      expect(swatch(scheme.tertiary), findsOneWidget);
      expect(swatch(scheme.primary), findsOneWidget);
      expect(
        swatch(scheme.primary.withValues(alpha: 0.3)),
        findsOneWidget,
        reason:
            'the user pin is a translucent fill with a solid border, '
            'not a fifth meeting colour',
      );
      expect(tester.takeException(), isNull);
    });
  });
}
