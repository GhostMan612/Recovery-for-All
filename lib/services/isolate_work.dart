// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/services/isolate_work.dart
//
// P24 (x-m12): heavy main-isolate work, moved off via `Isolate.run`.
//
// Every entry point here is a top-level function taking a single sendable
// message (plain JSON data, bytes, or strings) and returning plain JSON
// data — never a widget, codec, interpreter, or other native handle, which
// cannot cross an isolate boundary. Call sites reconstruct their own model
// objects from the returned JSON with the existing `fromJson` factories, so
// the data on the main isolate is byte-identical to what the inline code
// produced; only the isolate that computed it changed.
//
// Deliberately NOT moved (see the PR body for the full list):
//   * `ui.instantiateImageCodec` per map tile — the returned `ui.Codec` is
//     not isolate-transferable, and offloading it would mean switching the
//     tile provider to a one-frame completer, which changes animated-GIF
//     handling. Tiles are already decoded at 256 px (P21, x-m1).
//   * `LottieComposition.fromByteData` — the composition object is not
//     guaranteed isolate-transferable, and it is parsed once per asset and
//     cached (`AvatarVisualLayer._compositionCache`), not per frame.
//   * `Interpreter.fromAsset` (TFLite coach) — the native interpreter
//     handle is not isolate-transferable; only the vocab line-split parse
//     moved. `tflite_flutter`'s `IsolateInterpreter` would be a behaviour
//     change, not an offload.
//   * GGUF token generation — already native-side via llama.cpp with a
//     cooperative yield every 15 tokens (audit: least urgent of the set).
//
// The journal master key is passed to the decrypt entry point explicitly as
// bytes and is never logged, printed, or included in any error string.

import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:latlong2/latlong.dart' as ll;

import '../core/meeting_radius_logic.dart';
import 'coach_tflite_intent_service.dart';
import 'journal_crypto_service.dart';
import 'meeting_finder_service.dart';

/// Feed bytes + fellowship for [parseMeetingFeed].
typedef FeedParseRequest = ({List<int> bodyBytes, String fellowship});

/// Meeting JSON + fix + sort instant for [sortMeetingsForDisplay].
typedef SortRequest = ({
  List<Map<String, dynamic>> meetings,
  double lat,
  double lng,
  int nowMs,
});

/// Ciphertexts + master-key bytes for [decryptJournalEntries].
typedef DecryptRequest = ({List<String> ciphertexts, List<int> keyBytes});

/// Decodes one feed response body and parses it into meeting JSON.
///
/// Returns `null` when the payload is not a JSON list — the caller's
/// 'Unexpected payload' branch. A malformed body throws, exactly as the
/// inline `jsonDecode` did, so the caller's `catch` records the same error.
List<Map<String, dynamic>>? parseMeetingFeed(FeedParseRequest request) {
  final decoded = jsonDecode(utf8.decode(request.bodyBytes));
  if (decoded is! List) return null;
  return [
    for (final m in MeetingFinderService.parseTsmlFeed(
      decoded,
      fellowship: request.fellowship,
    ))
      m.toJson(),
  ];
}

/// Decodes the file-backed meeting-cache blob into meeting JSON.
///
/// Any failure (malformed JSON, a row that does not decode) yields an empty
/// list, exactly as the inline `_cachedMeetings` did.
List<Map<String, dynamic>> decodeMeetingCache(String raw) {
  try {
    final list = jsonDecode(raw) as List;
    return [
      for (final j in list)
        RecoveryMeeting.fromJson(j as Map<String, dynamic>).toJson(),
    ];
  } catch (_) {
    return const <Map<String, dynamic>>[];
  }
}

/// Runs the dashboard sort (`sortMeetings`) and returns meeting JSON in
/// sorted order. The comparator, inputs, and `now` instant are the caller's;
/// this only changes where the haversine + `nextOccurrence` work runs.
List<Map<String, dynamic>> sortMeetingsForDisplay(SortRequest request) {
  final meetings = [
    for (final j in request.meetings) RecoveryMeeting.fromJson(j),
  ];
  final sorted = sortMeetings(
    meetings,
    ll.LatLng(request.lat, request.lng),
    DateTime.fromMillisecondsSinceEpoch(request.nowMs),
  );
  return [for (final m in sorted) m.toJson()];
}

/// Decrypts a batch of journal ciphertexts with the given master key.
///
/// Same per-entry semantics as `JournalCryptoService.decrypt` (including the
/// `decryptLegacy` fallback for pre-ENC2_ rows): a per-entry `null` means
/// that entry could not be decrypted. Note the test-only
/// `decryptCallCount` increments inside the spawned isolate and is therefore
/// not visible on the main isolate; no production path reads it.
Future<List<String?>> decryptJournalEntries(DecryptRequest request) async {
  final key = Uint8List.fromList(request.keyBytes);
  final out = <String?>[];
  for (final ciphertext in request.ciphertexts) {
    out.add(await JournalCryptoService.decrypt(ciphertext, key));
  }
  return out;
}

/// Parses a `<TOKEN> <id>` coach vocab file. Same parser as
/// `CoachTfliteIntentService.parseVocabForTest`; only the isolate changed.
Map<String, int> parseCoachVocab(String vocabRaw) =>
    CoachTfliteIntentService.parseVocab(vocabRaw);

// ---- Thin wrappers: the call sites await these, never `Isolate.run`. ----

/// Feed parse off the main isolate; `null` = non-list payload.
Future<List<Map<String, dynamic>>?> parseFeedOnIsolate(
  List<int> bodyBytes,
  String fellowship,
) =>
    Isolate.run(
      () => parseMeetingFeed((bodyBytes: bodyBytes, fellowship: fellowship)),
    );

/// Cache-blob decode off the main isolate; corrupt blob yields `[]`.
Future<List<Map<String, dynamic>>> decodeCacheOnIsolate(String raw) =>
    Isolate.run(() => decodeMeetingCache(raw));

/// Dashboard sort off the main isolate; `meetingsJson` is `toJson` output,
/// `nowMs` is `DateTime.now().millisecondsSinceEpoch` at the call site.
Future<List<Map<String, dynamic>>> sortMeetingsOnIsolate(
  List<Map<String, dynamic>> meetingsJson,
  double lat,
  double lng,
  int nowMs,
) =>
    Isolate.run(
      () => sortMeetingsForDisplay(
        (meetings: meetingsJson, lat: lat, lng: lng, nowMs: nowMs),
      ),
    );

/// Journal decrypt batch off the main isolate. The key is passed explicitly
/// as bytes and never logged.
Future<List<String?>> decryptEntriesOnIsolate(
  List<String> ciphertexts,
  Uint8List key,
) =>
    Isolate.run(
      () => decryptJournalEntries((ciphertexts: ciphertexts, keyBytes: key)),
    );

/// Coach vocab line-split parse off the main isolate.
Future<Map<String, int>> parseCoachVocabOnIsolate(String vocabRaw) =>
    Isolate.run(() => parseCoachVocab(vocabRaw));
