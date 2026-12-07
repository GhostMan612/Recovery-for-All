// test/themed_background_no_savelayer_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// P3 (X-M3): no Opacity widget (and therefore no saveLayer) on the
// Ken Burns frame or the mood Lottie overlay. Alpha is painted into the
// layer instead — Image.opacity for the backdrop, a Lottie value delegate
// for the mood loop, folded gradient alpha for the celebration flash.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';
import 'package:recovery_for_all/widgets/avatar_visual_layer.dart';
import 'package:recovery_for_all/widgets/themed_background.dart';

void main() {
  group('P3: no app-wide saveLayer', () {
    testWidgets('ThemedBackground paints the backdrop at alpha without '
        'an Opacity widget', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: ThemedBackground(
            child: Text('probe'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // The backdrop Image carries its own opacity (paint-level alpha);
      // no Opacity widget anywhere in this subtree.
      expect(find.byType(Opacity), findsNothing);
      final image = tester.widget<Image>(find.byType(Image).first);
      expect(image.opacity, isNotNull,
          reason: 'the backdrop must carry paint-level alpha, not an '
              'Opacity ancestor');
      expect(
        (image.opacity as AlwaysStoppedAnimation<double>).value,
        closeTo(0.68, 1e-9),
        reason: 'light standard atmosphere artOpacity',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('AvatarVisualLayer mood Lottie carries its 0.9 alpha in '
        'a value delegate, not an Opacity widget', (tester) async {
      final pet = RecoveryPet(
        id: 'probe',
        name: 'Kin',
        energy: 100,
        bond: 10,
        mood: PetMoodX.happy,
        sparks: 0,
        unlockedItems: const [],
        equippedOutfit: '',
        equippedSlots: const {},
        lastFedAt: 0,
        createdAt: 0,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AvatarVisualLayer(
              key: const ValueKey('probe-layer'),
              pet: pet,
              size: 160,
              showAura: false,
              compact: false,
            ),
          ),
        ),
      );
      // Let the async mood-composition load finish (rootBundle in tests).
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      final layer = find.byKey(const ValueKey('probe-layer'));
      expect(
        find.descendant(of: layer, matching: find.byType(Opacity)),
        findsNothing,
        reason: 'the 0.9 mood overlay must not be an Opacity widget',
      );
      final lottieFinder =
          find.descendant(of: layer, matching: find.byType(Lottie));
      expect(lottieFinder, findsOneWidget,
          reason: 'the happy mood loop must still render');
      final lottie = tester.widget<Lottie>(lottieFinder);
      expect(lottie.delegates, isNotNull,
          reason: 'the 0.9 alpha must come from a Lottie value delegate');
      expect(tester.takeException(), isNull);
    });
  });
}
