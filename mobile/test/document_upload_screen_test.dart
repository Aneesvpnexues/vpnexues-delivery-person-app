import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/screens/document_upload_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

class FakeXFile extends XFile {
  FakeXFile(this.bytes, {required String name})
    : super.fromData(bytes, name: name);

  final Uint8List bytes;

  @override
  Future<Uint8List> readAsBytes() async => bytes;
}

Future<AppState> buildState(http.Client client) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return AppState(ApiClient(prefs, vault: MemoryVault(), httpClient: client));
}

Widget app(
  AppState state, {
  DocumentImagePicker? picker,
  String type = 'vehicle_rc',
}) {
  return MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: ElevatedButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => DocumentUploadScreen(
                  state: state,
                  type: type,
                  picker: picker,
                ),
              ),
            ),
            child: const Text('OPEN'),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('gallery cancellation does not mark document uploaded', (
    tester,
  ) async {
    final calls = <String>[];
    final state = await buildState(
      MockClient((request) async {
        calls.add(request.method);
        return jsonResponse(500, {
          'error': {'code': 'UNEXPECTED', 'message': 'no'},
        });
      }),
    );

    await tester.pumpWidget(app(state, picker: (_) async => null));
    await tester.tap(find.text('OPEN'));
    await tester.pumpAndSettle();

    expect(find.text('Not selected'), findsOneWidget);
    await tester.tap(find.text('Choose photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose from Gallery'));
    await tester.pumpAndSettle();

    expect(find.text('Not selected'), findsOneWidget);
    expect(find.text('Choose a photo of the document first'), findsNothing);
    expect(calls, isEmpty);
  });

  testWidgets('camera cancellation does not mark document uploaded', (
    tester,
  ) async {
    final state = await buildState(
      MockClient((_) async => jsonResponse(500, {})),
    );
    await tester.pumpWidget(app(state, picker: (_) async => null));
    await tester.tap(find.text('OPEN'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Choose photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Take Photo'));
    await tester.pumpAndSettle();

    expect(find.text('Not selected'), findsOneWidget);
  });

  testWidgets('upload failure keeps selected file and allows retry', (
    tester,
  ) async {
    var presignCalls = 0;
    var uploadCalls = 0;
    final state = await buildState(
      MockClient((request) async {
        final path = request.url.path.replaceFirst(RegExp(r'^/api(?=/v1/)'), '');
        if (path == '/v1/documents/vehicle_rc/upload-url') {
          presignCalls++;
          return jsonResponse(200, {
            'url': 'http://localhost:8080/v1/documents/upload?key=partners%2Fp1%2Fdocuments%2Fvehicle_rc%2Fsingle.jpg',
            'key': 'partners/p1/documents/vehicle_rc/single.jpg',
          });
        }
        if (path == '/v1/documents/upload') {
          uploadCalls++;
          if (uploadCalls == 1) {
            return http.Response('fail', 500);
          }
          return jsonResponse(200, {'ok': true});
        }
        if (path == '/v1/documents/vehicle_rc/submit') {
          return jsonResponse(201, {'status': 'in_review'});
        }
        return jsonResponse(404, {
          'error': {'code': 'NOT_FOUND', 'message': 'no'},
        });
      }),
    );
    final file = FakeXFile(Uint8List.fromList([1, 2, 3, 4]), name: 'rc.jpg');

    await tester.pumpWidget(app(state, picker: (_) async => file));
    await tester.tap(find.text('OPEN'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose from Gallery'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('SUBMIT FOR REVIEW'));
    await tester.tap(find.text('SUBMIT FOR REVIEW'));
    await tester.pumpAndSettle();

    expect(find.text('Failed'), findsOneWidget);
    expect(find.textContaining('Could not upload the file'), findsOneWidget);
    expect(find.text('Choose photo'), findsNothing);

    await tester.tap(find.text('SUBMIT FOR REVIEW'));
    await tester.pumpAndSettle();

    expect(presignCalls, 2);
    expect(uploadCalls, 2);
    expect(find.byType(DocumentUploadScreen), findsNothing);
  });

  testWidgets('successful mocked upload only completes after submit response', (
    tester,
  ) async {
    final events = <String>[];
    final state = await buildState(
      MockClient((request) async {
        final path = request.url.path.replaceFirst(RegExp(r'^/api(?=/v1/)'), '');
        if (path == '/v1/documents/vehicle_rc/upload-url') {
          events.add('presign');
          return jsonResponse(200, {
            'url': 'http://localhost:8080/v1/documents/upload?key=partners%2Fp1%2Fdocuments%2Fvehicle_rc%2Fsingle.jpg',
            'key': 'partners/p1/documents/vehicle_rc/single.jpg',
          });
        }
        if (path == '/v1/documents/upload') {
          events.add('upload');
          return jsonResponse(200, {'ok': true});
        }
        if (path == '/v1/documents/vehicle_rc/submit') {
          events.add('submit');
          return jsonResponse(201, {'status': 'in_review'});
        }
        return jsonResponse(404, {
          'error': {'code': 'NOT_FOUND', 'message': 'no'},
        });
      }),
    );
    final file = FakeXFile(Uint8List.fromList([1, 2, 3]), name: 'rc.png');

    await tester.pumpWidget(app(state, picker: (_) async => file));
    await tester.tap(find.text('OPEN'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose from Gallery'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SUBMIT FOR REVIEW'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(events, ['presign', 'upload', 'submit']);
    await tester.pumpAndSettle();
    expect(find.byType(DocumentUploadScreen), findsNothing);
  });
}
