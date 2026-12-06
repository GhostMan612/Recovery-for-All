// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/services/gguf_fit.dart
//
// Device-fit math and the model suggester for the shared GGUF store
// (spec §6). Pure Dart — no I/O, no platform channel.
//
// Fit estimate (spec §6): RAM ≈ (Params_B × Bits/8) × 1.15 + KV reserve,
// where KV is n_ctx × layers × hidden × 2 bytes. The spec's rule of thumb
// (Q4_K_M ≈ 0.58 GB per 1B params) is the weights-only term at 4.85
// bits/weight; the 1.15 factor and the KV reserve are the overhead the
// rule of thumb leaves out.
//
// Hard rule, from the spec: on a 4 GB device (Moto G 2025) never suggest
// a 3B+ model. That is a cap on top of the RAM estimate, not a consequence
// of it — a 3B Q4_K_M model would arithmetically "fit" a 2.8 GB budget
// with no headroom left for the OS, the app, or a single notification.

import 'gguf_header.dart';
import 'gguf_model_service.dart';
import 'shared_gguf_models.dart';

/// Device profile the suggester fits against.
class GgufDeviceProfile {
  const GgufDeviceProfile({required this.totalRamGb, this.availableRamGb = 0});

  /// Total RAM in GB (from `/proc/meminfo` on Android).
  final double totalRamGb;

  /// Currently available RAM in GB, when known; 0 means unknown.
  final double availableRamGb;

  /// The Moto G 2025 (4 GB) — the primary target hardware.
  static const motoG2025 =
      GgufDeviceProfile(totalRamGb: 4.0, availableRamGb: 2.8);

  /// RAM the suggester may spend: the available figure when known, else
  /// 70% of total (the OS and the app itself need the rest).
  double get usableRamGb =>
      availableRamGb > 0 ? availableRamGb : totalRamGb * 0.7;

  /// Largest model, in billions of parameters, this device may ever be
  /// offered. The 4 GB cap is the spec's hard rule: no 3B+ on Moto G.
  double get maxParamsB {
    if (totalRamGb <= 0) return 2.0; // unknown device: conservative
    if (totalRamGb <= 4.5) return 2.0;
    if (totalRamGb < 8) return 4.0;
    return 8.0;
  }
}

/// Where a suggestion came from.
enum GgufSuggestionSource {
  /// A verified model already in the shared folder.
  present,

  /// A catalog model to download into the shared folder.
  catalog,

  /// Nothing fits — the suggestion explains why instead of naming one.
  none,
}

/// One suggestion from [GgufFit.suggest].
class GgufSuggestion {
  const GgufSuggestion({
    required this.name,
    required this.estimatedRamGb,
    required this.reason,
    required this.source,
    this.catalogModelId,
    this.sharedFile,
    this.sizeBytes,
  });

  /// Display name of the suggested model (or of the device, when none).
  final String name;

  /// Estimated RAM at load, in GB. 0 when no model is suggested.
  final double estimatedRamGb;

  /// Why this model, or why nothing fits — shown to the user.
  final String reason;

  final GgufSuggestionSource source;

  /// Catalog id, when the suggestion is a catalog download.
  final String? catalogModelId;

  /// Shared-folder filename, when the suggestion is a present model.
  final String? sharedFile;

  /// Download/file size in bytes, when known.
  final int? sizeBytes;

  bool get hasModel => source != GgufSuggestionSource.none;
}

/// Device-fit math + suggester (spec §6).
class GgufFit {
  /// Weights-only size in GB: Params_B × Bits/8. For Q4_K_M this is
  /// ≈0.58 GB per 1B params — the spec's rule of thumb.
  static double weightsGb(double paramsB, String? quant) {
    final bits = quant == null
        ? null
        : GgufHeader.bitsPerWeightForQuant(quant);
    // Unknown quant: assume Q4_K_M, the quant every catalog model ships.
    // The estimate is a planning figure, not a guarantee — the hard
    // params cap below is what keeps a bad guess from suggesting a 3B+.
    final effectiveBits = bits ?? 4.85;
    return paramsB * effectiveBits / 8;
  }

  /// KV-cache reserve in GB for [nCtx] tokens. Defaults are a mid-size
  /// 1–2B instruct model (28 layers, 1280 hidden); callers with exact
  /// architecture values pass them in.
  static double kvReserveGb({
    int nCtx = 2048,
    int layers = 28,
    int hidden = 1280,
  }) {
    return nCtx * layers * hidden * 2 / (1024 * 1024 * 1024);
  }

  /// Full load estimate in GB: (weights × 1.15) + KV reserve.
  static double estimateRamGb({
    required double paramsB,
    String? quant,
    int nCtx = 2048,
    int layers = 28,
    int hidden = 1280,
  }) {
    return weightsGb(paramsB, quant) * 1.15 +
        kvReserveGb(nCtx: nCtx, layers: layers, hidden: hidden);
  }

