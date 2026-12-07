// test/recon2_hygiene_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Recon2 hygiene lane (P21 + P22 + P23 + P25): fail-closed state defaults,
// ORS/Valhalla maneuver mapping, SegmentedButton housing filters, drag-handle
// affordance, and desktop text selection + keyboard shortcuts.
//
// Genesis Header Convention (GHC-001): this file is new in this lane.

import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/data/meeting_directories.dart';
import 'package:recovery_for_all/data/worksheets_registry.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/features/navigator/application/street_route_provider.dart';
import 'package:recovery_for_all/features/navigator/domain/street_route.dart';
import 'package:recovery_for_all/features/quests/data/quest_catalog.dart';
import 'package:recovery_for_all/features/quests/domain/quest_instance.dart';
import 'package:recovery_for_all/features/game/domain/battle_state.dart';
import 'package:recovery_for_all/features/tickets/application/ticket_service.dart';
import 'package:recovery_for_all/features/tickets/domain/ticket_fsm.dart';
import 'package:recovery_for_all/screens/journal_screen.dart';
import 'package:recovery_for_all/screens/meeting_map_screen.dart';
import 'package:recovery_for_all/screens/sober_housing_locator.dart';
import 'package:recovery_for_all/screens/steps_viewer_screen.dart';
import 'package:recovery_for_all/services/journal_crypto_service.dart';
import 'package:recovery_for_all/services/meeting_finder_service.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';
import 'package:recovery_for_all/widgets/sos_hub_sheet.dart';
import 'package:recovery_for_all/widgets/trial_monster_painter.dart';

