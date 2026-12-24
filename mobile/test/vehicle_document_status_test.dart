import 'package:flutter_test/flutter_test.dart';
import 'package:vpnexues_partner/screens/docs_screen.dart';

void main() {
  test('vehicle document statuses reflect the server verification state', () {
    expect(
      DocsScreen.pillFor({'type': 'vehicle_rc', 'status': 'in_review'}).$1,
      'In review',
    );
    expect(
      DocsScreen.pillFor({'type': 'vehicle_insurance', 'status': 'verified'})
          .$1,
      'Verified',
    );
    expect(
      DocsScreen.pillFor({'type': 'vehicle_rc', 'status': 'rejected'}).$1,
      'Re-upload',
    );
  });
}
