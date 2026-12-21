import '../core/format.dart';

/// Immutable partner-facing document record parsed from GET /v1/documents.
class VerificationDocument {
  const VerificationDocument({
    required this.type,
    required this.status,
    this.id,
    this.numberMasked,
    this.fileUrl,
    this.submittedAt,
    this.reviewedAt,
    this.validUntil,
    this.rejectionReason,
    this.expiringSoon = false,
    this.isMissing = false,
  });

  final String type;
  final String status;
  final String? id;
  final String? numberMasked;
  final String? fileUrl;
  final DateTime? submittedAt;
  final DateTime? reviewedAt;
  final DateTime? validUntil;
  final String? rejectionReason;
  final bool expiringSoon;
  final bool isMissing;

  bool get dateExpired {
    final expiry = validUntil;
    if (expiry == null) return false;
    final now = DateTime.now();
    return DateTime(
      expiry.year,
      expiry.month,
      expiry.day,
    ).isBefore(DateTime(now.year, now.month, now.day));
  }

  /// Date-derived state is presentation only. Backend KYC remains authoritative.
  String get displayStatus {
    if (isMissing) return 'missing';
    if (dateExpired && status == 'verified') return 'expired';
    return status;
  }

  bool get isExpiringSoon {
    if (dateExpired) return false;
    if (expiringSoon) return true;
    final expiry = validUntil;
    if (expiry == null || status != 'verified') return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return !expiry.isBefore(today) &&
        expiry.isBefore(today.add(const Duration(days: 30)));
  }

  bool get needsAction => switch (displayStatus) {
    'missing' || 'pending_upload' || 'rejected' || 'expired' => true,
    'verified' => isExpiringSoon,
    // Unknown server states are never presented as successful verification.
    'in_review' => false,
    _ => true,
  };

  bool get canSubmit => switch (displayStatus) {
    'missing' || 'pending_upload' || 'rejected' || 'expired' => true,
    'verified' => isExpiringSoon,
    _ => false,
  };

  factory VerificationDocument.fromJson(Map<String, dynamic> json) {
    final type = asString(json['type']).trim();
    if (type.isEmpty) throw const FormatException('Document type is missing');
    return VerificationDocument(
      type: type,
      status: asString(json['status'], 'unknown').trim().toLowerCase(),
      id: _optionalString(json['id']),
      numberMasked: _optionalString(json['numberMasked']),
      fileUrl: _optionalString(
        json['fileUrl'] ?? json['file_url'] ?? json['url'],
      ),
      submittedAt: _parseDate(json['submittedAt']),
      reviewedAt: _parseDate(json['reviewedAt']),
      validUntil: _parseDate(json['validUntil']),
      rejectionReason: _optionalString(json['rejectionReason']),
      expiringSoon: asBool(json['expiringSoon']),
    );
  }

  static String? _optionalString(dynamic value) {
    if (value == null) return null;
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  static DateTime? _parseDate(dynamic value) {
    if (value is! String || value.trim().isEmpty) return null;
    return DateTime.tryParse(value)?.toLocal();
  }
}

/// A validated snapshot of the existing GET /v1/documents contract.
class VerificationSnapshot {
  VerificationSnapshot._({
    required this.documents,
    required this.requiredTypes,
    required this.reportedVerifiedCount,
    required this.reportedRequiredCount,
    required this.requirementsKnown,
  });

  final List<VerificationDocument> documents;
  final List<String> requiredTypes;
  final int? reportedVerifiedCount;
  final int? reportedRequiredCount;
  final bool requirementsKnown;

  factory VerificationSnapshot.fromJson(Map<String, dynamic> json) {
    final rawDocs = json['documents'];
    if (rawDocs is! List) {
      throw const FormatException(
        'Document response is missing its documents list',
      );
    }
    final docs = <VerificationDocument>[];
    for (final item in rawDocs) {
      if (item is Map) {
        try {
          docs.add(
            VerificationDocument.fromJson(Map<String, dynamic>.from(item)),
          );
        } on FormatException {
          // Ignore malformed individual records but keep the snapshot visible.
        }
      }
    }

    final rawRequired = json['requiredDocuments'];
    final validRequiredList =
        rawRequired is List && rawRequired.every((value) => value is String);
    final required = <String>[];
    if (rawRequired is List) {
      for (final value in rawRequired) {
        if (value is! String) continue;
        final type = value.trim();
        if (type.isNotEmpty && !required.contains(type)) required.add(type);
      }
    } else {
      final rawMissing = json['missing'];
      if (rawRequired == null && rawMissing is List) {
        for (final value in rawMissing) {
          if (value is! String) continue;
          final type = value.trim();
          if (type.isNotEmpty && !required.contains(type)) required.add(type);
        }
      }
      if (rawRequired == null) {
        for (final doc in docs) {
          if (!required.contains(doc.type)) required.add(doc.type);
        }
      }
    }

    return VerificationSnapshot._(
      documents: List.unmodifiable(docs),
      requiredTypes: List.unmodifiable(required),
      reportedVerifiedCount: _optionalInt(json['verifiedCount']),
      reportedRequiredCount: _optionalInt(json['requiredCount']),
      requirementsKnown:
          validRequiredList ||
          (rawRequired == null &&
              (required.isNotEmpty ||
                  _optionalInt(json['requiredCount']) == 0)),
    );
  }

  Map<String, VerificationDocument> get _byType {
    final map = <String, VerificationDocument>{};
    for (final document in documents) {
      map.putIfAbsent(document.type, () => document);
    }
    return map;
  }

  List<VerificationDocument> get requiredDocuments => [
    for (final type in requiredTypes)
      _byType[type] ??
          VerificationDocument(type: type, status: 'missing', isMissing: true),
  ];

  List<VerificationDocument> get additionalDocuments => documents
      .where((document) => !requiredTypes.contains(document.type))
      .toList(growable: false);

  int get verifiedCount => requiredDocuments
      .where((document) => document.displayStatus == 'verified')
      .length;

  int get inReviewCount => requiredDocuments
      .where((document) => document.displayStatus == 'in_review')
      .length;

  int get actionCount =>
      requiredDocuments.where((document) => document.needsAction).length;

  int get requiredCount => requiredTypes.length;

  double get progress => requiredCount == 0
      ? 0
      : (verifiedCount / requiredCount).clamp(0, 1).toDouble();

  bool get hasCountMismatch =>
      (reportedRequiredCount != null &&
          reportedRequiredCount != requiredCount) ||
      (reportedVerifiedCount != null &&
          reportedVerifiedCount !=
              documents
                  .where((document) => document.status == 'verified')
                  .length);

  static int? _optionalInt(dynamic value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }
}
