// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/services/gguf_header.dart
//
// Pure-Dart GGUF header parser for the shared model store (spec §5).
//
// Reads the GGUF header from the first bytes of a file: magic `GGUF`,
// version u32 (2 or 3), tensor_count u64, metadata_kv_count u64, then
// the metadata KV pairs and the tensor infos. Returns the model name,
// architecture, quant (`general.file_type`, mapped through llama.cpp's
// `llama_ftype` enum), and the parameter count summed from tensor
// element counts.
//
// Pure Dart and bounds-checked on every read: any truncation, bad magic,
// or unsupported version returns null (the file is "unrecognized", never
// suggested or loaded). A header whose KV walk succeeds but whose tensor
// walk runs past the supplied bytes still parses — `paramsB` is null and
// `tensorWalkComplete` is false, so the caller falls back to the index /
// catalog parameter count and records that source.
//
// No platform channel, no I/O: the caller supplies the bytes (the first
// 1 MB of the file, read through SAF by the store service).

import 'dart:convert';
import 'dart:typed_data';

/// GGUF metadata value types (GGUF spec §"Metadata").
enum _GgufValueType {
  uint8(0, 1),
  int8(1, 1),
  uint16(2, 2),
  int16(3, 2),
  uint32(4, 4),
  int32(5, 4),
  float32(6, 4),
  bool(7, 1),
  string(8, -1),
  array(9, -1),
  uint64(10, 8),
  int64(11, 8),
  float64(12, 8);

  const _GgufValueType(this.code, this.fixedSize);

  final int code;

  /// Byte size of one fixed-size value, or -1 for variable-size types.
  final int fixedSize;

  static _GgufValueType? fromCode(int code) {
    for (final type in _GgufValueType.values) {
      if (type.code == code) return type;
    }
    return null;
  }
}

/// Parsed GGUF header. See [GgufHeaderParser.tryParse].
class GgufHeader {
  const GgufHeader({
    required this.version,
    required this.tensorCount,
    required this.metadataKvCount,
    this.name,
    this.architecture,
    this.fileType,
    this.quant,
    this.paramsB,
    required this.tensorWalkComplete,
  });

  /// GGUF version (2 or 3).
  final int version;

  /// Number of tensors declared in the header.
  final int tensorCount;

  /// Number of metadata KV pairs declared in the header.
  final int metadataKvCount;

  /// `general.name`, when present.
  final String? name;

  /// `general.architecture`, when present.
  final String? architecture;

  /// Raw `general.file_type` value (llama.cpp `llama_ftype`), when present.
  final int? fileType;

  /// [fileType] mapped to a quant name (`Q4_K_M`, `F16`, …), or null when
  /// the file carries no `general.file_type` or the value is unmapped.
  final String? quant;

  /// Parameter count in billions, summed from tensor element counts.
  /// Null when the tensor walk ran past the supplied bytes — the caller
  /// falls back to the index / catalog value and records that source.
  final double? paramsB;

  /// False when the tensor-info walk was cut short by the end of the
  /// supplied bytes. The KV metadata above it is still valid.
  final bool tensorWalkComplete;

  /// `general.file_type` → quant name, per llama.cpp `llama.h`
  /// `enum llama_ftype`. Values outside this table (newer IQ quants,
  /// `LLAMA_FTYPE_GUESSED` 1024) map to null — the caller falls back to
  /// the index / catalog quant instead of inventing a name.
  static String? quantNameForFileType(int fileType) {
    const names = <int, String>{
      0: 'F32',
      1: 'F16',
      2: 'Q4_0',
      3: 'Q4_1',
      4: 'Q4_1_SOME_F16',
      7: 'Q8_0',
      8: 'Q5_0',
      9: 'Q5_1',
      10: 'Q2_K',
      11: 'Q3_K_S',
      12: 'Q3_K_M',
      13: 'Q3_K_L',
      14: 'Q4_K_S',
      15: 'Q4_K_M',
      16: 'Q5_K_S',
      17: 'Q5_K_M',
      18: 'Q6_K',
      19: 'IQ2_XXS',
      20: 'IQ2_XS',
      21: 'IQ3_XXS',
      22: 'IQ1_S',
      23: 'IQ4_NL',
      24: 'IQ3_S',
      25: 'IQ2_S',
      26: 'IQ4_XS',
      27: 'IQ1_M',
      32: 'BF16',
    };
    return names[fileType];
  }

