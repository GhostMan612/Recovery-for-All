// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// SCREEN-WIRING cover for the fellowship handshake.
//
// A tester filed "the QR code fellowship handshake doesn't do anything, even
// after doing the handshake". Four defects stacked behind that one symptom, and
// NONE of them was about the QR code:
//
//   1. The +50 XP was written straight to Drift through a raw `save()`, while
//      the dashboard reads pet state from a ONE-SHOT snapshot in a plain
//      `Notifier` with no stream subscription, and the nav shell is an
//      `IndexedStack` that never rebuilds. The reward was real, persisted, and
//      invisible until a process restart.
//   2. `MobileScannerController` defaults to `DetectionSpeed.normal`, which
//      re-fires `onDetect` every frame. The screen never stopped the scanner, so
//      the success message was overwritten by "Already synced..." within a
//      second — the user saw the failure, never the success.
//   3. The result was recorded and then discarded: `getAllFellowshipSyncs()` had
//      zero call sites, so a completed handshake left no visible trace.
//   4. The exchange was one-directional, and the 24-hour cooldown was keyed on
//      the peer-chosen ALIAS, so renaming defeated the limit and the XP was
//      farmable.
//
// This file covers defects 1-4 AS WIRED IN THE SCREEN. The protocol itself —
// the three signed legs, nonce echo, replay refusal, tamper detection — is
// covered behaviourally in `fellowship_attestation_test.dart`, which drives the
// real service with two independent device identities.
//
// WHY SOURCE INSPECTION FOR THIS LAYER. Every one of these is a statement
// ORDER or a statement IDENTITY inside one method, and none of them is
// observable from outside the widget: an XP grant that happens before the
// signature check still produces exactly the right database rows when every
// input is valid, and a camera that is never stopped still shows the correct
// message the moment the QR leaves frame. Reading the source is the only way to
// see them, and `tools/verify_invariants.py` invariant 13 enforces the most
// important one at the build level too.
//
// Comments are stripped before every scan. Two of these files DESCRIBE the
// removal of the very identifiers being searched for, and a scan that reads its
// own documentation fails on the first run — lessons-learned L32.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _screenPath = 'lib/screens/fellowship_sync_screen.dart';

/// Source with comments removed, so documentation cannot satisfy or trip a
/// scan.
String codeOf(String path) {
  var src = File(path).readAsStringSync();
  src = src.replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), '');
  src = src.replaceAll(RegExp(r'(?<!:)//[^\n]*'), '');
  return src;
}

