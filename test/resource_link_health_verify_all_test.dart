// test/resource_link_health_verify_all_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Q22 (D-m3): first `verifyAll` tests for `ResourceLinkHealth`.
//
// `checkUrl` already has its own HTTP tests; `verifyAll` — the loop the
// Settings button actually runs — had none. These tests pin:
//   * the busy early-return (a second `verifyAll` while one runs
//     returns (0, 0) instead of interleaving two cache writes), and
//   * the inconclusive-verdict path (an unsafe URL is checked via
//     `checkUrl`, returns null, counts as done but never as broken and
//     never enters the cache as a verdict).
//
// All URLs here are cleartext/unsafe on purpose: `checkUrl` refuses
// them before any request, so no test touches the network.

import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/services/resource_link_health.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('verifyAll counts inconclusive URLs as done, never as broken',
      () async {
    const urls = [
      'http://example.org/a.pdf',
      'http://example.org/b.pdf',
      'file:///etc/passwd',
    ];
    final progress = <(int, int)>[];

    final (checked, broken) = await ResourceLinkHealth.instance.verifyAll(
      urls,
      (done, total) => progress.add((done, total)),
    );

    expect(checked, urls.length);
    expect(broken, 0);
    expect(progress, [
      (1, 3),
      (2, 3),
      (3, 3),
    ]);

    // An inconclusive verdict leaves no cache entry: the link still
    // reports "never checked" rather than a verdict nobody observed.
    for (final url in urls) {
      expect((await ResourceLinkHealth.instance.statusFor(url)).ok, isNull);
    }
  });

  test('a second verifyAll while one runs returns (0, 0)', () async {
    // Twelve URLs keep the first run in flight (~150 ms per URL)
    // long enough for the second call to observe the busy flag.
    final urls = List.generate(12, (i) => 'http://example.org/$i.pdf');
    final first = ResourceLinkHealth.instance.verifyAll(urls, null);

    final second = await ResourceLinkHealth.instance.verifyAll(urls, null);
    expect(second, (0, 0),
        reason: 'busy early-return must not start a second sweep');

    final (checked, broken) = await first;
    expect(checked, urls.length);
    expect(broken, 0);
  });
}
