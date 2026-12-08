// test/keyboard_traversal_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================
//
// RT-B4 / RT-B2: keyboard-only traversal tests.
//
// `test/accessibility_contracts_test.dart` pins the semantics tree, but a
// control can pass every contract in that file and still be unreachable by
// Tab — RT-B2 proved it: a raw GestureDetector has no Focus, so Tab never
// lands on it and Enter/Space never fire it. These tests Tab through each
// primary flow and assert the control both RECEIVES focus and ACTIVATES on
// Enter.
//
// Fail-first proof (recorded 6 Dec 2026, before the P-RT-2 InkWell swap):
// the coping-tools test below Tabbed 15 times on the unmodified screen and
// focus never left the AppBar Back button — no tool was ever reached.
// After P-RT-2 the same tests pass. If a future refactor drops the InkWell
// (or the Focus) these go red again instead of failing silently.

import 'dart:convert';
import 'dart:ui' show Tristate;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:recovery_for_all/core/dashboard_providers.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/screens/coping_tool_screen.dart';
import 'package:recovery_for_all/screens/gratitude_entry_screen.dart';
import 'package:recovery_for_all/services/journal_crypto_service.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';
import 'package:recovery_for_all/widgets/dashboard_sections.dart';
import 'package:recovery_for_all/widgets/native_resources_grid.dart';
import 'prefs_test_helper.dart';

List<SemanticsNode> _allNodes(WidgetTester tester) {
  final out = <SemanticsNode>[];
  void walk(SemanticsNode node) {
    out.add(node);
    node.visitChildren((child) {
      walk(child);
      return true;
    });
  }

  // The root is the per-VIEW pipeline owner's, not the binding root's — see
  // test/accessibility_contracts_test.dart `_allNodes` for why.
  for (final renderView in tester.binding.renderViews) {
    walk(renderView.owner!.semanticsOwner!.rootSemanticsNode!);
  }
  return out;
}

/// Runs [body] with semantics enabled, disposing the handle deterministically.
///
/// The handle must be disposed BEFORE the test ends: `flutter_test` verifies
/// that in `_endOfTestVerifications`, which runs before tearDown callbacks.
Future<void> _withSemantics(
    WidgetTester tester, Future<void> Function() body) async {
  final handle = tester.ensureSemantics();
  try {
    await body();
  } finally {
    handle.dispose();
  }
}

/// Bounded pump loop: pumps until [condition] holds, never `pumpAndSettle`
/// (several of these screens run repeating animations or a 1 Hz ticker).
Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  int maxPumps = 60,
}) async {
  for (var i = 0; i < maxPumps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (condition()) return;
  }
}

/// Tabs forward until the focused semantics node matches [matches], or
/// [maxTabs] Tabs have been sent. Returns true when a match was focused.
///
/// The match runs against the focused node's label AND tooltip: IconButtons
/// announce through the tooltip property (their label is empty), while
/// InkWell controls announce through the merged child text in the label.
/// A raw GestureDetector has no Focus node at all, so it can never match —
/// that is the fail-first direction these tests pin.
Future<bool> _tabUntilFocused(
  WidgetTester tester,
  bool Function(SemanticsNode) matches, {
  int maxTabs = 40,
}) async {
  for (var i = 0; i < maxTabs; i++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final focused = _allNodes(tester)
        .where((n) => n.flagsCollection.isFocused == Tristate.isTrue)
        .toList();
    if (focused.any(matches)) return true;
  }
  return false;
}

Widget _host(Widget child) {
  return MaterialApp(
    home: Scaffold(body: child),
  );
}

/// Mirrors test/accessibility_contracts_test.dart `_pet()`.
RecoveryPet _pet() {
  final now = DateTime.now().millisecondsSinceEpoch;
  return RecoveryPet(
    id: 'p1',
    name: 'Kin',
    energy: 80,
    bond: 20,
    mood: PetMoodX.happy,
    sparks: 10,
    unlockedItems: const ['starter_glow'],
    equippedOutfit: 'starter_glow',
    equippedSlots: const {},
    lastFedAt: now,
    createdAt: now,
    pathLevel: 3,
    pathXp: 145,
  );
}

/// The journal-test preamble: a master key in (mocked) secure storage so
/// the gratitude save path can encrypt, plus the pet service bound to the
/// test database (the save path hatches/reads the pet).
Future<void> _seedJournalKey(RecoveryDatabase db) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  FlutterSecureStoragePlatform.instance = TestFlutterSecureStoragePlatform({});
  setMockPrefsValues({});
  JournalCryptoService.lockSession();
  JournalCryptoService.initLifecycleObserver();
  final masterKey = Uint8List.fromList(List<int>.generate(32, (i) => i * 2 + 1));
  const storage = FlutterSecureStorage();
  await storage.write(
      key: 'journal_master_key_v1', value: base64Encode(masterKey));
  RecoveryPetService.bindDatabase(db);
}

