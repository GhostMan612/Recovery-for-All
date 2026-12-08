// test/sobriety_counter_clock_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Q14 (QA-A5): the sobriety counter reads the injected clock, so elapsed
// time and milestone chips are deterministic at midnight, on leap day,
// and at the `inDays` boundary. No wall-clock `DateTime.now()` is left in
// the screen — every assertion below would be flaky against the real
// clock at the boundary it names.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/screens/sobriety_counter_screen.dart';
import 'prefs_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;

  setUp(() async {
    setMockPrefsValues({});
    db = RecoveryDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> seedCounter(DateTime start) async {
    await db.addCounter(Counter(
      id: 'c1',
      label: 'Alcohol',
      startDateTime: start.millisecondsSinceEpoch,
      isActive: true,
      dailyCost: 0,
    ));
  }

  /// Bounded pumps only: the screen ticks every second, so
  /// `pumpAndSettle` never settles (theme_matrix_test pattern).
  Future<void> pumpCounter(WidgetTester tester, DateTime fixed) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SobrietyCounterScreen(database: db, clock: () => fixed),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Unmount before tearDown closes the DB: the screen holds a Drift
  /// stream subscription whose disposal schedules a zero-duration timer,
  /// and `db.close()` deadlocks until that timer fires (theme_matrix_test).
  Future<void> unmountCounter(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('elapsed time crosses midnight deterministically',
      (tester) async {
    await seedCounter(DateTime.utc(2026, 12, 4, 23, 59, 59));
    await pumpCounter(tester, DateTime.utc(2026, 12, 5, 0, 0, 1));
    expect(find.text('0 days · 0h 00m 02s'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await unmountCounter(tester);
  });

  testWidgets('elapsed time crosses the leap day deterministically',
      (tester) async {
    await seedCounter(DateTime.utc(2024, 2, 28, 23, 59, 0));
    await pumpCounter(tester, DateTime.utc(2024, 2, 29, 0, 1, 0));
    expect(find.text('0 days · 0h 02m 00s'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await unmountCounter(tester);
  });

  testWidgets('a full day across the leap day is exactly 1 day inDays',
      (tester) async {
    await seedCounter(DateTime.utc(2024, 2, 28, 12, 0, 0));
    await pumpCounter(tester, DateTime.utc(2024, 2, 29, 12, 0, 0));
    expect(find.text('1 days · 0h 00m 00s'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await unmountCounter(tester);
  });

  testWidgets('inDays boundary: 24 hours is 1 day, one second less is 0',
      (tester) async {
    await seedCounter(DateTime.utc(2026, 12, 3, 12, 0, 0));
    await pumpCounter(tester, DateTime.utc(2026, 12, 4, 12, 0, 0));
    expect(find.text('1 days · 0h 00m 00s'), findsOneWidget);
    await unmountCounter(tester);

    await db.addCounter(Counter(
      id: 'c2',
      label: 'Nicotine',
      startDateTime: DateTime.utc(2026, 12, 3, 12, 0, 1).millisecondsSinceEpoch,
      isActive: true,
      dailyCost: 0,
    ));
    await pumpCounter(tester, DateTime.utc(2026, 12, 4, 12, 0, 0));
    expect(find.text('0 days · 23h 59m 59s'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await unmountCounter(tester);
  });

  testWidgets('the 24-hour chip is earned at exactly 24 hours',
      (tester) async {
    await seedCounter(DateTime.utc(2026, 12, 3, 12, 0, 0));
    await pumpCounter(tester, DateTime.utc(2026, 12, 4, 12, 0, 0));
    expect(find.text('24 Hours'), findsOneWidget);
    expect(find.byIcon(Icons.verified), findsOneWidget);
    expect(tester.takeException(), isNull);
    await unmountCounter(tester);
  });

  testWidgets('the 24-hour chip is not earned one second early',
      (tester) async {
    await seedCounter(DateTime.utc(2026, 12, 3, 12, 0, 1));
    await pumpCounter(tester, DateTime.utc(2026, 12, 4, 12, 0, 0));
    expect(find.text('24 Hours'), findsOneWidget);
    expect(find.byIcon(Icons.verified), findsNothing);
    expect(tester.takeException(), isNull);
    await unmountCounter(tester);
  });
}
