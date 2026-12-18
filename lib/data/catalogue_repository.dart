import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/campus_map.dart';
import '../domain/catalogue_parser.dart';
import '../domain/place.dart';
import '../domain/place_search.dart';

typedef CampusData = ({Catalogue catalogue, CampusMap map});

/// The campus data built into the app. It needs no connection.
final campusDataProvider = FutureProvider<CampusData>((ref) async {
  final (catalogue, map) = await (
    rootBundle.loadString('assets/data/catalogue.json'),
    rootBundle.loadString('assets/data/campus_map.json'),
  ).wait;
  return (
    catalogue: CatalogueParser().parse(jsonDecode(catalogue)),
    map: CampusMap.fromJson(jsonDecode(map)),
  );
}, retry: (_, _) => null);

/// Available once [campusDataProvider] has loaded, which the app waits for.
final catalogueProvider = Provider<Catalogue>(
  (ref) => ref.watch(campusDataProvider).requireValue.catalogue,
);

final campusMapProvider = Provider<CampusMap>(
  (ref) => ref.watch(campusDataProvider).requireValue.map,
);

final placeSearchProvider = Provider<PlaceSearch>(
  (ref) => PlaceSearch(ref.watch(catalogueProvider).places),
);