void main() {
  late String src;

  setUpAll(() => src = codeOf(_screenPath));

  /// Body of `_handleScanned`, by brace balance.
  ///
  /// Deliberately not a regex over the whole file: `_completeHandshake` is a
  /// separate method, and the interesting question is whether the VERIFY happens
  /// before the things that follow it inside the scanner path.
  String handlerBody() {
    final start = src.indexOf('Future<void> _handleScanned');
    expect(start, greaterThan(-1),
        reason: '_handleScanned disappeared from $_screenPath');
    var depth = 0;
    var i = src.indexOf('{', start);
    final openAt = i;
    for (; i < src.length; i++) {
      if (src[i] == '{') depth++;
      if (src[i] == '}') {
        depth--;
        if (depth == 0) return src.substring(openAt, i + 1);
      }
    }
    fail('unbalanced braces in _handleScanned');
  }

  group('defect 4 — the reward is downstream of the verification', () {
    test('the signature check runs before the XP grant', () {
      final body = handlerBody();
      final verifyAt = body.indexOf('FellowshipAttestationService.verify');
      final completeAt = body.indexOf('_completeHandshake');
      expect(verifyAt, greaterThan(-1),
          reason: '_handleScanned no longer verifies anything, so a code with '
              'no signature would be rewarded');
      expect(completeAt, greaterThan(-1));
      expect(verifyAt, lessThan(completeAt),
          reason: 'a handshake is recorded and paid BEFORE its signature is '
              'checked — this is the bug invariant 13 exists to prevent');
    });

    test('the code refuses to continue on an unverified payload', () {
      // `verified == false` must terminate the path, not merely be logged. A
      // version that only recorded the failure would still fall through and
      // award the XP.
      final body = handlerBody();
      expect(body, contains('if (!result.verified)'));
      final guardAt = body.indexOf('if (!result.verified)');
      final returnAt = body.indexOf('return;', guardAt);
      expect(returnAt, greaterThan(guardAt));
      expect(returnAt, lessThan(body.indexOf('_completeHandshake')),
          reason: 'the early return must precede the reward path');
    });

    test('the cooldown is keyed on the peer KEY, not the alias', () {
      // The alias is peer-supplied text. Keying the 24-hour limit on it meant
      // "BrightOak" -> "BrightOak2" reset the limit, so the XP was farmable.
      final body = codeOf('lib/screens/fellowship_sync_screen.dart');
      expect(body, contains('getRecentFellowshipSyncsForPeerKey'),
          reason: 'the cooldown must be keyed on something the peer cannot '
              'rename');
      // The alias lookup is retained deliberately, for legacy rows with no key.
      expect(body, contains('getRecentFellowshipSyncsForPeer'));
    });

    test('the recorded row carries the attestation evidence', () {
      final body = codeOf('lib/screens/fellowship_sync_screen.dart');
      expect(body, contains('peerKeyB64:'));
      expect(body, contains('attested: 1'));
      expect(body, contains("role: role"));
    });

    test('the audit event records that the pairing was attested', () {
      final body = codeOf('lib/screens/fellowship_sync_screen.dart');
      expect(body, contains("'attested': true"));
    });
  });

  group('defect 2 — the scanner is stopped once', () {
    test('the controller is stopped before the payload is processed', () {
      // A continuous detection stream re-fires every frame the code is in
      // view, which is what turned the success message into "Already synced"
      // spam within a second.
      expect(src, contains('await _scannerController?.stop()'));
      final stopAt = src.indexOf('await _scannerController?.stop()');
      final setProcessingAt = src.indexOf('setState(() => _isProcessing = true)');
      expect(stopAt, lessThan(setProcessingAt));
    });

    test('a rejected code puts the camera back so the user can retry', () {
      // Without this, one bad QR in frame ends the session and the user has to
      // leave and re-enter the tab.
      expect(src, contains('unawaited(_scannerController?.start())'));
    });
  });

  group('defect 3 — the outcome is visible', () {
    test('the history is read back and rendered', () {
      expect(src, contains('getAllFellowshipSyncs'));
      expect(src, contains('_buildHistory()'));
      // It used to be read once and sorted; if the sort were dropped the list
      // would render oldest-first and read as broken.
      expect(src, contains('b.timestamp.compareTo(a.timestamp)'));
    });

    test('the dashboard is told to refresh its pet snapshot', () {
      // The reward was real, in the database, and invisible until a process
      // restart, because the nav shell is an IndexedStack that never rebuilds.
      expect(src, contains('widget.onSynced?.call()'));
    });

    test('the history is bounded', () {
      expect(src, contains('_history.take(8)'));
    });
  });

  group('accessibility and privacy of the code surface', () {
    test('the QR is not announced as a signature blob', () {
      // A QR code is opaque to a screen reader, so the payload was exposed as
      // text — which is right — but the payload is now several hundred
      // base64 characters of signature. Announcing that is useless noise.
      expect(src, contains('Semantics('));
      final from = src.indexOf('label: _payload.isEmpty');
      expect(from, greaterThan(-1));
      final block = src.substring(from, src.indexOf('QrImageView'));
      // Only the STRING LITERALS matter. `_payload.isEmpty` in the condition is
      // the right test to write; what must not happen is `_payload` appearing
      // INSIDE an announced string. Checking the whole slice for `_payload`
      // failed on the condition itself, which is why this compares literals.
      final literals = RegExp(r"'([^'\n]*)'").allMatches(block).map((m) => m.group(1)!);
      for (final lit in literals) {
        expect(lit, isNot(contains(r'$_payload')),
            reason: 'announced string interpolates the raw payload: $lit');
      }
      expect(block, contains('_myFingerprint'));
    });

    test('the grid cells are still buttons to a screen reader', () {
      final dresser = codeOf('lib/screens/avatar_dresser_screen.dart');
      expect(dresser, contains('Semantics('));
      expect(dresser, contains('button: true'));
    });
  });

  group('M1 — the invitee leg is reachable', () {
    // Before this fix there was NO assignment to `ExchangeStage.answered`
    // anywhere in `lib/` or `test/`: both devices start in `offering`, an
    // offer was verified as an `answer` against the scanner's own nonce, and
    // an offer carries `echo: ''`, so the first scan of every pairing failed
    // and no `answer` could ever be produced. These tests go red on the old
    // code and green only when the screen can actually traverse
    // offer → answer → confirm.
    //
    // They are source-inspection tests, like the rest of this file: the
    // branch is a statement ORDER and a statement IDENTITY inside one
    // method, and no widget test can drive the camera path. The protocol
    // itself — the two-identity offer → answer → confirm sequence with real
    // signatures — is driven behaviourally in
    // `fellowship_attestation_test.dart`.

    /// The offer branch of `_handleScanned`, by its delimiters.
    String offerBranch(String body) {
      final start = body.indexOf('if (roleToAccept == AttestationRole.offer)');
      expect(start, greaterThan(-1),
          reason: 'no branch handles a scanned offer — the invitee leg is '
              'unreachable');
      final end =
          body.indexOf('if (expected == AttestationRole.answer)', start);
      expect(end, greaterThan(start));
      return body.substring(start, end);
    }

    test('an offer scanned while offering is verified as an offer, with no nonce to echo',
        () {
      final body = handlerBody();
      expect(body, contains('roleToAccept = AttestationRole.offer'));
      expect(body, contains('nonceToExpect = null'));
      final offerAt = body.indexOf('roleToAccept = AttestationRole.offer');
      final nullAt = body.indexOf('nonceToExpect = null');
      final verifyAt = body.indexOf('FellowshipAttestationService.verify');
      expect(offerAt, lessThan(verifyAt));
      expect(nullAt, lessThan(verifyAt));
    });

    test('answering an offer signs an answer echoing the peer nonce and moves to answered',
        () {
      final body = handlerBody();
      final branch = offerBranch(body);
      expect(branch, contains('AttestationRole.answer'));
      expect(branch, contains('echo: peer.nonce'),
          reason: 'the answer must echo the nonce the peer issued, or the '
              'inviter refuses it at their own verify');
      expect(branch, contains('_stage = ExchangeStage.answered'),
          reason: 'without this assignment no device ever reaches the '
              'answered stage, so no answer can ever be shown');
      // The answer is signed only AFTER the offer verified: the verify call
      // and its early return precede the branch.
      final verifyAt = body.indexOf('FellowshipAttestationService.verify');
      final guardAt = body.indexOf('if (!result.verified)');
      final branchAt =
          body.indexOf('if (roleToAccept == AttestationRole.offer)');
      expect(verifyAt, lessThan(branchAt));
      expect(guardAt, lessThan(branchAt));
    });

    test('answering an offer grants nothing — the reward waits for the confirm',
        () {
      final body = handlerBody();
      final branch = offerBranch(body);
      expect(branch, isNot(contains('_completeHandshake')),
          reason: 'the invitee is paid only after scanning the confirm, not '
              'for answering the offer');
    });

    test('the camera restarts after answering, so the confirm can be scanned',
        () {
      final body = handlerBody();
      final branch = offerBranch(body);
      final answeredAt = branch.indexOf('_stage = ExchangeStage.answered');
      expect(answeredAt, greaterThan(-1));
      final restartAt =
          branch.indexOf('unawaited(_scannerController?.start())', answeredAt);
      expect(restartAt, greaterThan(answeredAt),
          reason: 'the handler stops the camera on entry; without a restart '
              'the invitee can never scan the confirmation');
    });

    test('the scan hint says either leg may come next while offering', () {
      expect(src, contains('an offer or answer'));
    });
  });

  group('M2 — the default-alias collision and the cooldown early-return', () {
    /// Body of `_completeHandshake`, by brace balance.
    ///
    /// The signature opens a NAMED-parameter list with `{` before the body
    /// does, so the body brace is the one after the parameter list closes —
    /// starting at the first `{` would return only the parameter list.
    String completeHandshakeBody() {
      final start = src.indexOf('Future<bool> _completeHandshake');
      expect(start, greaterThan(-1),
          reason: '_completeHandshake disappeared from $_screenPath');
      final paramsClose = src.indexOf(') async', start);
      expect(paramsClose, greaterThan(start));
      var depth = 0;
      var i = src.indexOf('{', paramsClose);
      final openAt = i;
      for (; i < src.length; i++) {
        if (src[i] == '{') depth++;
        if (src[i] == '}') {
          depth--;
          if (depth == 0) return src.substring(openAt, i + 1);
        }
      }
      fail('unbalanced braces in _completeHandshake');
    }

    test('a peer with the same default alias is not rejected as a self-scan',
        () {
      // The alias defaults to 'Anonymous' when the user skipped the alias
      // question, so two strangers who both skipped it are both
      // 'Anonymous' — comparing aliases rejected a legitimate peer scan as
      // a self-scan. Only the device identity decides that: the public key
      // cannot be renamed and two devices never share one.
      final body = handlerBody();
      expect(body, isNot(contains('safeAlias == _alias')),
          reason: 'the self-scan check still compares display aliases, so '
              'two Anonymous users still reject each other');
      expect(body, contains('peer.publicKeyB64 == _myPublicKeyB64'),
          reason: 'the self-scan check must compare the peer public key '
              'against this device\'s own public key');
    });

    test('this device\'s own public key is kept for the self-scan check', () {
      // The comparison needs the key on hand: it is stored when the alias
      // loads, and lazily filled if the keystore was locked at startup and
      // became available later (a refresh can produce a signed payload
      // after the load saw null).
      expect(src, contains('_myPublicKeyB64 = keyB64'));
      expect(handlerBody(),
          contains('_myPublicKeyB64 ??= await _safePublicKey()'));
    });

    /// Body of `FellowshipSyncScreen.recordHandshake`, by brace balance.
    ///
    /// Same shape as [completeHandshakeBody]: the signature opens a
    /// named-parameter list with `{` before the body does.
    String recordHandshakeBody() {
      final start =
          src.indexOf('static Future<HandshakeRecord> recordHandshake');
      expect(start, greaterThan(-1),
          reason: 'recordHandshake disappeared from $_screenPath');
      final paramsClose = src.indexOf(') async', start);
      expect(paramsClose, greaterThan(start));
      var depth = 0;
      var i = src.indexOf('{', paramsClose);
      final openAt = i;
      for (; i < src.length; i++) {
        if (src[i] == '{') depth++;
        if (src[i] == '}') {
          depth--;
          if (depth == 0) return src.substring(openAt, i + 1);
        }
      }
      fail('unbalanced braces in recordHandshake');
    }

    test('a cooldown hit reports failure instead of returning void', () {
      // The old `Future<void>` return let a cooldown hit toast "Already
      // connected" and then fall through, so the caller signed the confirm
      // and showed "Done" with nothing recorded. The bool carries the
      // outcome: false on a cooldown hit, true only once the row is written.
      //
      // The record step lives in `FellowshipSyncScreen.recordHandshake`
      // since the Q7 race extraction: `_completeHandshake` is a thin UI
      // wrapper that maps a blocked record to `false`, so the ordering
      // properties are pinned on the record method's body, not the
      // wrapper's.
      final wrapper = completeHandshakeBody();
      expect(wrapper, contains('return false;'));
      final body = recordHandshakeBody();
      expect(body.indexOf('return HandshakeRecord.blocked'),
          lessThan(body.indexOf('XpEngineService.grantXp')),
          reason: 'a cooldown block must return before any XP is granted');
      expect(body.indexOf('return HandshakeRecord.recorded'),
          greaterThan(body.indexOf('addFellowshipSync')),
          reason: 'success is reported only after the row is written');
    });

    test('neither caller advances the exchange on a cooldown block', () {
      // Both legs — inviter signing the confirm, invitee clearing the
      // payload — must stop when `_completeHandshake` reports false, or
      // the inviter shows "Done — both sides verified" with no row recorded
      // while the invitee records and is paid.
      final body = handlerBody();
      var from = 0;
      var guarded = 0;
      while (true) {
        final callAt = body.indexOf('_completeHandshake', from);
        if (callAt == -1) break;
        final guardAt = body.indexOf('if (!recorded)', callAt);
        final completeAt =
            body.indexOf('_stage = ExchangeStage.complete', callAt);
        expect(guardAt, greaterThan(-1),
            reason: 'a _completeHandshake call with no result check — a '
                'cooldown hit falls through to completion');
        expect(guardAt, lessThan(completeAt),
            reason: 'the exchange is marked complete before the cooldown '
                'result is checked');
        // The blocked path restarts the camera so another code can be
        // scanned, instead of leaving the scanner stopped on a live stage.
        final startAt = body.indexOf(
            'unawaited(_scannerController?.start())', guardAt);
        expect(startAt, greaterThan(guardAt));
        expect(startAt, lessThan(completeAt));
        guarded++;
        from = completeAt + 1;
      }
      expect(guarded, 2,
          reason: 'both the inviter and the invitee legs must guard on the '
              'cooldown result');
    });
  });

  group('the stage machine is total', () {
    test('every ExchangeStage has a scan instruction and an expected role', () {
      // A switch expression over an enum is exhaustive or it will not compile,
      // so this asserts the INTENT: the scanner must be idle once the exchange
      // is complete, and must expect exactly one role per open stage.
      expect(src, contains('ExchangeStage.offering => AttestationRole.answer'));
      expect(src, contains('ExchangeStage.answered => AttestationRole.confirm'));
      expect(src, contains('ExchangeStage.idle || ExchangeStage.complete => null'));
    });

    test('the three legs are named in the payload', () {
      expect(src, contains('AttestationRole.offer'));
      expect(src, contains('AttestationRole.answer'));
      expect(src, contains('AttestationRole.confirm'));
    });
  });
}