  /// Effective bits per weight for a quant name (ggml block sizes, scales
  /// included). Unknown quants return null — the caller treats the fit
  /// estimate as unavailable rather than guessing.
  static double? bitsPerWeightForQuant(String quant) {
    const bits = <String, double>{
      'F32': 32,
      'F16': 16,
      'BF16': 16,
      'Q8_0': 8.5,
      'Q6_K': 6.56,
      'Q5_K_M': 5.54,
      'Q5_K_S': 5.54,
      'Q5_0': 5.5,
      'Q5_1': 5.5,
      'Q4_K_M': 4.85,
      'Q4_K_S': 4.85,
      'Q4_1_SOME_F16': 4.6,
      'Q4_0': 4.6,
      'Q4_1': 4.6,
      'Q3_K_L': 3.91,
      'Q3_K_M': 3.91,
      'Q3_K_S': 3.91,
      'Q2_K': 2.63,
    };
    return bits[quant];
  }
}

/// Bounds-checked GGUF header parser. Never throws on malformed input.
class GgufHeaderParser {
  /// Parses [bytes] (the head of a `.gguf` file). Returns null when the
  /// bytes are not a GGUF v2/v3 header — bad magic, unsupported version,
  /// or a truncated KV section. A truncated tensor section still parses
  /// with [GgufHeader.paramsB] null and `tensorWalkComplete` false.
  static GgufHeader? tryParse(Uint8List bytes) {
    final data = ByteData.sublistView(bytes);
    var offset = 0;

    int need(int count) => offset + count <= data.lengthInBytes ? 0 : -1;

    // Magic `GGUF` (4 bytes) + version u32.
    if (need(8) != 0) return null;
    if (data.getUint8(0) != 0x47 || // G
        data.getUint8(1) != 0x47 || // G
        data.getUint8(2) != 0x55 || // U
        data.getUint8(3) != 0x46) {
      // F
      return null;
    }
    final version = data.getUint32(4, Endian.little);
    if (version != 2 && version != 3) return null;
    offset = 8;

    // tensor_count u64 + metadata_kv_count u64.
    if (need(16) != 0) return null;
    final tensorCount = data.getUint64(offset, Endian.little);
    final kvCount = data.getUint64(offset + 8, Endian.little);
    offset += 16;
    // A header claiming absurd counts is corrupt, not a model — refuse
    // before the walk can loop on it.
    if (tensorCount > 100000 || kvCount > 100000) return null;

    String? name;
    String? architecture;
    int? fileType;

    // Metadata KV pairs: key (u64 length + UTF-8), value_type u32, value.
    for (var i = 0; i < kvCount; i++) {
      final keyResult = _readString(data, offset);
      if (keyResult == null) return null;
      final key = keyResult.value;
      offset = keyResult.nextOffset;
      if (need(4) != 0) return null;
      final typeCode = data.getUint32(offset, Endian.little);
      offset += 4;
      final type = _GgufValueType.fromCode(typeCode);
      if (type == null) return null;
      final valueResult = _readValue(data, offset, type);
      if (valueResult == null) return null;
      offset = valueResult.nextOffset;
      switch (key) {
        case 'general.name':
          if (valueResult.value is String) name = valueResult.value as String;
        case 'general.architecture':
          if (valueResult.value is String) {
            architecture = valueResult.value as String;
          }
        case 'general.file_type':
          if (valueResult.value is int) fileType = valueResult.value as int;
      }
    }

    // Tensor infos: name (u64 length + UTF-8), n_dimensions u32,
    // dimensions (n_dimensions × u64), type u32, offset u64. The element
    // count of a tensor is the product of its dimensions.
    var totalElements = BigInt.zero;
    var walkComplete = true;
    for (var i = 0; i < tensorCount; i++) {
      final nameResult = _readString(data, offset);
      if (nameResult == null) {
        walkComplete = false;
        break;
      }
      offset = nameResult.nextOffset;
      if (need(4) != 0) {
        walkComplete = false;
        break;
      }
      final nDims = data.getUint32(offset, Endian.little);
      offset += 4;
      if (nDims > 8) {
        walkComplete = false;
        break;
      }
      if (need(nDims * 8 + 4 + 8) != 0) {
        walkComplete = false;
        break;
      }
      var elements = BigInt.one;
      for (var d = 0; d < nDims; d++) {
        final dim = data.getUint64(offset, Endian.little);
        offset += 8;
        elements *= BigInt.from(dim);
        if (elements > BigInt.from(1) << 62) {
          walkComplete = false;
          break;
        }
      }
      if (!walkComplete) break;
      offset += 4 + 8; // type u32 + offset u64
      totalElements += elements;
    }

    final quant =
        fileType == null ? null : GgufHeader.quantNameForFileType(fileType);
    return GgufHeader(
      version: version,
      tensorCount: tensorCount,
      metadataKvCount: kvCount,
      name: name,
      architecture: architecture,
      fileType: fileType,
      quant: quant,
      paramsB: walkComplete
          ? totalElements.toDouble() / 1000000000.0
          : null,
      tensorWalkComplete: walkComplete,
    );
  }

