// test_driver/integration_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================
//
// P19 (X-M19) — driver for the integration-test harness.
//
// `flutter drive` entry point: runs the integration test on the attached
// device and writes the test's `binding.reportData` (the raw VM timeline
// plus the p95 perf report) to `build/integration_response_data.json`.
// Run it with --no-dds — `traceAction` cannot connect to the VM service
// through DDS. See integration_test/README.md.

import 'package:integration_test/integration_test_driver.dart';

Future<void> main() => integrationDriver();