/// Canned dashboard-data notifier: GratitudeEntryScreen is a Consumer
/// widget (T6 invariant-8 routing reads sparks through
/// dashboardDataProvider), so tests must pump it under a ProviderScope.
/// The canned state carries no pet (sparks read as 0) and never opens the
/// live Drift watch stream — same pattern as _StaticDashboardDataNotifier
/// in test/recon2_hygiene_invariants_test.dart.
class _CannedDashboardDataNotifier extends DashboardDataNotifier {
  @override
  DashboardDataState build() => const DashboardDataState(loading: false);

  @override
  Future<void> refreshPet() async {}

  @override
  Future<void> refreshProfile() async {}
}

void main() {
  group('keyboard traversal (RT-B4)', () {
    testWidgets('coping tools: Tab reaches a tool and Enter selects it',
        (tester) async {
      final db = RecoveryDatabase.forTesting(NativeDatabase.memory());
      try {
        await _withSemantics(tester, () async {
          await tester.pumpWidget(
              MaterialApp(home: CopingToolScreen(database: db)));
          await tester.pump(const Duration(milliseconds: 100));

          final reached = await _tabUntilFocused(
              tester, (n) => n.label.contains('5-4-3-2-1 Grounding'));
          expect(reached, isTrue,
              reason: 'Tab must reach the first coping tool; on the '
                  'pre-fix screen focus never left the AppBar Back button');

          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pump(const Duration(milliseconds: 100));
          expect(find.text('Log This Session'), findsOneWidget,
              reason: 'Enter on the focused tool must open its detail view');
        });
      } finally {
        await db.close();
      }
    });

    testWidgets('gratitude moods: Tab reaches a mood chip and Enter picks it',
        (tester) async {
      final db = RecoveryDatabase.forTesting(NativeDatabase.memory());
      await _seedJournalKey(db);
      try {
        await _withSemantics(tester, () async {
          await tester.pumpWidget(ProviderScope(
            overrides: [
              dashboardDataProvider
                  .overrideWith(_CannedDashboardDataNotifier.new),
            ],
            child: MaterialApp(home: GratitudeEntryScreen(database: db)),
          ));
          await tester.pump(const Duration(milliseconds: 100));

          // One field filled so the save path accepts the entry.
          await tester.enterText(
              find.byType(TextField).at(0), 'Morning coffee');

          final reached = await _tabUntilFocused(
              tester, (n) => n.label.contains('Serene'));
          expect(reached, isTrue,
              reason: 'Tab must reach the Serene mood chip');

          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pump(const Duration(milliseconds: 100));

          final saveButton =
              find.widgetWithText(ElevatedButton, 'Save to Private Vault');
          await tester.ensureVisible(saveButton);
          await tester.tap(saveButton);
          await _pumpUntil(tester,
              () => find.textContaining('Gratitude saved').evaluate().isNotEmpty);

          // The saved entry carries the keyboard-picked mood, not the
          // default (3): the chip was really selected, not merely focused.
          final entries = await db.select(db.journalEntries).get();
          expect(entries, hasLength(1));
          expect(entries.first.moodRating, 5,
              reason: 'Serene is rating 5; the default is 3');
        });
      } finally {
        JournalCryptoService.lockSession();
        JournalCryptoService.disposeLifecycleObserver();
        await db.close();
      }
    });

    testWidgets('resource cards: Tab reaches a card and Enter opens it',
        (tester) async {
      var tapped = 0;
      await _withSemantics(tester, () async {
        await tester.pumpWidget(_host(NativeResourcesGrid(
          onResourceTap: () => tapped++,
        )));
        await tester.pump(const Duration(milliseconds: 100));

        final reached = await _tabUntilFocused(
            tester, (n) => n.label.contains('Khunsi Onikan'));
        expect(reached, isTrue,
            reason: 'Tab must reach the first resource card');

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump(const Duration(milliseconds: 100));
        expect(tapped, 1,
            reason: 'Enter on the focused card must fire its open action');
      });
    });

    testWidgets('skill tree: Tab reaches the entry and Enter opens it',
        (tester) async {
      var tapped = 0;
      await _withSemantics(tester, () async {
        await tester.pumpWidget(_host(
          CompanionSection(
            pet: _pet(),
            onTap: () => tapped++,
            onCheckIn: () {},
            onWalk: () {},
            onOpen: () {},
          ),
        ));
        await tester.pump();

        // The outer Semantics label ('Open Skill Tree. ...') lives on the
        // section's OWN node, which never carries focus — the focused node
        // is the outer InkWell's Focus node, whose merged label is the
        // entry's visible text. 'Level 3 • 45/100 XP' is that text: it sits
        // OUTSIDE the pet card, so only the outer entry's node carries it.
        // ('Kin' alone must NOT match: the pet card itself is an InkWell
        // whose merged label also contains the pet name, and Enter on that
        // inner card fires onOpen, not the section's onTap.)
        final reached = await _tabUntilFocused(
            tester, (n) => n.label.contains('Level 3 • 45/100 XP'));
        expect(reached, isTrue,
            reason: 'Tab must reach the skill-tree entry before its nested '
                'check-in/walk buttons');

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump(const Duration(milliseconds: 100));
        expect(tapped, 1,
            reason: 'Enter on the focused entry must fire its open action '
                'exactly once');
      });
    });
  });
}