  /// True when a model of [paramsB] may be offered on [device]: under
  /// the params cap AND inside the usable-RAM budget with headroom.
  static bool fits({
    required double paramsB,
    String? quant,
    required GgufDeviceProfile device,
    int nCtx = 2048,
  }) {
    if (paramsB <= 0 || paramsB > device.maxParamsB) return false;
    final estimate = estimateRamGb(paramsB: paramsB, quant: quant, nCtx: nCtx);
    // Keep 20% of usable RAM in reserve for the OS, the app, and the
    // notification that arrives mid-generation.
    return estimate <= device.usableRamGb * 0.8;
  }

  /// Suggests a model for [device].
  ///
  /// Rules (spec §6): prefer a verified model already present in the
  /// shared folder; otherwise the smallest catalog model that fits the
  /// device and the tier. Never auto-downloads — the caller shows the
  /// suggestion and the user taps. When nothing fits, the suggestion
  /// says so plainly instead of naming a model that will OOM.
  static GgufSuggestion suggest({
    required List<SharedModelInfo> present,
    required List<GgufModelInfo> catalog,
    required GgufDeviceProfile device,
  }) {
    // Verified present models first, smallest first — least RAM, already
    // on disk, no download. Unrecognized files are never suggested.
    final presentFitting = present
        .where((m) => m.recognized && m.verified && m.paramsB != null)
        .where((m) => fits(paramsB: m.paramsB!, quant: m.quant, device: device))
        .toList()
      ..sort((a, b) => a.paramsB!.compareTo(b.paramsB!));
    if (presentFitting.isNotEmpty) {
      final best = presentFitting.first;
      return GgufSuggestion(
        name: best.name ?? best.file,
        estimatedRamGb: estimateRamGb(
          paramsB: best.paramsB!,
          quant: best.quant,
        ),
        reason: 'Already in your shared folder — verified, no download '
            'needed.',
        source: GgufSuggestionSource.present,
        sharedFile: best.file,
        sizeBytes: best.bytes,
      );
    }

    // Otherwise the smallest catalog model that fits. Catalog entries
    // carry paramsB; fall back to deriving it from size + quant bits.
    final fitting = catalog.where((m) {
      final paramsB = m.paramsB ?? _deriveParamsB(m);
      if (paramsB == null) return false;
      return fits(paramsB: paramsB, quant: m.quantization, device: device);
    }).toList()
      ..sort((a, b) {
        final aParams = a.paramsB ?? _deriveParamsB(a) ?? double.infinity;
        final bParams = b.paramsB ?? _deriveParamsB(b) ?? double.infinity;
        return aParams.compareTo(bParams);
      });
    if (fitting.isNotEmpty) {
      final best = fitting.first;
      final paramsB = best.paramsB ?? _deriveParamsB(best)!;
      return GgufSuggestion(
        name: best.name,
        estimatedRamGb: estimateRamGb(
          paramsB: paramsB,
          quant: best.quantization,
        ),
        reason: 'Smallest model that fits this device '
            '(${device.totalRamGb.toStringAsFixed(0)} GB RAM).',
        source: GgufSuggestionSource.catalog,
        catalogModelId: best.id,
        sizeBytes: best.fileSizeBytes,
      );
    }

    // Nothing fits — say so plainly, with the reason.
    final smallest = catalog.isEmpty
        ? null
        : catalog.reduce(
            (a, b) => a.fileSizeBytes < b.fileSizeBytes ? a : b,
          );
    final smallestParams = smallest == null
        ? null
        : (smallest.paramsB ?? _deriveParamsB(smallest));
    final reason = smallestParams != null && smallestParams > device.maxParamsB
        ? 'No model fits this device: the smallest available model is '
            '${smallestParams.toStringAsFixed(1)}B parameters, and this '
            '${device.totalRamGb.toStringAsFixed(0)} GB device is capped '
            'at ${device.maxParamsB.toStringAsFixed(0)}B.'
        : 'No model fits this device within its available RAM '
            '(${device.usableRamGb.toStringAsFixed(1)} GB usable).';
    return GgufSuggestion(
      name: 'No fitting model',
      estimatedRamGb: 0,
      reason: reason,
      source: GgufSuggestionSource.none,
    );
  }

  /// Derives parameter count from file size and quant bits. Approximate
  /// (embeddings and 1-D tensors are not all the same quant); used only
  /// when a catalog entry carries no explicit paramsB.
  static double? _deriveParamsB(GgufModelInfo model) {
    final bits = GgufHeader.bitsPerWeightForQuant(model.quantization);
    if (bits == null || bits <= 0) return null;
    return model.fileSizeBytes / (bits / 8) / 1000000000.0;
  }
}
