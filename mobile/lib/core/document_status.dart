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

  /// Required document types enforced by the partner backend.
  static const List<String> requiredTypes = [
    'aadhaar',
    'pan',
    'driving_licence',
    'vehicle_rc',
    'vehicle_insurance',
    'selfie',
  ];

  /// Bicycles do not need a licence, RC or vehicle insurance.
  static const List<String> bicycleRequiredTypes = ['aadhaar', 'pan', 'selfie'];

  static List<String> requiredTypesForVehicle(String? vehicleType) =>
      vehicleType == 'bicycle' ? bicycleRequiredTypes : requiredTypes;

  /// Builds a status view from documents this device submitted successfully.
  /// Used only when the server cannot list documents after a submission.
  factory DocumentStatus.fromLocalCache(
    List<Map<String, dynamic>> cached, {
    String? vehicleType,
  }) {
    final docs = cached
        .where(
          (d) =>
              d['type'] is String && (d['type'] as String).trim().isNotEmpty,
        )
        .map((d) => Map<String, dynamic>.from(d))
        .toList();
    final present = docs.map((d) => (d['type'] as String).trim()).toSet();
    final required = requiredTypesForVehicle(vehicleType);
    final missing = required.where((t) => !present.contains(t)).toList();
    final verified = docs
        .where((d) => '${d['status'] ?? ''}'.toLowerCase() == 'verified')
        .length;
    return DocumentStatus._(docs, missing, verified, required.length);
  }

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
