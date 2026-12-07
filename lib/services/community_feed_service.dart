// lib/services/community_feed_service.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart' show OrderingTerm, OrderingMode;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'
    show ValueListenable, ValueNotifier, debugPrint, visibleForTesting, kReleaseMode;
import 'package:flutter/widgets.dart' show WidgetsBinding;

import '../core/privacy/privacy_capability.dart';
import '../database/recovery_database.dart';
import '../features/circle/data/circle_sync_coordinator.dart';
import '../features/circle/domain/circle_event.dart';
import 'safety_guardrail_service.dart';

enum FeedComposeResult {
  publishedLocal,
  publishedRemote,
  publishedRemoteFailed,
  publishedWithSupportLocal,
  publishedWithSupportRemote,
  publishedWithSupportRemoteFailed,
  blockedCrisis;

  static const published = publishedLocal;
  static const publishedWithSupport = publishedWithSupportLocal;

  bool get isCrisis => this == blockedCrisis;
  bool get isRemoteDelivered =>
      this == publishedRemote || this == publishedWithSupportRemote;
  bool get isRemoteFailed =>
      this == publishedRemoteFailed || this == publishedWithSupportRemoteFailed;
  bool get isLocalOnly =>
      this == publishedLocal || this == publishedWithSupportLocal;
  bool get needsSupport =>
      this == publishedWithSupportLocal ||
      this == publishedWithSupportRemote ||
      this == publishedWithSupportRemoteFailed;
}

enum RemoteDeliveryStatus {
  localOnly,
  delivered,
  failed,
}

enum CircleConnectionStatus {
  localOnly,
  connecting,
  connected,
  error,
}

class CommunityFeedService {
  static const int maxPostLength = 480;
  static const String remoteCollectionV2 = 'circle_v2';
  static const String remoteCollectionLegacy = 'community_feeds';
  static const String remoteCollection = remoteCollectionV2;

  @visibleForTesting
  static String? authUidForTesting;

  static String? get _currentAuthUid {
    if (authUidForTesting != null) return authUidForTesting;
    if (Firebase.apps.isEmpty) return null;
    return FirebaseAuth.instance.currentUser?.uid;
  }

