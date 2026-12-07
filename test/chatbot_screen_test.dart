// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// test/chatbot_screen_test.dart
//
// Q2 / B-M3 — first dedicated ChatbotScreen test: the model → intent →
// action path end to end. A walk message sent on the screen must come
// back as the walk reply with its native action card ("Movement" /
// "Log a walk", CoachActionType.suggestWalk).
//
// Which layer classifies the message depends on whether the committed
// TFLite asset loads on this host: when it loads, the screen's
// `CoachTfliteIntentService.classify` call returns the model's walk
// intent and the reply comes from the model path; when it does not load,
// the screen falls back to the keyword classifier and the same reply
// arrives by that route. The test asserts the model classification
// first when the model is available — so a green run on a host where
// the model loads proves the model path, not just the fallback — and
// still asserts the end-to-end reply on a host where it does not.

import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/screens/chatbot_screen.dart';
import 'package:recovery_for_all/services/coach_tflite_intent_service.dart';
import 'package:recovery_for_all/services/recovery_coach_service.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';
import 'package:recovery_for_all/widgets/coach_prompt_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;

  setUp(() async {
    // Dismiss the one-time GGUF download prompt: with it showing, the
    // screen replaces the message input row with the download card and
    // there is no TextField to type into.
    SharedPreferences.setMockInitialValues({
      'gguf_download_dismissed_v1': true,
    });
    FlutterSecureStoragePlatform.instance = TestFlutterSecureStoragePlatform({});
    const storage = FlutterSecureStorage();
    await storage.write(
        key: 'journal_master_key_v1',
        value: base64Encode(
            Uint8List.fromList(List<int>.generate(32, (i) => i * 2 + 1))));
    db = RecoveryDatabase.forTesting(NativeDatabase.memory());
    RecoveryPetService.bindDatabase(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> pumpUntil(
    WidgetTester tester,
    bool Function() condition, {
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 100));
      if (condition()) return;
    }
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('walk message flows model → intent → suggestWalk action card',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    const walkText = "let's go for a walk outside";

    // The model leg, when the asset loads on this host: the same
    // classify() call the screen makes must return walk from the model.
    // (When the asset does not load, the screen falls back to keywords
    // and the reply below still arrives — the model leg is then
    // unproven on this host, and the model-accuracy test in
    // intent_goldens_test.dart says so with a skip.)
    await CoachTfliteIntentService.loadModel();
    if (CoachTfliteIntentService.isAvailable) {
      expect(await CoachTfliteIntentService.classify(walkText),
          CoachIntent.walk,
          reason: 'model must map the walk message to walk for the '
              'screen path to be model-driven');
    }

    await tester.pumpWidget(MaterialApp(home: ChatbotScreen(database: db)));
    await tester.pump(const Duration(milliseconds: 100));

    final inputField = find.byType(TextField);
    expect(inputField, findsOneWidget);
    await tester.enterText(inputField, walkText);
    await tester.pump(const Duration(milliseconds: 50));

    await tester.tap(find.byTooltip('Send message'));

    // The bot reply carries the walk prompt card: title "Movement" with
    // the "Log a walk" option (CoachActionType.suggestWalk). "Log a walk"
    // is also a quick-prompt chip at the top of the screen, so the card
    // option is scoped to the CoachPromptCard.
    final cardAction = find.descendant(
      of: find.byType(CoachPromptCard),
      matching: find.text('Log a walk'),
    );
    await pumpUntil(tester, () => cardAction.evaluate().isNotEmpty);
    expect(cardAction, findsOneWidget);
    expect(find.text('Movement'), findsOneWidget);
    expect(find.textContaining('Movement counts'), findsOneWidget);
    // The user's own message is echoed in the transcript.
    expect(find.text(walkText), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
