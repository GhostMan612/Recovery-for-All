// test/d0_moderator_claim_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/core/privacy/privacy_capability.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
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

  group('moderatePostStatus (M20)', () {
    late RecoveryDatabase db;
    late CommunityFeedService feed;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      PrivacyCapabilityService.resetForTesting();
      CommunityFeedService.resetTestingOverrides();
      db = RecoveryDatabase.forTesting(
          NativeDatabase.memory() as QueryExecutor);
      feed = CommunityFeedService(db);
    });

    tearDown(() async {
      feed.dispose();
      await db.close();
      CommunityFeedService.resetTestingOverrides();
      PrivacyCapabilityService.resetForTesting();
      CommunityFeedService.claimResolverForTesting = null;
    });

    Future<String> seedPost() async {
      await feed.compose(authorAlias: 'A', body: 'share for moderation');
      return (await db.watchVisibleFeed().first).single.id;
    }

    Future<void> grantModeratorRemote() async {
      await PrivacyCapabilityService.setConsent(
        PrivacyCapability.cloudSync,
        ConsentState.granted,
      );
      CommunityFeedService.authCheckerForTesting = () async => true;
      CommunityFeedService.authUidForTesting = 'mod-uid-1';
      CommunityFeedService.claimResolverForTesting = () async =>
          <String, dynamic>{'moderator': true};
    }

    test('non-moderator: local status applied, no remote write attempted',
        () async {
      final postId = await seedPost();
      var remoteCalls = 0;
      CommunityFeedService.remoteModeratorForTesting = (
        _,
        {required String status,
        required String moderatedBy,
        required int moderatedAt}) async {
        remoteCalls++;
        return true;
      };
      CommunityFeedService.claimResolverForTesting = () async =>
          <String, dynamic>{'moderator': false};

      await feed.moderatePostStatus(postId, 'hidden');

      // Hidden posts leave the visible feed; the queue only lists
      // pending/flagged posts, so the visible feed is the local assertion.
      expect(await db.watchVisibleFeed().first, isEmpty);
      expect(remoteCalls, 0);
    });

    test('moderator: remote write carries status/moderatedAt/moderatedBy',
        () async {
      final postId = await seedPost();
      await grantModeratorRemote();
      String? seenPostId;
      String? seenStatus;
      String? seenModeratedBy;
      int? seenModeratedAt;
      CommunityFeedService.remoteModeratorForTesting = (
        id, {
        required String status,
        required String moderatedBy,
        required int moderatedAt,
      }) async {
        seenPostId = id;
        seenStatus = status;
        seenModeratedBy = moderatedBy;
        seenModeratedAt = moderatedAt;
        return true;
      };

      await feed.moderatePostStatus(postId, 'hidden');

      expect(await db.watchVisibleFeed().first, isEmpty);
      expect(seenPostId, postId);
      expect(seenStatus, 'hidden');
      expect(seenModeratedBy, 'mod-uid-1');
      expect(seenModeratedAt, isA<int>());
      expect(seenModeratedAt, greaterThan(0));
    });

    test('moderator remote failure keeps local status and never throws',
        () async {
      final postId = await seedPost();
      await grantModeratorRemote();
      CommunityFeedService.remoteModeratorForTesting = (
        _, {
        required String status,
        required String moderatedBy,
        required int moderatedAt,
      }) async {
        throw StateError('firestore denied');
      };

      await feed.moderatePostStatus(postId, 'hidden');

      expect(await db.watchVisibleFeed().first, isEmpty);
    });

    test('approve()/hide() delegate to the remote write', () async {
      final postId = await seedPost();
      await grantModeratorRemote();
      final seenStatuses = <String>[];
      CommunityFeedService.remoteModeratorForTesting = (
        _, {
        required String status,
        required String moderatedBy,
        required int moderatedAt,
      }) async {
        seenStatuses.add(status);
        return true;
      };

      await feed.hide(postId);
      await feed.approve(postId);

      expect(seenStatuses, ['hidden', 'visible']);
      expect((await db.watchVisibleFeed().first).single.status, 'visible');
    });

    test('invalid status throws before any local write', () async {
      final postId = await seedPost();
      await grantModeratorRemote();
      var remoteCalls = 0;
      CommunityFeedService.remoteModeratorForTesting = (
        _, {
        required String status,
        required String moderatedBy,
        required int moderatedAt,
      }) async {
        remoteCalls++;
        return true;
      };

      await expectLater(
        feed.moderatePostStatus(postId, 'deleted'),
        throwsArgumentError,
      );

      expect((await db.watchVisibleFeed().first).single.status, 'visible');
      expect(remoteCalls, 0);
    });
  });
}
