import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/directions/directions_screen.dart';
import '../../features/find/find_screen.dart';
import '../../features/map/map_screen.dart';
import '../../features/place/place_screen.dart';
import '../../features/report/report_screen.dart';
import '../../features/saved/saved_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/walk/walk_screen.dart';
import '../widgets/common.dart';
import 'home_shell.dart';

abstract final class Routes {
  static const find = '/find', map = '/map', saved = '/saved';
  static const settings = '/settings';

  static String place(String tab, String id) =>
      '$tab/place/${Uri.encodeComponent(id)}';

  static String directions(String placeId, String routeId) =>
      '/directions/${Uri.encodeComponent(placeId)}/${Uri.encodeComponent(routeId)}';

  /// To a place, or to where one of its written routes starts.
  static String walk(String placeId, {String? startOf}) => Uri(
    path: '/walk/${Uri.encodeComponent(placeId)}',
    queryParameters: startOf == null ? null : {'route': startOf},
  ).toString();

  static String report({String? placeId, String? routeId, String? looking}) =>
      Uri(
        path: '/report',
        queryParameters: {
          'place': ?placeId,
          'route': ?routeId,
          'looking': ?looking,
        },
      ).toString();
}

final routerProvider = Provider<GoRouter>((ref) {
  GoRoute tab(String path, Widget list) => GoRoute(
    path: path,
    // Wide windows show the list beside the map, so the page is the map.
    builder: (context, _) =>
        WindowSize.of(context) == .wide ? const MapScreen() : list,
    routes: [
      GoRoute(
        path: 'place/:id',
        builder: (_, state) => PlaceScreen(
          key: ValueKey(state.pathParameters['id']),
          placeId: state.pathParameters['id']!,
        ),
      ),
    ],
  );

  final router = GoRouter(
    initialLocation: Routes.find,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, state, shell) => HomeShell(
          shell: shell,
          showsDetail: state.uri.pathSegments.length > 1,
          selectedPlace: state.pathParameters['id'],
        ),
        branches: [
          StatefulShellBranch(routes: [tab(Routes.find, const FindScreen())]),
          StatefulShellBranch(routes: [tab(Routes.map, const MapScreen())]),
          StatefulShellBranch(routes: [tab(Routes.saved, const SavedScreen())]),
        ],
      ),
      GoRoute(
        path: '/directions/:place/:route',
        builder: (_, state) => DirectionsScreen(
          placeId: state.pathParameters['place']!,
          routeId: state.pathParameters['route']!,
        ),
      ),
      GoRoute(
        path: '/walk/:place',
        builder: (_, state) => WalkScreen(
          placeId: state.pathParameters['place']!,
          startOf: state.uri.queryParameters['route'],
        ),
      ),
      GoRoute(
        path: '/report',
        builder: (_, state) => ReportScreen(
          placeId: state.uri.queryParameters['place'],
          routeId: state.uri.queryParameters['route'],
          looking: state.uri.queryParameters['looking'],
        ),
      ),
      GoRoute(path: Routes.settings, builder: (_, _) => const SettingsScreen()),
    ],
    errorBuilder: (context, _) => Scaffold(
      body: SafeArea(
        child: EmptyMessage(
          text: 'That page isn’t in Guida.',
          actions: [
            FilledButton(
              onPressed: () => context.go(Routes.find),
              child: const Text('Find a place'),
            ),
          ],
        ),
      ),
    ),
  );
  ref.onDispose(router.dispose);
  return router;
});
