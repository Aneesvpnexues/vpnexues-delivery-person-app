import 'package:flutter_test/flutter_test.dart';
import 'package:vpnexues_partner/core/format.dart';

void main() {
  test('scalarText normalizes string and serialized citext values', () {
    expect(scalarText('partner@example'), 'partner@example');
    expect(
      scalarText({
        'type': 'citext',
        'value': {'value': 'partner@example'},
      }),
      'partner@example',
    );
    expect(scalarText({'type': 'citext'}), isEmpty);
  });
}