Future<void> sendCtrlKey(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('P23 fail-closed state defaults', () {
    test('resolveLegacy throws on unknown ids (including legacy walk)', () {
      expect(
        QuestCatalog.resolveLegacy('grounding'),
        QuestCatalog.dailyGrounding,
      );
      expect(
        QuestCatalog.resolveLegacy('meeting'),
        QuestCatalog.prepMeetingSave,
      );
      expect(() => QuestCatalog.resolveLegacy('walk'), throwsFormatException);
      expect(
        () => QuestCatalog.resolveLegacy('no-such-quest'),
        throwsFormatException,
      );
    });

    test('forFellowship throws on unknown fellowship', () {
      expect(MeetingDirectories.forFellowship('LifeRing'), isNotEmpty);
      expect(
        () => MeetingDirectories.forFellowship('No Such Fellowship'),
        throwsArgumentError,
      );
    });

    test('WorksheetsRegistry.byId returns null for unknown ids', () {
      expect(WorksheetsRegistry.byId('cba'), isNotNull);
      expect(WorksheetsRegistry.byId('cba')!.id, 'cba');
      expect(WorksheetsRegistry.byId('no-such-worksheet'), isNull);
    });

    test('PetSpeciesCatalog.byId returns null for unknown ids', () {
      expect(PetSpeciesCatalog.byId('tide_kin'), isNotNull);
      expect(PetSpeciesCatalog.byId('tide_kin')!.id, 'tide_kin');
      expect(PetSpeciesCatalog.byId('no-such-species'), isNull);
    });

    test('BattleState.fromJson throws on corrupt phase/difficulty', () {
      const valid = BattleState(
        sessionId: 's-1',
        seed: 7,
        turnNumber: 1,
        phase: BattlePhase.playerTurn,
        difficulty: BattleDifficulty.standard,
        isQuietMode: false,
        resolve: 10,
        maxResolve: 10,
        focus: 3,
        maxFocus: 5,
        shieldActive: false,
        monster: BattleMonster(
          id: 'test_wraith',
          name: 'Craving Wraith',
          kind: TrialMonsterKind.wraith,
          maxHp: 40,
          currentHp: 40,
          minDamage: 4,
          maxDamage: 8,
          heals: false,
        ),
        battleLog: [],
      );
      final roundTripped = BattleState.fromJson(valid.toJson());
      expect(roundTripped.phase, BattlePhase.playerTurn);

      final corruptPhase = valid.toJson()..['phase'] = 'midnight_snack';
      expect(() => BattleState.fromJson(corruptPhase), throwsFormatException);

      final corruptDifficulty = valid.toJson()..['difficulty'] = 'nightmare';
      expect(
        () => BattleState.fromJson(corruptDifficulty),
        throwsFormatException,
      );
    });

    test(
      'QuestInstance.fromJson throws on corrupt status (incl. deleted paused)',
      () {
        final valid = QuestInstance(
          instanceId: 'q-1',
          definitionId: QuestCatalog.dailyGrounding.id,
          dateBucket: '2026-12-06',
          status: QuestStatus.active,
          currentProgress: 0,
          targetCount: 1,
        );
        expect(
          QuestInstance.fromJson(valid.toJson()).status,
          QuestStatus.active,
        );

        final corrupt = valid.toJson()..['status'] = 'banana';
        expect(() => QuestInstance.fromJson(corrupt), throwsFormatException);

        // QuestStatus.paused was deleted (P23/x-m9): a persisted 'paused' row
        // is corrupt data now, not a state.
        final paused = valid.toJson()..['status'] = 'paused';
        expect(() => QuestInstance.fromJson(paused), throwsFormatException);
      },
    );

    test('TicketService.transition throws on corrupt stored status', () async {
      SharedPreferences.setMockInitialValues({});
      final db = RecoveryDatabase.forTesting(NativeDatabase.memory());
      addTearDown(() async => db.close());
      await db
          .into(db.supportTickets)
          .insert(
            SupportTicketsCompanion.insert(
              id: 't-corrupt',
              category: 'safety',
              status: 'bogus-status',
              createdAtMs: 1,
              updatedAtMs: 1,
            ),
          );
      await expectLater(
        TicketService.transition(
          db: db,
          id: 't-corrupt',
          to: TicketStatus.done,
          nowMs: 2,
        ),
        throwsFormatException,
      );
    });
  });

  group('P23 ORS / Valhalla maneuver mapping', () {
    test('fromValhallaType maps stay/roundabout maneuvers', () {
      expect(
        StreetManeuverType.fromValhallaType(22),
        StreetManeuverType.continueStraight,
      );
      expect(
        StreetManeuverType.fromValhallaType(23),
        StreetManeuverType.keepRight,
      );
      expect(
        StreetManeuverType.fromValhallaType(24),
        StreetManeuverType.keepLeft,
      );
      expect(
        StreetManeuverType.fromValhallaType(25),
        StreetManeuverType.roundaboutEnter,
      );
      expect(
        StreetManeuverType.fromValhallaType(26),
        StreetManeuverType.roundaboutExit,
      );
      expect(StreetManeuverType.fromValhallaType(12), StreetManeuverType.uturn);
      expect(
        StreetManeuverType.fromValhallaType(99),
        StreetManeuverType.continueStraight,
      );
    });

    test(
      'ORS adapter maps roundabout / U-turn / keep maneuvers (ORS types 7/8/9/12/13)',
      () async {
        final geoJson = {
          'type': 'FeatureCollection',
          'features': [
            {
              'type': 'Feature',
              'geometry': {
                'type': 'LineString',
                'coordinates': [
                  [-93.1186, 44.9490],
                  [-93.1255, 44.9515],
                ],
              },
              'properties': {
                'summary': {'distance': 780.0, 'duration': 560.0},
                'segments': [
                  {
                    'steps': [
                      {
                        'instruction': 'Head west on Selby Avenue',
                        'distance': 100.0,
                        'duration': 60.0,
                        'type': 11,
                        'name': 'Selby Avenue',
                      },
                      {
                        'instruction': 'Enter the roundabout',
                        'distance': 50.0,
                        'duration': 30.0,
                        'type': 7,
                        'name': '',
                      },
                      {
                        'instruction': 'Exit the roundabout',
                        'distance': 50.0,
                        'duration': 30.0,
                        'type': 8,
                        'name': '',
                      },
                      {
                        'instruction': 'Make a U-turn',
                        'distance': 20.0,
                        'duration': 15.0,
                        'type': 9,
                        'name': '',
                      },
                      {
                        'instruction': 'Keep left',
                        'distance': 80.0,
                        'duration': 45.0,
                        'type': 12,
                        'name': '',
                      },
                      {
                        'instruction': 'Keep right',
                        'distance': 80.0,
                        'duration': 45.0,
                        'type': 13,
                        'name': '',
                      },
                      {
                        'instruction': 'Arrive at destination',
                        'distance': 0.0,
                        'duration': 0.0,
                        'type': 10,
                        'name': '',
                      },
                    ],
                  },
                ],
              },
            },
          ],
        };
        final mockClient = MockClient((request) async {
          return http.Response(
            jsonEncode(geoJson),
            200,
            headers: {'content-type': 'application/json'},
          );
        });
        final adapter = OpenRouteServiceAdapter(
          apiKey: 'test_token',
          client: mockClient,
        );
        final result = await adapter.calculateRoute(
          originLat: 44.9490,
          originLon: -93.1186,
          destinationLat: 44.9515,
          destinationLon: -93.1255,
          mode: StreetRouteMode.walking,
        );
        expect(result.isSuccess, isTrue);
        final maneuvers = result.route!.maneuvers;
        expect(maneuvers.map((m) => m.type).toList(), [
          StreetManeuverType.depart,
          StreetManeuverType.roundaboutEnter,
          StreetManeuverType.roundaboutExit,
          StreetManeuverType.uturn,
          StreetManeuverType.keepLeft,
          StreetManeuverType.keepRight,
          StreetManeuverType.arrive,
        ]);
      },
    );
  });

  group('P22 housing SegmentedButton + drag handle', () {
    testWidgets('housing filters are SegmentedButtons and filter the list', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: SoberHousingLocatorScreen()),
      );
      await tester.pump();

      // Two filter groups (Demographic + Structure), no DropdownButton left.
      expect(find.byType(SegmentedButton<String>), findsNWidgets(2));
      expect(find.byType(DropdownButton<String>), findsNothing);

      // Oxford House Douglas Street is Men's-only: selecting Women's must
      // remove it from the list.
      expect(find.text('Oxford House Douglas Street'), findsOneWidget);
      final demographic = find.byType(SegmentedButton<String>).first;
      final womens = find.descendant(
        of: demographic,
        matching: find.text("Women's"),
      );
      // The filter groups live in a horizontal scroll view; bring the
      // segment on-screen before tapping it (its center sits past the
      // 800px test viewport otherwise and the tap misses).
      await tester.ensureVisible(womens);
      await tester.pump();
      await tester.tap(womens);
      await tester.pump();
      expect(find.text('Oxford House Douglas Street'), findsNothing);
    });

    testWidgets('bottom sheets carry a drag handle (SosHubSheet)', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      // SosHubSheet loads contacts via SosNotificationService.getStoredSettings,
      // which does three sequential secure-storage reads each bounded by a
      // 5 s timeout. With no platform mock the reads never settle, so the
      // timeout timers are still pending when the test ends (FakeAsync
      // invariant failure). A 6 s pump cannot settle it either: the reads
      // are sequential, so all three timeouts need 15 s of fake time.
      // Install the in-memory mock (same pattern as the P25 group below)
      // so the reads complete immediately and no timer is created.
      FlutterSecureStoragePlatform.instance =
          TestFlutterSecureStoragePlatform({});
      final db = RecoveryDatabase.forTesting(NativeDatabase.memory());
      addTearDown(() async => db.close());
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => SosHubSheet.show(context, database: db),
                child: const Text('Open SOS'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open SOS'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final sheet = tester.widget<BottomSheet>(find.byType(BottomSheet));
      expect(sheet.showDragHandle, isTrue);
    });
  });

  group('P25 desktop text + keyboard', () {
    late RecoveryDatabase db;

    setUp(() async {
      FlutterSecureStoragePlatform.instance = TestFlutterSecureStoragePlatform(
        {},
      );
      SharedPreferences.setMockInitialValues({});
      JournalCryptoService.lockSession();
      db = RecoveryDatabase.forTesting(NativeDatabase.memory());
      RecoveryPetService.bindDatabase(db);
      await JournalCryptoService.setPin('123456');
    });

    tearDown(() async {
      JournalCryptoService.lockSession();
      RecoveryPetService.bindDatabase(null);
      await db.close();
    });

    Future<void> pumpUntil(
      WidgetTester tester,
      bool Function() condition, {
      int maxPumps = 40,
    }) async {
      for (var i = 0; i < maxPumps; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        if (condition()) return;
      }
      expect(condition(), isTrue);
    }

    testWidgets('Ctrl+S saves the journal entry and its text is selectable', (
      tester,
    ) async {
      await tester.pumpWidget(MaterialApp(home: JournalScreen(database: db)));
      await pumpUntil(
        tester,
        () => find.byType(TextField).evaluate().isNotEmpty,
      );

      await tester.enterText(
        find.byType(TextField),
        'One day at a time — testing the shortcut.',
      );
      await sendCtrlKey(tester, LogicalKeyboardKey.keyS);
      await pumpUntil(
        tester,
        () => find
            .textContaining('securely encrypted and saved')
            .evaluate()
            .isNotEmpty,
      );

      final rows = await db.select(db.journalEntries).get();
      expect(rows, hasLength(1));

      // The saved entry renders decrypted inside a SelectionArea.
      await pumpUntil(
        tester,
        () => find.byType(SelectionArea).evaluate().isNotEmpty,
      );
      expect(find.byType(SelectionArea), findsWidgets);

      // Dispose the screen inside the test body so the Drift stream's
      // close timer fires here, not after the test ends (the binding
      // fails the test on timers still pending at teardown).
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('Ctrl+S saves the Steps worksheet', (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: StepsViewerScreen(database: db)),
      );
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.text('Honesty'));
      // The tile expands and _WorksheetFields loads its answers
      // asynchronously; wait for the fields instead of a fixed pump.
      await pumpUntil(
        tester,
        () => find.byType(TextField).evaluate().isNotEmpty,
      );

      // The step prose is selectable…
      expect(find.byType(SelectionArea), findsWidgets);
      // …and the worksheet fields accept an answer.
      final fields = find.byType(TextField);
      expect(fields, findsWidgets);
      await tester.enterText(
        fields.first,
        'My life felt unmanageable at work.',
      );
      await sendCtrlKey(tester, LogicalKeyboardKey.keyS);
      await pumpUntil(
        tester,
        () => find.textContaining('Worksheet encrypted').evaluate().isNotEmpty,
      );
      expect(find.textContaining('Worksheet encrypted'), findsOneWidget);

      // Same dispose guard as the journal test (Drift stream close timer).
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('Ctrl+K opens meeting search', (tester) async {
      final sampleMeeting = RecoveryMeeting(
        id: 'tsml_aa_minnesota:mtg-hygiene',
        name: 'Summit Hill Step Group',
        fellowship: 'AA',
        address: '1000 Summit Ave, Saint Paul, MN',
        type: 'Step Study',
        time: '7:30 PM',
        day: 2,
        minutes: 19 * 60 + 30,
        latitude: 44.9400,
        longitude: -93.1400,
      );
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData.dark(useMaterial3: true),
            home: MeetingMapScreen(initialMeetings: [sampleMeeting]),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Search by name, city, AA, day…'), findsNothing);
      await sendCtrlKey(tester, LogicalKeyboardKey.keyK);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Search by name, city, AA, day…'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
    });
  });
}
