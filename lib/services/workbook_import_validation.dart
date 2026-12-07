// lib/services/workbook_import_validation.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Validation for custom-workbook imports (QA-A6 / RT-C3).
//
// The FilePicker dialog's `allowedExtensions: ['pdf']` is only a picker
// hint: a picked path was never validated in code, so a renamed non-PDF, a
// traversal name, or a duplicate silently overwriting the existing file all
// sailed through to `File.copy`. These pure helpers are the in-code guard;
// `CustomWorkbookScreen` calls them before the copy. This file never touches
// a file itself — and it deliberately does NOT touch the copy: the
// non-atomic copy is X-M8, owned by the data-layer lane.

import 'dart:io';

import 'package:path/path.dart' as p;

/// Largest workbook import accepted: 50 MB. NA literature PDFs are a few
/// MB; 50 MB leaves ample headroom for a scanned packet while refusing a
/// multi-hundred-MB mis-pick before it is copied into app storage.
const int maxWorkbookImportBytes = 50 * 1024 * 1024;

/// First bytes of every PDF file: the `%PDF-` magic header (RT-C3).
const List<int> pdfMagicHeader = [0x25, 0x50, 0x44, 0x46, 0x2D];

/// Why a workbook import was refused.
enum WorkbookImportRejection {
  /// The picked name is not a plain `.pdf` file name (traversal, control
  /// characters, wrong/missing extension).
  badFileName,

  /// The first bytes are not the `%PDF-` header — a renamed non-PDF.
  notPdf,

  /// The file exceeds [maxWorkbookImportBytes].
  tooLarge,
}

/// Returns the file name to store, or null when the picked name must be
/// rejected. The check is on the name as picked, not on its basename: a
/// separator in the name is a traversal attempt, not a name to strip.
String? sanitizeWorkbookFileName(String rawName) {
  if (rawName.isEmpty) return null;
  // Any separator means the picker handed back a path, not a name.
  if (rawName.contains('/') || rawName.contains('\\')) return null;
  if (rawName == '.' || rawName == '..') return null;
  // Control characters cannot appear in a file the picker legitimately
  // returns, and would smuggle odd bytes into the stored entry.
  if (rawName.codeUnits.any((c) => c < 0x20 || c == 0x7f)) return null;
  // The extension rule lives here, not only in the picker dialog: the
  // dialog's filter is a hint the user (or a crafted path) can bypass.
  if (p.extension(rawName).toLowerCase() != '.pdf') return null;
  // A bare '.pdf' has no stem to store under.
  if (p.basenameWithoutExtension(rawName).isEmpty) return null;
  return rawName;
}

/// True when [firstBytes] start with the `%PDF-` magic header. Shorter
/// inputs (an empty or truncated file) are not PDFs.
bool hasPdfHeader(List<int> firstBytes) {
  if (firstBytes.length < pdfMagicHeader.length) return false;
  for (var i = 0; i < pdfMagicHeader.length; i++) {
    if (firstBytes[i] != pdfMagicHeader[i]) return false;
  }
  return true;
}

/// Validates a picked workbook before it is copied. Returns null when the
/// import may proceed. [firstBytes] is the file's first
/// [pdfMagicHeader.length] bytes (fewer for a truncated file); the whole
/// file is never loaded to check its header.
WorkbookImportRejection? validateWorkbookImport({
  required String fileName,
  required int fileSizeBytes,
  required List<int> firstBytes,
}) {
  if (sanitizeWorkbookFileName(fileName) == null) {
    return WorkbookImportRejection.badFileName;
  }
  if (fileSizeBytes > maxWorkbookImportBytes) {
    return WorkbookImportRejection.tooLarge;
  }
  if (!hasPdfHeader(firstBytes)) {
    return WorkbookImportRejection.notPdf;
  }
  return null;
}

/// Destination path for a validated import inside [dir].
///
/// A duplicate name must not silently overwrite the workbook already
/// stored under it: the first collision becomes `name (2).pdf`, then
/// `name (3).pdf`, and so on. The stored entry's name is the basename of
/// the returned path.
String resolveWorkbookDestPath(Directory dir, String fileName) {
  var candidate = p.join(dir.path, fileName);
  if (!File(candidate).existsSync()) return candidate;
  final stem = p.basenameWithoutExtension(fileName);
  final ext = p.extension(fileName);
  var n = 2;
  while (true) {
    candidate = p.join(dir.path, '$stem ($n)$ext');
    if (!File(candidate).existsSync()) return candidate;
    n++;
  }
}
