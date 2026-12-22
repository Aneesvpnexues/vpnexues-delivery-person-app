import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/screens/document_upload_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

Future<AppState> buildState(http.Client client) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final api = ApiClient(prefs, vault: MemoryVault(), httpClient: client);
  api.accessToken = 'test-access';
  return AppState(api);
}

const _key = 'partners/p1/documents/pan/single-test.jpg';
const _uploadUrl = 'http://localhost:8080/v1/documents/upload?key=$_key';

void main() {
  test('a list started before submission cannot restore stale documents', () async {
    final oldList = Completer<http.Response>();
    var listCalls = 0;
    final state = await buildState(MockClient((request) async {
      switch (request.url.path) {
        case '/api/v1/documents':
          listCalls++;
          if (listCalls == 1) return oldList.future;
          return jsonResponse(200, {
            'documents': [
              {'type': 'pan', 'status': 'in_review'},
            ],
            'missing': ['aadhaar'],
            'verifiedCount': 0,
            'requiredCount': 2,
          });
        case '/api/v1/documents/pan/upload-url':
          return jsonResponse(200, {'url': _uploadUrl, 'key': _key});
        case '/v1/documents/upload':
          return jsonResponse(200, {'ok': true});
        case '/api/v1/documents/pan/submit':
          return jsonResponse(201, {'type': 'pan', 'status': 'in_review'});
        default:
          return jsonResponse(500, {});
      }
    }));
    final pending = state.loadDocumentStatus();
    final rejected = expectLater(pending, throwsA(
      isA<ApiException>().having((e) => e.code, 'code', 'DOCUMENTS_CHANGED'),
    ));
    await state.uploadDocument(
      type: 'pan', bytes: Uint8List.fromList([1]), fileName: 'pan.jpg',
    );
    final current = await state.loadDocumentStatus();
    oldList.complete(jsonResponse(200, {
      'documents': [], 'missing': ['aadhaar', 'pan'],
      'verifiedCount': 0, 'requiredCount': 2,
    }));
    await rejected;
    expect(current.documents.single['type'], 'pan');
    expect(current.missing, ['aadhaar']);
    expect(listCalls, 2);
  });
  test('uploads and submits a document through the backend contract', () async {
    final calls = <String>[];
    Map<String, dynamic>? uploadUrlBody;
    Map<String, dynamic>? submitBody;
    Uint8List? uploadedBytes;
    final state = await buildState(
      MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/v1/documents/pan/upload-url') {
          calls.add('upload-url');
          uploadUrlBody = jsonDecode(request.body) as Map<String, dynamic>;
          return jsonResponse(200, {
            'url': _uploadUrl,
            'key': _key,
            'method': 'PUT',
            'headers': {'Content-Type': 'image/jpeg'},
          });
        }
        if (path == '/v1/documents/upload') {
          calls.add('upload-bytes');
          uploadedBytes = request.bodyBytes;
          return jsonResponse(200, {'ok': true});
        }
        if (path == '/api/v1/documents/pan/submit') {
          calls.add('submit');
          submitBody = jsonDecode(request.body) as Map<String, dynamic>;
          return jsonResponse(201, {
            'id': 'd1',
            'type': 'pan',
            'status': 'in_review',
          });
        }
        return jsonResponse(500, {
          'error': {'code': 'ERROR', 'message': 'Unexpected $path'},
        });
      }),
    );

    final result = await state.uploadDocument(
      type: 'pan',
      bytes: Uint8List.fromList([1, 2, 3, 4]),
      fileName: 'pan.jpg',
      number: 'ABCDE1234F',
      validUntil: DateTime(2030, 1, 2),
      consent: true,
    );

    expect(calls, ['upload-url', 'upload-bytes', 'submit']);
    expect(uploadUrlBody, {'contentType': 'image/jpeg', 'side': 'single'});
    expect(uploadedBytes, [1, 2, 3, 4]);
    expect(submitBody, {
      's3Keys': [_key],
      'number': 'ABCDE1234F',
      'validUntil': '2030-01-02',
      'consent': true,
    });
    expect(result['status'], 'in_review');
    expect(state.localDocuments, isEmpty);
  });

  test('resolves API-relative upload URLs against the API base', () {
    expect(
      ApiClient.resolveUploadUri(
        '/v1/documents/upload?key=abc',
        apiBaseUrl: 'https://example.com/api',
      ).toString(),
      'https://example.com/api/v1/documents/upload?key=abc',
    );
  });

  test(
    'key-only submit and cached status work when the backend has no upload URL',
    () async {
      var uploadByteCalls = 0;
      final state = await buildState(
        MockClient((request) async {
          final path = request.url.path;
          if (path == '/api/v1/documents/vehicle_insurance/upload-url') {
            return jsonResponse(200, {
              'unsupported': true,
              'uploadUrl': '',
              'url': '',
              'key': 'local/vehicle_insurance/test.jpg',
            });
          }
          if (path == '/api/v1/documents/vehicle_insurance/submit') {
            return jsonResponse(201, {
              'id': 'd1',
              'type': 'vehicle_insurance',
              'status': 'in_review',
            });
          }
          if (path == '/api/v1/documents') {
            return http.Response('', 403);
          }
          uploadByteCalls++;
          return jsonResponse(500, {});
        }),
      );

      final submitted = await state.uploadDocument(
        type: 'vehicle_insurance',
        bytes: Uint8List.fromList([1, 2, 3]),
        fileName: 'insurance.jpg',
      );
      expect(submitted['status'], 'in_review');
      expect(uploadByteCalls, 0);

      final status = await state.loadDocumentStatus();
      expect(status.documents.single['type'], 'vehicle_insurance');
      expect(status.documents.single['status'], 'in_review');
      expect(status.missing, isNot(contains('vehicle_insurance')));
      expect(status.missing, contains('aadhaar'));
      expect(status.requiredCount, 6);
    },
  );

  test('does not upload or submit when the upload URL request fails', () async {
    var otherCalls = 0;
    final state = await buildState(
      MockClient((request) async {
        if (request.url.path == '/api/v1/documents/pan/upload-url') {
          return jsonResponse(400, {
            'error': {
              'code': 'INVALID_FILE_TYPE',
              'message': 'Upload a JPG, PNG or PDF',
            },
          });
        }
        otherCalls++;
        return jsonResponse(200, {'ok': true});
      }),
    );

    state.saveLocalDocument(
      type: 'pan',
      bytes: Uint8List.fromList([1]),
      fileName: 'pan.jpg',
    );

    await expectLater(
      state.uploadDocument(
        type: 'pan',
        bytes: Uint8List.fromList([1]),
        fileName: 'pan.jpg',
      ),
      throwsA(isA<ApiException>()),
    );
    expect(otherCalls, 0);
    expect(state.localDocuments, isNotEmpty);
  });

  test('does not submit when the byte upload fails', () async {
    var submits = 0;
    final state = await buildState(
      MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/v1/documents/pan/upload-url') {
          return jsonResponse(200, {'url': _uploadUrl, 'key': _key});
        }
        if (path == '/v1/documents/upload') {
          return http.Response('', 500);
        }
        if (path == '/api/v1/documents/pan/submit') {
          submits++;
          return jsonResponse(201, {'status': 'in_review'});
        }
        return jsonResponse(500, {
          'error': {'code': 'ERROR', 'message': 'Unexpected $path'},
        });
      }),
    );

    await expectLater(
      state.uploadDocument(
        type: 'pan',
        bytes: Uint8List.fromList([1]),
        fileName: 'pan.jpg',
      ),
      throwsA(isA<ApiException>()),
    );
    expect(submits, 0);
  });

  test('rejects an oversized document before calling the API', () async {
    var calls = 0;
    final state = await buildState(
      MockClient((request) async {
        calls++;
        return jsonResponse(200, {});
      }),
    );

    await expectLater(
      state.uploadDocument(
        type: 'pan',
        bytes: Uint8List(AppState.maxDocumentBytes + 1),
        fileName: 'pan.jpg',
      ),
      throwsA(isA<ApiException>()),
    );
    expect(calls, 0);
  });

  testWidgets(
    'document screen shows a submit failure instead of a false success',
    (tester) async {
      final state = await buildState(
        MockClient((request) async {
          final path = request.url.path;
          if (path == '/api/v1/documents/pan/upload-url') {
            return jsonResponse(200, {'url': _uploadUrl, 'key': _key});
          }
          if (path == '/v1/documents/upload') {
            return jsonResponse(200, {'ok': true});
          }
          if (path == '/api/v1/documents/pan/submit') {
            return jsonResponse(400, {
              'error': {
                'code': 'CONSENT_REQUIRED',
                'message': 'Consent is required for e-KYC',
              },
            });
          }
          return jsonResponse(500, {
            'error': {'code': 'ERROR', 'message': 'Unexpected $path'},
          });
        }),
      );
      state.saveLocalDocument(
        type: 'pan',
        bytes: base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
        ),
        fileName: 'pan.png',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: DocumentUploadScreen(state: state, type: 'pan'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('SAVE DOCUMENT'));
      await tester.pumpAndSettle();

      expect(find.text('Consent is required for e-KYC'), findsOneWidget);
      expect(find.byType(DocumentUploadScreen), findsOneWidget);
    },
  );

  testWidgets(
    'an uploaded document thumbnail opens its preview, not the picker',
    (tester) async {
      final state = await buildState(
        MockClient((request) async {
          fail(
            'Previewing a cached document should not make a request: ${request.method} ${request.url.path}',
          );
        }),
      );
      final bytes = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
      );
      state.documentPreviews['vehicle_insurance'] = bytes;

      await tester.pumpWidget(
        MaterialApp(
          home: DocumentUploadScreen(
            state: state,
            type: 'vehicle_insurance',
            existing: {'status': 'in_review'},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Submitted · in_review'), findsOneWidget);
      await tester.tap(find.textContaining('Submitted · in_review'));
      await tester.pumpAndSettle();

      expect(find.text('Close preview'), findsOneWidget);
      expect(find.text('Choose how to add your document'), findsNothing);
    },
  );

  testWidgets(
    'remote document removal is not reported as successful without a delete API',
    (tester) async {
      var deleteRequests = 0;
      final state = await buildState(
        MockClient((request) async {
          if (request.method == 'DELETE') deleteRequests++;
          return jsonResponse(200, {'ok': true});
        }),
      );
      state.documentPreviews['aadhaar'] = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: DocumentUploadScreen(
            state: state,
            type: 'aadhaar',
            existing: {'id': 'doc-1', 'status': 'in_review'},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Delete document'), findsNothing);
      await tester.tap(find.byTooltip('About document removal'));
      await tester.pumpAndSettle();

      expect(deleteRequests, 0);
      expect(find.byType(DocumentUploadScreen), findsOneWidget);
      expect(
        find.text('Submitted documents cannot be removed in the app. Contact support for help.'),
        findsOneWidget,
      );
    },
  );
}
