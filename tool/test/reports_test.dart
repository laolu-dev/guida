// Needs the local emulator. Checks that the rules accept what the app sends.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guida/data/app_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final host = Platform.environment['FIRESTORE_EMULATOR_HOST']!;
  const root = 'projects/demo-guida/databases/(default)/documents';

  /// Without any sign-in, like the app.
  Future<int> create(String id, Map<String, Object?> report) async {
    final http = HttpClient();
    final request = await http.postUrl(Uri.http(host, '/v1/$root:commit'));
    request.headers.contentType = ContentType.json;
    request.write(
      jsonEncode({
        'writes': [
          {
            'update': {
              'name': '$root/reports/$id',
              'fields': {
                for (final MapEntry(:key, :value) in report.entries)
                  key: {
                    key == 'createdAt' ? 'timestampValue' : 'stringValue':
                        value,
                  },
              },
            },
            'updateTransforms': [
              {'fieldPath': 'sentAt', 'setToServerValue': 'REQUEST_TIME'},
            ],
          },
        ],
      }),
    );
    final response = await request.close();
    await response.drain<void>();
    http.close();
    return response.statusCode;
  }

  test('the rules accept every report once', () async {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(
          await SharedPreferences.getInstance(),
        ),
      ],
    );
    addTearDown(container.dispose);
    final outbox = container.read(reportOutboxProvider.notifier);
    for (final kind in ReportKind.values) {
      outbox
        ..add(kind, placeId: 'civil-office', routeId: 'from-sees-cabin')
        ..add(kind, placeId: 'moremi', note: 'é😀' * 400)
        ..add(kind, note: 'A shop');
    }
    final reports = container.read(reportOutboxProvider);
    expect(reports, hasLength(15));
    for (final stored in reports) {
      final report = jsonDecode(stored) as Map<String, Object?>;
      final id = report.remove('id')! as String;
      expect(await create(id, report), 200, reason: stored);
      expect(await create(id, report), 403, reason: 'sent twice');
    }
  });
}