  static _ReadResult<String>? _readString(ByteData data, int offset) {
    if (offset + 8 > data.lengthInBytes) return null;
    final length = data.getUint64(offset, Endian.little);
    if (length > 1 << 20) return null; // a 1 MB key is not a key
    final start = offset + 8;
    if (start + length > data.lengthInBytes) return null;
    final bytes = Uint8List.sublistView(
      data,
      start,
      start + length.toInt(),
    );
    return _ReadResult(
      utf8.decode(bytes, allowMalformed: true),
      start + length.toInt(),
    );
  }

  /// Reads one metadata value of [type] at [offset]. Returns the decoded
  /// value (int / double / bool / String / null for arrays, which the
  /// scanner does not need) and the offset past it, or null on overrun.
  static _ReadResult<Object?>? _readValue(
    ByteData data,
    int offset,
    _GgufValueType type,
  ) {
    switch (type) {
      case _GgufValueType.uint8:
        if (offset + 1 > data.lengthInBytes) return null;
        return _ReadResult(data.getUint8(offset), offset + 1);
      case _GgufValueType.int8:
        if (offset + 1 > data.lengthInBytes) return null;
        return _ReadResult(data.getInt8(offset), offset + 1);
      case _GgufValueType.uint16:
        if (offset + 2 > data.lengthInBytes) return null;
        return _ReadResult(data.getUint16(offset, Endian.little), offset + 2);
      case _GgufValueType.int16:
        if (offset + 2 > data.lengthInBytes) return null;
        return _ReadResult(data.getInt16(offset, Endian.little), offset + 2);
      case _GgufValueType.uint32:
        if (offset + 4 > data.lengthInBytes) return null;
        return _ReadResult(data.getUint32(offset, Endian.little), offset + 4);
      case _GgufValueType.int32:
        if (offset + 4 > data.lengthInBytes) return null;
        return _ReadResult(data.getInt32(offset, Endian.little), offset + 4);
      case _GgufValueType.float32:
        if (offset + 4 > data.lengthInBytes) return null;
        return _ReadResult(data.getFloat32(offset, Endian.little), offset + 4);
      case _GgufValueType.bool:
        if (offset + 1 > data.lengthInBytes) return null;
        return _ReadResult(data.getUint8(offset) != 0, offset + 1);
      case _GgufValueType.string:
        return _readString(data, offset);
      case _GgufValueType.array:
        if (offset + 12 > data.lengthInBytes) return null;
        final elementCode = data.getUint32(offset, Endian.little);
        final elementType = _GgufValueType.fromCode(elementCode);
        if (elementType == null) return null;
        final count = data.getUint64(offset + 4, Endian.little);
        if (count > 100000) return null;
        var cursor = offset + 12;
        for (var i = 0; i < count; i++) {
          final element = _readValue(data, cursor, elementType);
          if (element == null) return null;
          cursor = element.nextOffset;
        }
        return _ReadResult(null, cursor);
      case _GgufValueType.uint64:
        if (offset + 8 > data.lengthInBytes) return null;
        return _ReadResult(data.getUint64(offset, Endian.little), offset + 8);
      case _GgufValueType.int64:
        if (offset + 8 > data.lengthInBytes) return null;
        return _ReadResult(data.getInt64(offset, Endian.little), offset + 8);
      case _GgufValueType.float64:
        if (offset + 8 > data.lengthInBytes) return null;
        return _ReadResult(data.getFloat64(offset, Endian.little), offset + 8);
    }
  }
}

class _ReadResult<T> {
  const _ReadResult(this.value, this.nextOffset);
  final T value;
  final int nextOffset;
}