  static String generateIntentId() {
    final rnd = Random.secure();
    final bytes = List<int>.generate(16, (_) => rnd.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40; // Version 4
    bytes[8] = (bytes[8] & 0x3f) | 0x80; // Variant RFC 4122
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20, 32)}';
  }

  /// Interim security safeguard (WO-P0-CIRCLE-INTERIM):
  /// Remote mutations (publishing new posts and syncing remote reactions)
  /// are fail-closed and disabled while server-authoritative ownership and deletion controls
  /// (C1-C2) are being established.
  /// Remote feed reading via watchMergedFeed() remains enabled with explicit cloudSync consent.
  static bool get remoteWritesDisabled {
    if (kReleaseMode) return true;
    return !_allowRemoteWritesForTesting;
  }

  static bool _allowRemoteWritesForTesting = false;

  @visibleForTesting
  static set allowRemoteWritesForTesting(bool allow) {
    _allowRemoteWritesForTesting = allow;
  }

  static bool remoteReady = false;

  static bool isRemoteAvailable() =>
      remoteReady &&
      PrivacyCapabilityService.isGrantedSync(PrivacyCapability.cloudSync);

  static final List<void Function()> _revocationCallbacks = [];
  static final List<void Function()> _grantCallbacks = [];

  static void onRevokeCloud() {
    remoteReady = false;
    for (final cb in List.of(_revocationCallbacks)) {
      try {
        cb();
      } catch (_) {}
    }
  }

  static void onGrantCloud() {
    // Session consent only authorizes an attempt. A live authenticated
    // Firestore snapshot, not consent alone, is the proof of connectivity.
    remoteReady = false;
    for (final cb in List.of(_grantCallbacks)) {
      try {
        cb();
      } catch (_) {}
    }
  }

  static const List<String> _supportWords = [
    'relapsed',
    'relapse',
    'slipped',
    'slip up',
    'i drank',
    'i used again',
    'picked up',
    'drinking again',
    'using again',
    'broke my streak',
    'threw away my clean time',
  ];

  static bool _privacyListenerAttached = false;

  @visibleForTesting
  static Future<bool> Function()? authCheckerForTesting;

  @visibleForTesting
  static Stream<List<FeedPost>> Function()? remoteStreamForTesting;

  @visibleForTesting
  static Future<bool> Function(FeedPost post)? remoteWriterForTesting;

  @visibleForTesting
  static Future<bool> Function(String postId, {required String ownerUid})? remoteDeleterForTesting;

  @visibleForTesting
  static Future<bool> Function(String postId, {required String kind, required String actorUid, required bool isAdd})? remoteReactorForTesting;

  @visibleForTesting
  static Future<bool> Function(String postId, {required String reasonCode, required String reporterUid, String? notes})? remoteReporterForTesting;

  @visibleForTesting
  static Future<bool> Function(String postId,
      {required String status,
      required String moderatedBy,
      required int moderatedAt})? remoteModeratorForTesting;

  @visibleForTesting
  static void resetTestingOverrides() {
    authCheckerForTesting = null;
    authUidForTesting = null;
    remoteStreamForTesting = null;
    remoteWriterForTesting = null;
    remoteDeleterForTesting = null;
    remoteReactorForTesting = null;
    remoteReporterForTesting = null;
    remoteModeratorForTesting = null;
    _allowRemoteWritesForTesting = false;
    _privacyListenerAttached = false;
    _revocationCallbacks.clear();
    _grantCallbacks.clear();
    remoteReady = false;
  }

  @visibleForTesting
  static void resetPrivacyListenerForTesting() {
    resetTestingOverrides();
  }

  static void initPrivacyListener() {
    if (_privacyListenerAttached) return;
    _privacyListenerAttached = true;
    PrivacyCapabilityService.onConsentChangedCallbacks.add((cap, state) {
      if (cap == PrivacyCapability.cloudSync) {
        if (state.isGranted) {
          onGrantCloud();
        } else {
          onRevokeCloud();
        }
      }
    });
  }

  final RecoveryDatabase database;
  late final CircleSyncCoordinator outboxCoordinator =
      CircleSyncCoordinator(database: database);
  final ValueNotifier<CircleConnectionStatus> _connectionStatusNotifier =
      ValueNotifier<CircleConnectionStatus>(CircleConnectionStatus.localOnly);
  bool _isDisposed = false;

  ValueListenable<CircleConnectionStatus> get connectionStatus =>
      _connectionStatusNotifier;

  CircleConnectionStatus get currentStatus => _connectionStatusNotifier.value;

  void _setStatus(CircleConnectionStatus status) {
    if (_isDisposed) return;
    if (_connectionStatusNotifier.value == status) return;
    if (WidgetsBinding.instance.buildOwner?.debugBuilding ?? false) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_isDisposed) {
          _connectionStatusNotifier.value = status;
        }
      });
    } else {
      _connectionStatusNotifier.value = status;
    }
  }

  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _connectionStatusNotifier.dispose();
  }

  Future<void>? _initFuture;

  Future<void> ensureInitialized() {
    return _initFuture ??= _initService();
  }

  CommunityFeedService(this.database) {
    initPrivacyListener();
  }

  Future<void> _initService() async {
    try {
      await outboxCoordinator.loadPersistedOutbox();
      if (!remoteWritesDisabled &&
          PrivacyCapabilityService.isGrantedSync(PrivacyCapability.cloudSync) &&
          PrivacyCapabilityService.isGrantedSync(PrivacyCapability.circleShare)) {
        await replayPendingOutbox();
      }
    } catch (e) {
      debugPrint('[circle] initService outbox load error: $e');
    }
  }

  static Future<bool> _ensureAuth() async {
    if (!PrivacyCapabilityService.isGrantedSync(PrivacyCapability.cloudSync)) {
      debugPrint('[circle] Cloud sync not permitted by privacy policy.');
      return false;
    }
    if (authCheckerForTesting != null) {
      try {
        return await authCheckerForTesting!();
      } catch (e) {
        debugPrint('[circle] authCheckerForTesting failed: $e');
        return false;
      }
    }
    try {
      if (Firebase.apps.isEmpty) {
        debugPrint('[circle] Firebase is not initialized.');
        return false;
      }
      final cloudAllowed =
          await PrivacyCapabilityService.isGranted(PrivacyCapability.cloudSync);
      if (!cloudAllowed) {
        debugPrint('[circle] Cloud sync not permitted by privacy policy.');
        return false;
      }
      if (FirebaseAuth.instance.currentUser == null) {
        debugPrint('[circle] Signing in anonymously for feed access...');
        await FirebaseAuth.instance.signInAnonymously();
      }
      return FirebaseAuth.instance.currentUser != null;
    } catch (e) {
      debugPrint('[circle] Anonymous auth failed: $e');
      return false;
    }
  }

  Future<void> retryConnect() async {
    if (!PrivacyCapabilityService.isGrantedSync(PrivacyCapability.cloudSync)) {
      _setStatus(CircleConnectionStatus.localOnly);
      return;
    }
    onGrantCloud();
  }

  Stream<List<FeedPost>> _defaultRemoteStream() {
    if (Firebase.apps.isEmpty) {
      return const Stream<List<FeedPost>>.empty();
    }
    // Stream both v2 and legacy community feeds, merging into unified chronological feed
    final v2Stream = FirebaseFirestore.instance
        .collection(remoteCollectionV2)
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map((snap) => _mapSnapToPosts(snap, isV2: true));

    final legacyStream = FirebaseFirestore.instance
        .collection(remoteCollectionLegacy)
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map((snap) => _mapSnapToPosts(snap, isV2: false));

    late StreamController<List<FeedPost>> controller;
    List<FeedPost> v2Posts = const <FeedPost>[];
    List<FeedPost> legacyPosts = const <FeedPost>[];
    StreamSubscription<List<FeedPost>>? v2Sub;
    StreamSubscription<List<FeedPost>>? legacySub;

    void emitMerged() {
      if (controller.isClosed) return;
      final byId = <String, FeedPost>{};
      for (final p in legacyPosts) {
        byId[p.id] = p;
      }
      for (final p in v2Posts) {
        byId[p.id] = p;
      }
      final sorted = byId.values.toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      controller.add(sorted);
    }

    controller = StreamController<List<FeedPost>>(
      onListen: () {
        v2Sub = v2Stream.listen(
          (posts) {
            v2Posts = posts;
            emitMerged();
          },
          onError: (Object e) {
            debugPrint('[circle] v2 feed error: $e');
          },
        );
        legacySub = legacyStream.listen(
          (posts) {
            legacyPosts = posts;
            emitMerged();
          },
          onError: (Object e) {
            debugPrint('[circle] legacy feed error: $e');
          },
        );
      },
      onCancel: () async {
        await v2Sub?.cancel();
        await legacySub?.cancel();
      },
    );

    return controller.stream;
  }

  static List<FeedPost> _mapSnapToPosts(QuerySnapshot<Map<String, dynamic>> snap, {required bool isV2}) {
    final currentUid = _currentAuthUid;
    return snap.docs.map((doc) {
      final data = doc.data();
      try {
        if (data['status'] != null && data['status'] != 'visible') {
          return null;
        }
        final ownerUid = data['ownerUid'] as String?;
        final isMine = isV2 && currentUid != null && ownerUid == currentUid;

        return FeedPost(
          id: doc.id,
          authorAlias: (data['authorAlias'] ?? 'Anonymous') as String,
          kind: (data['kind'] ?? 'story') as String,
          body: (data['body'] ?? '') as String,
          shapeJson: data['shapeJson'] as String?,
          needsSupport: (data['needsSupport'] ?? false) as bool,
          status: 'visible',
          flagCount: 0,
          strengthCount: (data['strengthCount'] ?? 0) as int,
          proudCount: (data['proudCount'] ?? 0) as int,
          respectCount: (data['respectCount'] ?? 0) as int,
          createdAt: (data['createdAt'] ?? 0) as int,
          isMine: isMine,
        );
      } catch (_) {
        return null;
      }
    }).whereType<FeedPost>().toList();
  }

  Stream<List<FeedPost>> watchMergedFeed() {
    final local = database.watchVisibleFeed();

    List<FeedPost> latestLocal = const <FeedPost>[];
    List<FeedPost> latestRemote = const <FeedPost>[];
    bool hasRemote = false;

    List<FeedPost> merged() {
      final byId = <String, FeedPost>{};
      for (final p in latestRemote) {
        byId[p.id] = p;
      }
      for (final p in latestLocal) {
        byId[p.id] = p;
      }
      return byId.values.toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }

    late StreamController<List<FeedPost>> controller;
    late StreamSubscription<List<FeedPost>> localSub;
    StreamSubscription<List<FeedPost>>? remoteSub;
    var cancelled = false;
    var attachEpoch = 0;

    void cancelRemote() {
      attachEpoch++;
      remoteReady = false;
      remoteSub?.cancel();
      remoteSub = null;
      hasRemote = false;
      latestRemote = const <FeedPost>[];
      _setStatus(CircleConnectionStatus.localOnly);
      if (!controller.isClosed) {
        controller.add(latestLocal);
      }
    }

    Future<void> attachRemote() async {
      if (cancelled) return;
      final int epoch = ++attachEpoch;

      if (!PrivacyCapabilityService.isGrantedSync(PrivacyCapability.cloudSync) ||
          cancelled ||
          epoch != attachEpoch) {
        if (epoch == attachEpoch) cancelRemote();
        return;
      }

      _setStatus(CircleConnectionStatus.connecting);

      final authed = await _ensureAuth();
      if (cancelled || epoch != attachEpoch) return;
      if (!authed) {
        _setStatus(CircleConnectionStatus.error);
        return;
      }

      if (!PrivacyCapabilityService.isGrantedSync(PrivacyCapability.cloudSync) ||
          cancelled ||
          epoch != attachEpoch) {
        if (epoch == attachEpoch) cancelRemote();
        return;
      }

      await remoteSub?.cancel();
      if (cancelled || epoch != attachEpoch) return;

      try {
        final stream = remoteStreamForTesting != null
            ? remoteStreamForTesting!()
            : _defaultRemoteStream();

        remoteSub = stream.listen(
          (list) {
            if (cancelled || epoch != attachEpoch) return;
            if (!PrivacyCapabilityService.isGrantedSync(
                PrivacyCapability.cloudSync)) {
              cancelRemote();
              return;
            }
            latestRemote = list;
            hasRemote = true;
            remoteReady = true;
            _setStatus(CircleConnectionStatus.connected);
            if (!controller.isClosed) {
              controller.add(merged());
            }
            if (!remoteWritesDisabled &&
                PrivacyCapabilityService.isGrantedSync(PrivacyCapability.circleShare)) {
              replayPendingOutbox();
            }
          },
          onError: (Object error) {
            debugPrint('[circle] Remote stream error: $error');
            if (epoch == attachEpoch) {
              remoteReady = false;
              _setStatus(CircleConnectionStatus.error);
            }
            if (!controller.isClosed) {
              controller.add(latestLocal);
            }
          },
          cancelOnError: false,
        );
      } catch (e) {
        debugPrint('[circle] Remote stream setup threw: $e');
        if (epoch == attachEpoch) {
          remoteReady = false;
          _setStatus(CircleConnectionStatus.error);
        }
        if (!controller.isClosed) {
          controller.add(latestLocal);
        }
      }
    }

    controller = StreamController<List<FeedPost>>(
      onListen: () {
        localSub = local.listen(
          (list) {
            latestLocal = list;
            if (!controller.isClosed) {
              controller.add(hasRemote ? merged() : list);
            }
          },
          onError: (Object _) {
            if (!controller.isClosed) controller.add(latestLocal);
          },
        );

        _revocationCallbacks.add(cancelRemote);
        _grantCallbacks.add(attachRemote);

        if (PrivacyCapabilityService.isGrantedSync(PrivacyCapability.cloudSync)) {
          attachRemote();
        } else {
          _setStatus(CircleConnectionStatus.localOnly);
        }
      },
      onPause: () {
        localSub.pause();
        remoteSub?.pause();
      },
      onResume: () {
        localSub.resume();
        remoteSub?.resume();
      },
      onCancel: () async {
        cancelled = true;
        remoteReady = false;
        _revocationCallbacks.remove(cancelRemote);
        _grantCallbacks.remove(attachRemote);
        await localSub.cancel();
        await remoteSub?.cancel();
      },
    );

    return controller.stream;
  }

  Future<RemoteDeliveryStatus> _mirrorToRemote(FeedPost post, {required String ownerUid}) async {
    if (remoteWritesDisabled) {
      debugPrint('[circle] Interim mode: remote write skipped (post stays local)');
      return RemoteDeliveryStatus.localOnly;
    }

    final shareAllowed =
        await PrivacyCapabilityService.isGranted(PrivacyCapability.circleShare);
    if (!shareAllowed) {
      debugPrint('[circle] Circle sharing not permitted by privacy policy (post stays local)');
      return RemoteDeliveryStatus.localOnly;
    }

    final cloudAllowed =
        await PrivacyCapabilityService.isGranted(PrivacyCapability.cloudSync);
    if (!cloudAllowed) {
      debugPrint('[circle] Cloud sync not permitted by privacy policy (post stays local)');
      return RemoteDeliveryStatus.localOnly;
    }

    final authed = await _ensureAuth();
    if (!authed) {
      debugPrint('[circle] Firestore write skipped: Not authenticated');
      return RemoteDeliveryStatus.failed;
    }

    // Revalidate session authorization after asynchronous authentication and
    // immediately before initiating a remote write. A revocation during authentication
    // must prevent a new Firestore write.
    if (!PrivacyCapabilityService.isGrantedSync(PrivacyCapability.cloudSync) ||
        !PrivacyCapabilityService.isGrantedSync(PrivacyCapability.circleShare)) {
      debugPrint(
          '[circle] Privacy authorization revoked during authentication (post stays local)');
      return RemoteDeliveryStatus.localOnly;
    }

    if (remoteWriterForTesting != null) {
      try {
        final ok = await remoteWriterForTesting!(post);
        if (ok) {
          final receipt = CircleServerAckReceipt(
            outboxId: post.id,
            serverToken: 'ack_${post.id}_${DateTime.now().millisecondsSinceEpoch}',
            serverTimestampUtcMs: DateTime.now().toUtc().millisecondsSinceEpoch,
          );
          await outboxCoordinator.confirmServerAck(outboxId: post.id, receipt: receipt);
          return RemoteDeliveryStatus.delivered;
        }
        return RemoteDeliveryStatus.failed;
      } catch (e) {
        debugPrint('[circle] remoteWriterForTesting threw: $e');
        return RemoteDeliveryStatus.failed;
      }
    }

    try {
      if (Firebase.apps.isEmpty) {
        debugPrint('[circle] Firebase is not initialized.');
        return RemoteDeliveryStatus.failed;
      }
      final payload = {
        'ownerUid': ownerUid,
        'authorAlias': post.authorAlias,
        'kind': post.kind,
        'body': post.body,
        if (post.shapeJson != null) 'shapeJson': post.shapeJson,
        'needsSupport': post.needsSupport,
        'status': post.status,
        'createdAt': post.createdAt,
      };

      await FirebaseFirestore.instance
          .collection(remoteCollectionV2)
          .doc(post.id)
          .set(payload);

      final receipt = CircleServerAckReceipt(
        outboxId: post.id,
        serverToken: 'firestore_v2_${post.id}_${DateTime.now().millisecondsSinceEpoch}',
        serverTimestampUtcMs: DateTime.now().toUtc().millisecondsSinceEpoch,
      );
      await outboxCoordinator.confirmServerAck(outboxId: post.id, receipt: receipt);

      debugPrint('[circle] mirrored to Firestore v2 successfully: ${post.id}');
      return RemoteDeliveryStatus.delivered;
    } catch (e) {
      debugPrint('[circle] mirror to Firestore v2 FAILED (post stays local): $e');
      return RemoteDeliveryStatus.failed;
    }
  }

  @visibleForTesting
  static Future<Map<String, dynamic>?> Function()? claimResolverForTesting;

  /// D0-03: moderator authority is a server-issued ID-token custom claim.
  /// No SharedPreferences key or client-written document field can grant it.
  static Future<bool> isModerator() async {
    try {
      final claims = claimResolverForTesting != null
          ? await claimResolverForTesting!()
          : (Firebase.apps.isNotEmpty && FirebaseAuth.instance.currentUser != null)
              ? (await FirebaseAuth.instance.currentUser!.getIdTokenResult(true)).claims
              : null;
      return claims?['moderator'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<FeedComposeResult> compose({
    required String authorAlias,
    required String body,
    String kind = 'story',
    String? shapeJson,
    DateTime? at,
    String? ownerUid,
    String? intentId,
  }) async {
    final text = body.trim();
    if (text.isEmpty) {
      throw ArgumentError('Feed posts cannot be empty.');
    }

    final assessment = SafetyGuardrailService.assessInput(text);
    if (assessment.isCrisisTriggered) {
      return FeedComposeResult.blockedCrisis;
    }

    final lower = text.toLowerCase();
    final needsSupport = _supportWords.any((w) => lower.contains(w));

    final bool canRemotelyPublish = !remoteWritesDisabled &&
        PrivacyCapabilityService.isGrantedSync(PrivacyCapability.cloudSync) &&
        PrivacyCapabilityService.isGrantedSync(PrivacyCapability.circleShare);

    // Ensure authenticated, stable Firebase UID before constructing remotely publishable post
    String? effectiveOwnerUid = ownerUid ?? _currentAuthUid;
    if (effectiveOwnerUid == null && canRemotelyPublish) {
      final authed = await _ensureAuth();
      if (authed) {
        effectiveOwnerUid = _currentAuthUid ?? authUidForTesting ?? 'test_authenticated_uid';
      }
    }

    final bool isRemoteEligible = effectiveOwnerUid != null && !effectiveOwnerUid.startsWith('local_');
    if (!isRemoteEligible) {
      effectiveOwnerUid = 'local_${generateIntentId()}';
    }

    // Stable UUID-based intent identity (generated once, persists across retries)
    final effectiveIntentId = intentId ?? generateIntentId();
    final createdAtMs = (at ?? DateTime.now()).millisecondsSinceEpoch;
    final postId = 'circle_${effectiveOwnerUid}_$effectiveIntentId';

    final post = FeedPost(
      id: postId,
      authorAlias: _cleanAlias(authorAlias),
      kind: kind,
      body: text.substring(0, text.length.clamp(1, maxPostLength)),
      shapeJson: shapeJson,
      needsSupport: needsSupport,
      status: 'visible',
      flagCount: 0,
      strengthCount: 0,
      proudCount: 0,
      respectCount: 0,
      isMine: true,
      createdAt: createdAtMs,
    );

    // Save to local feed database (idempotent, collision-safe)
    await database.addFeedPost(post);
    await outboxCoordinator.enqueueEvent(
      outboxId: post.id,
      eventType: CircleEventType.postCreate,
      payload: {
        'id': post.id,
        'ownerUid': effectiveOwnerUid,
        'authorAlias': post.authorAlias,
        'kind': post.kind,
        'body': post.body,
        if (post.shapeJson != null) 'shapeJson': post.shapeJson,
        'needsSupport': post.needsSupport,
        'status': post.status,
        'createdAt': post.createdAt,
      },
    );

    if (remoteWritesDisabled || !isRemoteEligible) {
      debugPrint('[circle] Interim mode or local draft: post saved locally only');
      return needsSupport
          ? FeedComposeResult.publishedWithSupportLocal
          : FeedComposeResult.publishedLocal;
    }

    final delivery = await _mirrorToRemote(post, ownerUid: effectiveOwnerUid);

    if (needsSupport) {
      switch (delivery) {
        case RemoteDeliveryStatus.delivered:
          return FeedComposeResult.publishedWithSupportRemote;
        case RemoteDeliveryStatus.failed:
          return FeedComposeResult.publishedWithSupportRemoteFailed;
        case RemoteDeliveryStatus.localOnly:
          return FeedComposeResult.publishedWithSupportLocal;
      }
    } else {
      switch (delivery) {
        case RemoteDeliveryStatus.delivered:
          return FeedComposeResult.publishedRemote;
        case RemoteDeliveryStatus.failed:
          return FeedComposeResult.publishedRemoteFailed;
        case RemoteDeliveryStatus.localOnly:
          return FeedComposeResult.publishedLocal;
      }
    }
  }

  static String _cleanAlias(String alias) {
    final cleaned = alias.trim();
    if (cleaned.isEmpty) return 'Anonymous';
    return cleaned.length > 24 ? cleaned.substring(0, 24) : cleaned;
  }

  Future<List<FeedPost>> visibleNow() {
    return (database.select(database.feedPosts)
          ..where((t) => t.status.equals('visible'))
          ..orderBy([
            (t) => OrderingTerm(
                  expression: t.createdAt,
                  mode: OrderingMode.desc,
                )
          ]))
        .get();
  }

  static const Set<String> _reactionKinds = {'strength', 'proud', 'respect'};

  Future<void> react(
    String postId, {
    required String kind,
    int by = 1,
    String? actorUid,
  }) async {
    // Validate reaction kind before local and remote writes to prevent desync
    if (!_reactionKinds.contains(kind)) {
      debugPrint('[circle] ignoring unknown reaction kind "$kind"');
      return;
    }
    await database.reactToPost(postId, kind: kind, by: by);

    if (remoteWritesDisabled) {
      debugPrint('[circle] Interim mode: remote reaction sync disabled');
      return;
    }

    final shareAllowed =
        await PrivacyCapabilityService.isGranted(PrivacyCapability.circleShare);
    if (!shareAllowed) return;

    final cloudAllowed =
        await PrivacyCapabilityService.isGranted(PrivacyCapability.cloudSync);
    if (!cloudAllowed) return;

    final authed = await _ensureAuth();
    if (!authed) return;

    if (!PrivacyCapabilityService.isGrantedSync(PrivacyCapability.cloudSync) ||
        !PrivacyCapabilityService.isGrantedSync(PrivacyCapability.circleShare)) {
      return;
    }

    final effectiveActorUid = actorUid ?? _currentAuthUid;
    if (effectiveActorUid == null) {
      debugPrint('[circle] Reaction remote sync requires authenticated actorUid');
      return;
    }

    if (remoteReactorForTesting != null) {
      await remoteReactorForTesting!(
        postId,
        kind: kind,
        actorUid: effectiveActorUid,
        isAdd: by > 0,
      );
      return;
    }

    // Skip unmocked live Firestore network calls in unit/widget test environments
    if (remoteStreamForTesting != null) return;

    try {
      final reactionRef = FirebaseFirestore.instance
          .collection(remoteCollectionV2)
          .doc(postId)
          .collection('reactions')
          .doc('${effectiveActorUid}_$kind');

      if (by > 0) {
        await reactionRef.set({
          'actorUid': effectiveActorUid,
          'kind': kind,
          'createdAt': DateTime.now().toUtc().millisecondsSinceEpoch,
        });
      } else {
        await reactionRef.delete();
      }
    } catch (e) {
      debugPrint('[circle] Cloud reaction sync failed: $e');
    }
  }

  /// Mirror moderation action to the local row.
  /// Remote report write enters private review subcollection without altering post status.
  Future<void> flag(String postId, {String? reporterUid, String reasonCode = 'inappropriate', String? notes}) async {
    await database.flagPost(postId);

    if (remoteWritesDisabled) return;
    final cloudAllowed = await PrivacyCapabilityService.isGranted(PrivacyCapability.cloudSync);
    if (!cloudAllowed) return;
    final authed = await _ensureAuth();
    if (!authed) return;

    final effectiveReporterUid = reporterUid ?? _currentAuthUid;
    if (effectiveReporterUid == null) return;

    if (remoteReporterForTesting != null) {
      await remoteReporterForTesting!(
        postId,
        reasonCode: reasonCode,
        reporterUid: effectiveReporterUid,
        notes: notes,
      );
      return;
    }

    if (remoteStreamForTesting != null) return;

    try {
      await FirebaseFirestore.instance
          .collection(remoteCollectionV2)
          .doc(postId)
          .collection('reports')
          .doc(effectiveReporterUid)
          .set({
        'reporterUid': effectiveReporterUid,
        'reasonCode': reasonCode,
        'createdAt': DateTime.now().toUtc().millisecondsSinceEpoch,
        'notes': ?notes,
      });
    } catch (e) {
      debugPrint('[circle] Remote report submission failed: $e');
    }
  }

  /// Remote moderator status write (D0-03 / M20).
  ///
  /// Applies the status locally first, then — only for a server-issued
  /// moderator claim — mirrors it to /circle_v2/{postId}. The deployed
  /// rules permit exactly this update (firestore_v2.rules:45-51): only
  /// `status`, `moderatedAt`, `moderatedBy` may change, `status` must be
  /// one of visible/hidden/removed, and `moderatedBy` must equal
  /// `request.auth.uid`.
  ///
  /// The local write is the fallback: a denied, offline, or unavailable
  /// remote write never throws and never blocks the local decision, so the
  /// moderation queue reflects the moderator's action on this device either
  /// way. The remote write deliberately does NOT consult
  /// `remoteWritesDisabled`: that interim switch fail-closes publishing and
  /// deletion while their server-authoritative controls were being built;
  /// the moderator path's control (server-issued claim + rules diff guard)
  /// is already deployed, which is what makes this write authorisable.
  Future<void> moderatePostStatus(String postId, String status) async {
    const allowedStatuses = {'visible', 'hidden', 'removed'};
    if (!allowedStatuses.contains(status)) {
      throw ArgumentError.value(
          status, 'status', 'must be one of visible, hidden, removed');
    }

    await database.setPostStatus(postId, status);

    if (!await isModerator()) return;
    final uid = _currentAuthUid;
    if (uid == null) return;
    final moderatedAt = DateTime.now().toUtc().millisecondsSinceEpoch;

    final authed = await _ensureAuth();
    if (!authed) return;

    if (remoteModeratorForTesting != null) {
      try {
        await remoteModeratorForTesting!(
          postId,
          status: status,
          moderatedBy: uid,
          moderatedAt: moderatedAt,
        );
      } catch (e) {
        debugPrint('[circle] remote moderator write (test seam) failed: $e');
      }
      return;
    }

    if (remoteStreamForTesting != null) return;

    try {
      if (Firebase.apps.isEmpty) return;
      await FirebaseFirestore.instance
          .collection(remoteCollectionV2)
          .doc(postId)
          .update({
        'status': status,
        'moderatedAt': moderatedAt,
        'moderatedBy': uid,
      });
    } catch (e) {
      debugPrint(
          '[circle] remote moderator status write failed (local status kept): $e');
    }
  }

  Future<void> approve(String postId) =>
      moderatePostStatus(postId, 'visible');

  Future<void> hide(String postId) => moderatePostStatus(postId, 'hidden');

  /// Request post deletion with tombstone state machine in the durable outbox.
  /// Handles Firestore subcollection semantics:
  /// - Author deletes their own reactions (if present).
  /// - Author deletes the parent post document /circle_v2/{postId}.
  /// - Unlists post and subcollections permanently from the feed.
  /// - Moderation reports remain stored in the private review vault for safety compliance.
  Future<void> requestDeletePost(String postId, {required String ownerUid}) async {
    await database.setPostStatus(postId, 'hidden');
    await outboxCoordinator.requestPostDeletion(
      outboxId: 'del_$postId',
      postId: postId,
      ownerUid: ownerUid,
    );

    if (remoteWritesDisabled) {
      debugPrint('[circle] Interim mode: remote deletion queued in local outbox');
      return;
    }

    final shareAllowed =
        await PrivacyCapabilityService.isGranted(PrivacyCapability.circleShare);
    if (!shareAllowed) return;

    final cloudAllowed =
        await PrivacyCapabilityService.isGranted(PrivacyCapability.cloudSync);
    if (!cloudAllowed) return;

    final authed = await _ensureAuth();
    if (!authed) return;

    if (remoteDeleterForTesting != null) {
      final ok = await remoteDeleterForTesting!(postId, ownerUid: ownerUid);
      if (ok) {
        final receipt = CircleServerAckReceipt(
          outboxId: 'del_$postId',
          serverToken: 'ack_del_$postId',
          serverTimestampUtcMs: DateTime.now().toUtc().millisecondsSinceEpoch,
        );
        await outboxCoordinator.confirmServerAck(
          outboxId: 'del_$postId',
          receipt: receipt,
        );
      }
      return;
    }

    if (remoteStreamForTesting != null) return;

    try {
      // 1. Author removes their own reaction if present
      for (final kind in _reactionKinds) {
        try {
          await FirebaseFirestore.instance
              .collection(remoteCollectionV2)
              .doc(postId)
              .collection('reactions')
              .doc('${ownerUid}_$kind')
              .delete();
        } catch (_) {}
      }

      // 2. Author deletes parent post document
      await FirebaseFirestore.instance
          .collection(remoteCollectionV2)
          .doc(postId)
          .delete();

      // 3. Confirm deletion in outbox with verified receipt
      final receipt = CircleServerAckReceipt(
        outboxId: 'del_$postId',
        serverToken: 'firestore_v2_del_$postId',
        serverTimestampUtcMs: DateTime.now().toUtc().millisecondsSinceEpoch,
      );
      await outboxCoordinator.confirmServerAck(
        outboxId: 'del_$postId',
        receipt: receipt,
      );
      debugPrint('[circle] Post $postId deleted successfully from Firestore v2');
    } catch (e) {
      debugPrint('[circle] Remote post deletion failed: $e');
    }
  }

  /// Manual retry for outbox items that exhausted their automatic replay
  /// budget (P23/x-m9): re-queues `failed` items with a fresh attempt budget
  /// and replays them. Wired to the Recovery Circle feed banner.
  Future<List<CircleOutboxItem>> retryFailedOutbox() async {
    await outboxCoordinator.retryFailedItems();
    return await replayPendingOutbox();
  }

  /// Replays pending eligible operations in the durable outbox.
  /// Respects consent, interim safeguard, and never treats persistence as delivery.
  Future<List<CircleOutboxItem>> replayPendingOutbox() async {
    return await outboxCoordinator.replayPendingOperations(
      onExecuteOperation: (item) async {
        if (item.eventType == CircleEventType.postCreate) {
          final ownerUid = item.payload['ownerUid'] as String;
          final post = FeedPost(
            id: item.payload['id'] as String,
            authorAlias: item.payload['authorAlias'] as String? ?? 'Anonymous',
            kind: item.payload['kind'] as String? ?? 'story',
            body: item.payload['body'] as String? ?? '',
            shapeJson: item.payload['shapeJson'] as String?,
            needsSupport: item.payload['needsSupport'] as bool? ?? false,
            status: item.payload['status'] as String? ?? 'visible',
            flagCount: 0,
            strengthCount: 0,
            proudCount: 0,
            respectCount: 0,
            isMine: true,
            createdAt: item.payload['createdAt'] as int? ?? DateTime.now().millisecondsSinceEpoch,
          );

          if (remoteWriterForTesting != null) {
            final ok = await remoteWriterForTesting!(post);
            if (ok) {
              return CircleServerAckReceipt(
                outboxId: item.outboxId,
                serverToken: 'ack_${item.outboxId}_${DateTime.now().millisecondsSinceEpoch}',
                serverTimestampUtcMs: DateTime.now().toUtc().millisecondsSinceEpoch,
              );
            }
            return null;
          }

          if (Firebase.apps.isEmpty) return null;
          final payload = {
            'ownerUid': ownerUid,
            'authorAlias': post.authorAlias,
            'kind': post.kind,
            'body': post.body,
            if (post.shapeJson != null) 'shapeJson': post.shapeJson,
            'needsSupport': post.needsSupport,
            'status': post.status,
            'createdAt': post.createdAt,
          };

          await FirebaseFirestore.instance
              .collection(remoteCollectionV2)
              .doc(post.id)
              .set(payload);

          return CircleServerAckReceipt(
            outboxId: item.outboxId,
            serverToken: 'firestore_v2_${post.id}_${DateTime.now().millisecondsSinceEpoch}',
            serverTimestampUtcMs: DateTime.now().toUtc().millisecondsSinceEpoch,
          );
        } else if (item.eventType == CircleEventType.postDelete) {
          final postId = item.payload['postId'] as String;
          final ownerUid = item.payload['ownerUid'] as String;

          if (remoteDeleterForTesting != null) {
            final ok = await remoteDeleterForTesting!(postId, ownerUid: ownerUid);
            if (ok) {
              return CircleServerAckReceipt(
                outboxId: item.outboxId,
                serverToken: 'ack_del_$postId',
                serverTimestampUtcMs: DateTime.now().toUtc().millisecondsSinceEpoch,
              );
            }
            return null;
          }

          if (Firebase.apps.isEmpty) return null;

          for (final kind in _reactionKinds) {
            try {
              await FirebaseFirestore.instance
                  .collection(remoteCollectionV2)
                  .doc(postId)
                  .collection('reactions')
                  .doc('${ownerUid}_$kind')
                  .delete();
            } catch (_) {}
          }

          await FirebaseFirestore.instance
              .collection(remoteCollectionV2)
              .doc(postId)
              .delete();

          return CircleServerAckReceipt(
            outboxId: item.outboxId,
            serverToken: 'firestore_v2_del_$postId',
            serverTimestampUtcMs: DateTime.now().toUtc().millisecondsSinceEpoch,
          );
        }
        return null;
      },
    );
  }

  /// Explicit user action to publish a historical local draft.
  /// Requires explicit user consent before any historical draft becomes eligible for publishing.
  /// Generates a new remotely publishable event with the user's authentic Firebase UID.
  Future<FeedComposeResult> publishLocalDraft(
    String localPostId, {
    required bool userConsentGiven,
  }) async {
    if (!userConsentGiven) {
      throw ArgumentError('Explicit user consent is required to publish a local draft.');
    }
    final post = await database.getFeedPost(localPostId);
    if (post == null) {
      throw ArgumentError('Post not found: $localPostId');
    }
    final authed = await _ensureAuth();
    if (!authed) {
      return FeedComposeResult.publishedLocal;
    }
    final currentUid = _currentAuthUid;
    if (currentUid == null || currentUid.startsWith('local_')) {
      return FeedComposeResult.publishedLocal;
    }

    final newPostId = 'circle_${currentUid}_${generateIntentId()}';
    final publishPost = FeedPost(
      id: newPostId,
      authorAlias: post.authorAlias,
      kind: post.kind,
      body: post.body,
      shapeJson: post.shapeJson,
      needsSupport: post.needsSupport,
      status: 'visible',
      flagCount: 0,
      strengthCount: 0,
      proudCount: 0,
      respectCount: 0,
      isMine: true,
      createdAt: DateTime.now().toUtc().millisecondsSinceEpoch,
    );

    await database.addFeedPost(publishPost);
    await outboxCoordinator.enqueueEvent(
      outboxId: publishPost.id,
      eventType: CircleEventType.postCreate,
      payload: {
        'id': publishPost.id,
        'ownerUid': currentUid,
        'authorAlias': publishPost.authorAlias,
        'kind': publishPost.kind,
        'body': publishPost.body,
        if (publishPost.shapeJson != null) 'shapeJson': publishPost.shapeJson,
        'needsSupport': publishPost.needsSupport,
        'status': publishPost.status,
        'createdAt': publishPost.createdAt,
      },
    );

    if (remoteWritesDisabled) {
      return publishPost.needsSupport
          ? FeedComposeResult.publishedWithSupportLocal
          : FeedComposeResult.publishedLocal;
    }

    final delivery = await _mirrorToRemote(publishPost, ownerUid: currentUid);
    if (publishPost.needsSupport) {
      switch (delivery) {
        case RemoteDeliveryStatus.delivered:
          return FeedComposeResult.publishedWithSupportRemote;
        case RemoteDeliveryStatus.failed:
          return FeedComposeResult.publishedWithSupportRemoteFailed;
        case RemoteDeliveryStatus.localOnly:
          return FeedComposeResult.publishedWithSupportLocal;
      }
    } else {
      switch (delivery) {
        case RemoteDeliveryStatus.delivered:
          return FeedComposeResult.publishedRemote;
        case RemoteDeliveryStatus.failed:
          return FeedComposeResult.publishedRemoteFailed;
        case RemoteDeliveryStatus.localOnly:
          return FeedComposeResult.publishedLocal;
      }
    }
  }
}
