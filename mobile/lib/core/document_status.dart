/// The document-list contract returned by GET /v1/documents.
/// Missing counts remain unknown for older servers.
class DocumentStatus {
  const DocumentStatus._(
    this.documents,
    this.missing,
    this.verifiedCount,
    this.requiredCount,
  );

  final List<Map<String, dynamic>> documents;
  final List<String> missing;
  final int? verifiedCount;
  final int? requiredCount;

  factory DocumentStatus.parse(dynamic value) {
    if (value is! Map ||
        value['documents'] is! List ||
        value['missing'] is! List) {
      throw const FormatException('Invalid document status response');
    }
    final docs = value['documents'] as List;
    final missing = value['missing'] as List;
    if (docs.any(
          (d) =>
              d is! Map ||
              d['type'] is! String ||
              (d['type'] as String).isEmpty,
        ) ||
        missing.any((t) => t is! String || t.isEmpty)) {
      throw const FormatException('Invalid document status response');
    }
    int? count(dynamic v) {
      if (v == null) return null;
      final n = v is int ? v : int.tryParse('$v');
      if (n == null || n < 0) {
        throw const FormatException('Invalid document count');
      }
      return n;
    }

    final verified = count(value['verifiedCount']);
    final required = count(value['requiredCount']);
    return DocumentStatus._(
      docs.map((d) => Map<String, dynamic>.from(d as Map)).toList(),
      missing.cast<String>().toList(),
      verified,
      required,
    );
  }
}
