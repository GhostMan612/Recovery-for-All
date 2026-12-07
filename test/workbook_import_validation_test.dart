// test/workbook_import_validation_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Tests for QA-A6 (workbook filename guard) + RT-C3 (workbook content
// validation on import). The validators are pure functions over the picked
// name, size, and first bytes; `CustomWorkbookScreen._import` calls them
// before the copy, so a rejection here is a rejection before any file is
// written. There is no widget test driving the picker itself: `FilePicker`
// is a platform channel with no host-side fake, and no workbook test file
// existed before this one.
//
// Run: flutter test test/workbook_import_validation_test.dart

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/services/workbook_import_validation.dart';

void main() {
  group('sanitizeWorkbookFileName (QA-A6)', () {
    test('a plain .pdf name passes through unchanged', () {
      expect(sanitizeWorkbookFileName('Step Working Guide.pdf'),
          'Step Working Guide.pdf');
      expect(sanitizeWorkbookFileName('Guide.PDF'), 'Guide.PDF');
    });

    test('traversal input is rejected, not stripped', () {
      // `basename` would silently turn these into a safe name; the guard
      // rejects them outright so a traversal-shaped pick never reaches
      // the copy.
      expect(sanitizeWorkbookFileName('../evil.pdf'), isNull);
      expect(sanitizeWorkbookFileName('..\\evil.pdf'), isNull);
      expect(sanitizeWorkbookFileName('/etc/passwd.pdf'), isNull);
      expect(sanitizeWorkbookFileName('subdir/guide.pdf'), isNull);
      expect(sanitizeWorkbookFileName('..'), isNull);
      expect(sanitizeWorkbookFileName('.'), isNull);
    });

    test('control characters are rejected', () {
      expect(sanitizeWorkbookFileName('bad\u0001name.pdf'), isNull);
      expect(sanitizeWorkbookFileName('bad\u007fname.pdf'), isNull);
      expect(sanitizeWorkbookFileName('bad\nname.pdf'), isNull);
    });

    test('extension bypass is rejected in code, not only in the picker', () {
      // The picker dialog's `allowedExtensions: ['pdf']` is only a hint;
      // a picked path with a crafted extension must fail here.
      expect(sanitizeWorkbookFileName('notes.txt'), isNull);
      expect(sanitizeWorkbookFileName('notes.pdf.exe'), isNull);
      expect(sanitizeWorkbookFileName('notes'), isNull);
      expect(sanitizeWorkbookFileName('notes.pdf '), isNull);
      expect(sanitizeWorkbookFileName('.pdf'), isNull,
          reason: 'a bare extension has no stem to store under');
      expect(sanitizeWorkbookFileName(''), isNull);
    });

    test('a double-dot stem with no separator is a safe name, not traversal',
        () {
      expect(sanitizeWorkbookFileName('my..file.pdf'), 'my..file.pdf');
    });
  });

  group('hasPdfHeader (RT-C3)', () {
    test('a real PDF header is accepted', () {
      expect(hasPdfHeader('%PDF-1.7\n%...'.codeUnits), isTrue);
      expect(hasPdfHeader([0x25, 0x50, 0x44, 0x46, 0x2D]), isTrue);
    });

    test('a renamed non-PDF is rejected', () {
      expect(hasPdfHeader('Hello, world!'.codeUnits), isFalse);
      expect(hasPdfHeader('PK\x03\x04'.codeUnits), isFalse,
          reason: 'a renamed ZIP is not a PDF');
      expect(hasPdfHeader('%PDX-1.7'.codeUnits), isFalse);
    });

    test('a truncated or empty file is rejected', () {
      expect(hasPdfHeader(<int>[]), isFalse);
      expect(hasPdfHeader('%PDF'.codeUnits), isFalse);
    });
  });

  group('validateWorkbookImport (QA-A6 + RT-C3)', () {
    const pdfHeader = [0x25, 0x50, 0x44, 0x46, 0x2D, 0x31, 0x2E, 0x37];

    test('a real PDF still imports', () {
      expect(
        validateWorkbookImport(
          fileName: 'Step Working Guide.pdf',
          fileSizeBytes: 1024,
          firstBytes: pdfHeader,
        ),
        isNull,
      );
    });

    test('a renamed non-PDF is rejected before the copy', () {
      expect(
        validateWorkbookImport(
          fileName: 'notes.pdf',
          fileSizeBytes: 1024,
          firstBytes: 'Hello, world!'.codeUnits,
        ),
        WorkbookImportRejection.notPdf,
      );
    });

    test('a traversal name is rejected before the copy', () {
      expect(
        validateWorkbookImport(
          fileName: '../evil.pdf',
          fileSizeBytes: 1024,
          firstBytes: pdfHeader,
        ),
        WorkbookImportRejection.badFileName,
      );
    });

    test('an over-cap file is rejected before the copy', () {
      expect(
        validateWorkbookImport(
          fileName: 'big.pdf',
          fileSizeBytes: maxWorkbookImportBytes + 1,
          firstBytes: pdfHeader,
        ),
        WorkbookImportRejection.tooLarge,
      );
      expect(
        validateWorkbookImport(
          fileName: 'big.pdf',
          fileSizeBytes: maxWorkbookImportBytes,
          firstBytes: pdfHeader,
        ),
        isNull,
        reason: 'exactly at the cap is allowed',
      );
    });
  });

  group('resolveWorkbookDestPath (QA-A6 duplicate names)', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('workbook_dest_test');
    });

    tearDown(() async {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });

    test('a fresh name resolves unchanged', () {
      expect(resolveWorkbookDestPath(dir, 'guide.pdf').endsWith('guide.pdf'),
          isTrue);
    });

    test('a duplicate name does not overwrite the existing file', () async {
      final first = resolveWorkbookDestPath(dir, 'guide.pdf');
      await File(first).writeAsString('original');
      final second = resolveWorkbookDestPath(dir, 'guide.pdf');
      expect(second, isNot(first));
      expect(second.endsWith('guide (2).pdf'), isTrue);
      await File(second).writeAsString('second');
      expect(resolveWorkbookDestPath(dir, 'guide.pdf')
          .endsWith('guide (3).pdf'), isTrue);
      // The original is untouched by the resolution.
      expect(await File(first).readAsString(), 'original');
    });
  });
}
