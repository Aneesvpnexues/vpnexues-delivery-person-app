import 'package:flutter_test/flutter_test.dart';
import 'package:vpnexues_partner/models/verification_models.dart';

void main() {
  test(
    'computes progress from required server types, not all stored records',
    () {
      final snapshot = VerificationSnapshot.fromJson({
        'documents': [
          {'type': 'aadhaar', 'status': 'verified'},
          {'type': 'pan', 'status': 'in_review'},
          {'type': 'police_verification', 'status': 'verified'},
        ],
        'requiredDocuments': ['aadhaar', 'pan', 'selfie'],
        'verifiedCount': 2,
        'requiredCount': 3,
        'missing': ['selfie'],
      });

      expect(snapshot.requiredCount, 3);
      expect(snapshot.verifiedCount, 1);
      expect(snapshot.inReviewCount, 1);
      expect(snapshot.actionCount, 1);
      expect(snapshot.progress, closeTo(1 / 3, .001));
      expect(snapshot.requiredDocuments.last.displayStatus, 'missing');
      expect(snapshot.additionalDocuments.single.type, 'police_verification');
      expect(snapshot.hasCountMismatch, isFalse);
    },
  );

  test('zero requirements never reports fabricated complete progress', () {
    final snapshot = VerificationSnapshot.fromJson({
      'documents': [],
      'requiredDocuments': [],
      'verifiedCount': 0,
      'requiredCount': 0,
      'missing': [],
    });

    expect(snapshot.requirementsKnown, isTrue);
    expect(snapshot.progress, 0);
    expect(snapshot.hasCountMismatch, isFalse);
  });

  test('supports legacy response by reconstructing requirements from missing and records', () {
    final snapshot = VerificationSnapshot.fromJson({
      'documents': [
        {
          'type': 'pan',
          'status': 'rejected',
          'rejectionReason': 'Image is not clear',
        },
      ],
      'missing': ['aadhaar'],
      'verifiedCount': 0,
      'requiredCount': 2,
    });

    expect(snapshot.requirementsKnown, isTrue);
    expect(snapshot.requiredTypes, ['aadhaar', 'pan']);
    expect(snapshot.actionCount, 2);
    expect(snapshot.hasCountMismatch, isFalse);
  });

  test('unknown status stays unknown and cannot be treated as verified', () {
    final document = VerificationDocument.fromJson({
      'type': 'passport',
      'status': 'future_backend_state',
      'submittedAt': 'not-a-date',
    });

    expect(document.displayStatus, 'future_backend_state');
    expect(document.needsAction, isTrue);
    expect(document.canSubmit, isFalse);
    expect(document.submittedAt, isNull);
  });

  test('date-past display state is expired without changing stored status', () {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final date =
        '${yesterday.year.toString().padLeft(4, '0')}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}';
    final document = VerificationDocument.fromJson({
      'type': 'driving_licence',
      'status': 'verified',
      'validUntil': date,
    });

    expect(document.status, 'verified');
    expect(document.displayStatus, 'expired');
    expect(document.needsAction, isTrue);
    expect(document.canSubmit, isTrue);
  });

  test(
    'malformed document collection is rejected instead of implying success',
    () {
      expect(
        () => VerificationSnapshot.fromJson({'requiredDocuments': []}),
        throwsFormatException,
      );
    },
  );
}
