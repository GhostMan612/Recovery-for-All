// test/d0_moderator_claim_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/services/community_feed_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'feed_moderator_v1': true,
    });
  });

  tearDown(() {
    CommunityFeedService.claimResolverForTesting = null;
  });

  test('legacy SharedPreferences moderator flag is ignored', () async {
    CommunityFeedService.claimResolverForTesting = () async => <String, dynamic>{
          'moderator': false
        };
    expect(await CommunityFeedService.isModerator(), isFalse);
  });

  test('server-issued claim grants moderator', () async {
    CommunityFeedService.claimResolverForTesting = () async => <String, dynamic>{
          'moderator': true
        };
    expect(await CommunityFeedService.isModerator(), isTrue);
  });

  test('missing or unreadable claim fails closed', () async {
    CommunityFeedService.claimResolverForTesting = () async => null;
    expect(await CommunityFeedService.isModerator(), isFalse);

    CommunityFeedService.claimResolverForTesting = () async {
      throw StateError('offline');
    };
    expect(await CommunityFeedService.isModerator(), isFalse);
  });
}
