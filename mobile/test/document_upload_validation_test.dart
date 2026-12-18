import 'package:flutter_test/flutter_test.dart';

import 'package:vpnexues_partner/screens/document_upload_screen.dart';

void main() {
  test('KYC images above the advertised 10 MB limit are rejected', () {
    expect(documentImageError(maxDocumentUploadBytes), isNull);
    expect(
      documentImageError(maxDocumentUploadBytes + 1),
      'Choose an image of 10 MB or less',
    );
  });

  test('document content type is inferred from supported image names', () {
    expect(documentContentTypeForName('rc.jpg'), 'image/jpeg');
    expect(documentContentTypeForName('rc.jpeg'), 'image/jpeg');
    expect(documentContentTypeForName('rc.png'), 'image/png');
    expect(documentContentTypeForName('rc.pdf'), isNull);
  });
}
