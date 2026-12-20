import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:guida/app.dart';
import 'package:guida/core/routing/router.dart';
import 'package:guida/data/app_storage.dart';
import 'package:guida/data/catalogue_repository.dart';
import 'package:guida/data/catalogue_source.dart';
import 'package:guida/data/location_service.dart';
import 'package:guida/data/report_sender.dart';
import 'package:guida/data/screen_awake.dart';
import 'package:guida/domain/campus_map.dart';
import 'package:guida/domain/catalogue_parser.dart';
import 'package:guida/domain/place.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../tool/src/publishing.dart' show documentsFor;

Object? readJson(String path) => jsonDecode(File(path).readAsStringSync());

final CampusData campusData = (
  catalogue: CatalogueParser().parse(readJson('assets/data/catalogue.json')),
  map: CampusMap.fromJson(readJson('assets/data/campus_map.json')),
);

class FakeLocation extends LocationService {
  LocationAccess access = LocationNotAsked();
  LocationAccess answer = LocationAllowed();
  final controller = StreamController<GeoPoint>.broadcast();
  int requests = 0;

  @override
  Future<LocationAccess> check() async => access;

  @override
  Future<LocationAccess> request() async {
    requests++;
    return answer;
  }

  @override
  Stream<GeoPoint> positions() => controller.stream;

  @override
  Future<void> openSettings() async {}
}

class FakeAwake extends ScreenAwake {
  bool awake = false;

  @override
  Future<void> set({required bool awake}) async => this.awake = awake;
}

/// The built-in places as a newer version, with the first department renamed.
Json newerContent(int version, {String name = 'Renamed'}) {
  final content = readJson('assets/data/catalogue.json')! as Json;
  final departments = content['departments']! as List<Object?>;
  (departments.first! as Json)['name'] = name;
  return {...content, 'version': version, 'publishedAt': '2027-01-05'};
}

/// Published documents, made by the same code as the publishing tool.
class FakeCatalogue implements CatalogueSource {
  Map<String, Json> documents = {};
  bool online = true;
  int reads = 0;

  /// Runs before each read, to publish or to wait in the middle of an update.
  FutureOr<void> Function(int read)? beforeRead;

  void publish(Json content) => documents = documentsFor(content);

  Future<Map<String, Json>> _read() async {
    reads++;
    await beforeRead?.call(reads);
    if (!online) throw TimeoutException('offline');
    return documents;
  }

  @override
  Future<Json?> meta() async => (await _read())['catalogue/meta'];

  @override
  Future<Json?> buildings() async => (await _read())['catalogue/buildings'];

  /// In the order of their IDs, like Firestore.
  @override
  Future<List<Json>> departments() async {
    final documents = await _read();
    final paths = documents.keys.where((path) => path.startsWith('dep'));
    return [for (final path in paths.toList()..sort()) documents[path]!];
  }
}

class FakeReports implements ReportSink {
  final stored = <String, Map<String, Object?>>{};
  bool online = true;
  bool refuses = false;
  bool passesAppCheck = true;
  int tries = 0;

  @override
  Future<SendResult> send(String id, Map<String, Object?> report) async {
    tries++;
    if (!online) throw TimeoutException('offline');
    if (!passesAppCheck) return .unchecked;
    // Like the rules, which allow a report to be created but not replaced.
    if (refuses || stored.containsKey(id)) return .refused;
    stored[id] = report;
    return .sent;
  }
}

class TestApp(final ProviderContainer container) {
  final FakeLocation location =
      container.read(locationServiceProvider) as FakeLocation;
  final FakeCatalogue published =
      container.read(catalogueSourceProvider) as FakeCatalogue;
  final FakeReports reports = container.read(reportSinkProvider) as FakeReports;
  final FakeAwake awake = container.read(screenAwakeProvider) as FakeAwake;

  GoRouter get router => container.read(routerProvider);
}

extension PumpGuida on WidgetTester {
  Future<TestApp> pumpGuida({
    Size size = const Size(390, 844),
    double text = 1,
    Brightness brightness = .light,
    Map<String, Object> stored = const {},
    bool reduceMotion = false,
    String? at,
  }) async {
    view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    platformDispatcher
      ..textScaleFactorTestValue = text
      ..platformBrightnessTestValue = brightness
      ..accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
        disableAnimations: reduceMotion,
      );
    addTearDown(view.reset);
    addTearDown(platformDispatcher.clearAllTestValues);

    SharedPreferences.setMockInitialValues(stored);
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(
          await SharedPreferences.getInstance(),
        ),
        campusDataProvider.overrideWith((ref) => campusData),
        catalogueSourceProvider.overrideWithValue(FakeCatalogue()),
        locationServiceProvider.overrideWithValue(FakeLocation()),
        screenAwakeProvider.overrideWithValue(FakeAwake()),
        reportSinkProvider.overrideWithValue(FakeReports()),
      ],
    );
    addTearDown(container.dispose);
    if (at != null) container.read(routerProvider).go(at);
    await pumpWidget(
      UncontrolledProviderScope(container: container, child: const GuidaApp()),
    );
    await pumpAndSettle();
    return TestApp(container);
  }
}
