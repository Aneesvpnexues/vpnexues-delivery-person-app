import 'package:flutter_test/flutter_test.dart';
import 'package:vpnexues_partner/core/document_status.dart';

void main() {
  test('accepts a confirmed empty document list', () {
    final status = DocumentStatus.parse({
      'documents': [],
      'missing': [],
      'verifiedCount': 0,
      'requiredCount': 6,
    });
    expect(status.documents, isEmpty);
    expect(status.missing, isEmpty);
    expect(status.verifiedCount, 0);
    expect(status.requiredCount, 6);
  });

  test('preserves server records and leaves absent counts unknown', () {
    final status = DocumentStatus.parse({
      'documents': [
        {'type': 'pan', 'status': 'in_review'},
      ],
      'missing': ['aadhaar'],
    });
    expect(status.documents.single['status'], 'in_review');
    expect(status.missing, ['aadhaar']);
    expect(status.verifiedCount, isNull);
    expect(status.requiredCount, isNull);
  });

  test('rejects malformed responses instead of treating them as empty', () {
    for (final value in [
      null,
      '',
      [],
      {},
      {'documents': []},
      {
        'documents': [null],
        'missing': [],
      },
      {
        'documents': [],
        'missing': [null],
      },
      {'documents': [], 'missing': [], 'verifiedCount': -1},
    ]) {
      expect(() => DocumentStatus.parse(value), throwsFormatException);
    }
  });
}
