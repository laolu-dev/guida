import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/routing/router.dart';
import '../../core/theme/guida_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/catalogue_repository.dart';
import '../../data/location_service.dart';
import '../../domain/place.dart';
import 'campus_map_view.dart';

/// The place picked on the map.
class MapFocus extends Notifier<String?> {
  @override
  String? build() => null;

  void show(String placeId) => state = placeId;

  void clear() => state = null;
}

final mapFocusProvider = NotifierProvider<MapFocus, String?>(MapFocus.new);

class const MapScreen({super.key}) extends ConsumerStatefulWidget {
  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  static const _closeUp = 420.0;

  final _camera = MapCamera();
  late final AppLifecycleListener _lifecycle;
  StreamSubscription<GeoPoint>? _positions;
  GeoPoint? _walker;
  bool _asks = false;
  bool _tracks = false;
  bool _onScreen = true;

  @override
  void initState() {
    super.initState();
    _centerOn(ref.read(mapFocusProvider));
    _lifecycle = AppLifecycleListener(onHide: _pause, onShow: _resume);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Hidden tabs stay alive, but must not keep reading the position.
    _onScreen = TickerMode.valuesOf(context).enabled;
    _onScreen ? _resume() : _pause();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _pause();
    _camera.dispose();
    super.dispose();
  }

  void _pause() {
    _positions?.cancel();
    _positions = null;
  }

  void _resume() {
    if (!_tracks || !_onScreen || _positions != null) return;
    _positions = ref
        .read(locationServiceProvider)
        .positions()
        .listen(_moved, onError: (_) => _positionFailed());
  }

  void _positionFailed() {
    if (!mounted) return;
    _stopTracking();
    showMessage(context, 'Your position couldn’t be found. Try again outside.');
  }

  void _stopTracking() {
    _pause();
    setState(() {
      _tracks = false;
      _walker = null;
    });
  }

  void _moved(GeoPoint point) {
    final map = ref.read(campusMapProvider);
    if (!map.contains(point)) {
      _stopTracking();
      showMessage(context, 'You’re outside the campus map.');
      return;
    }
    if (_walker == null) _camera.show(map.toMap(point), span: _closeUp);
    setState(() => _walker = point);
  }

  void _centerOn(String? placeId) {
    final place = ref.read(catalogueProvider).placeById(placeId ?? '');
    if (place?.position case final position?) {
      _camera.show(ref.read(campusMapProvider).toMap(position), span: _closeUp);
    }
  }

  Future<void> _locate() async {
    ref.read(mapFocusProvider.notifier).clear();
    if (_walker case final walker?) {
      _camera.show(ref.read(campusMapProvider).toMap(walker), span: _closeUp);
      return;
    }
    _apply(await ref.read(locationServiceProvider).check(), asked: false);
  }

  Future<void> _request() async {
    setState(() => _asks = false);
    _apply(await ref.read(locationServiceProvider).request(), asked: true);
  }

  void _apply(LocationAccess access, {required bool asked}) {
    if (!mounted) return;
    switch (access) {
      case LocationAllowed():
        _tracks = true;
        _resume();
      case LocationNotAsked() when !asked:
        setState(() => _asks = true);
      case LocationOff():
        showMessage(
          context,
          'Location is off on this phone. Turn it on to see your position.',
        );
      case LocationNotAsked() || LocationBlocked():
        showMessage(
          context,
          'Location is off for Guida. You can turn it on in your phone’s settings.',
          action: SnackBarAction(
            label: 'Settings',
            onPressed: ref.read(locationServiceProvider).openSettings,
          ),
        );
    }
  }

  void _openPlace(Place place) {
    final tab = GoRouterState.of(context).uri.pathSegments.firstOrNull;
    context.go(Routes.place('/${tab ?? 'map'}', place.id));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(mapFocusProvider, (_, placeId) => _centerOn(placeId));
    final selected = ref
        .watch(catalogueProvider)
        .placeById(ref.watch(mapFocusProvider) ?? '');
    final credit = ref.watch(campusMapProvider).credit;
    final safeArea = MediaQuery.paddingOf(context);
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: CampusMapView(
              camera: _camera,
              selectedId: selected?.id,
              walker: _walker,
              controls: Size(72 + safeArea.right, 188 + safeArea.top),
              onPlaceTap: (place) {
                setState(() => _asks = false);
                ref.read(mapFocusProvider.notifier).show(place.id);
              },
            ),
          ),
          SafeArea(
            child: Align(
              alignment: .topRight,
              child: Padding(
                padding: const .all(12),
                child: Column(
                  mainAxisSize: .min,
                  spacing: 8,
                  children: [
                    MapButton(
                      icon: Icons.add,
                      tooltip: 'Zoom in',
                      onPressed: () => _camera.zoom(1.5),
                    ),
                    MapButton(
                      icon: Icons.remove,
                      tooltip: 'Zoom out',
                      onPressed: () => _camera.zoom(1 / 1.5),
                    ),
                    MapButton(
                      icon: Icons.my_location,
                      tooltip: 'Show my position',
                      onPressed: _locate,
                    ),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Align(
              alignment: .bottomLeft,
              child: Column(
                mainAxisSize: .min,
                crossAxisAlignment: .start,
                children: [
                  if (_asks)
                    MapCard(
                      title: 'Show where you are on the map?',
                      text: 'Your position stays on this phone.',
                      action: 'Show my position',
                      onAction: _request,
                      dismiss: 'Not now',
                      onDismiss: () => setState(() => _asks = false),
                    )
                  else if (selected != null)
                    MapCard(
                      title: selected.name,
                      text: selected.summary,
                      action: 'See details',
                      onAction: () => _openPlace(selected),
                      dismiss: 'Close',
                      onDismiss: ref.read(mapFocusProvider.notifier).clear,
                    ),
                  MapCredit(credit),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class const MapButton({
  super.key,
  required final IconData icon,
  required final String tooltip,
  required final VoidCallback onPressed,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onPressed,
    tooltip: tooltip,
    style: IconButton.styleFrom(
      backgroundColor: context.scheme.surface,
      foregroundColor: context.scheme.onSurface,
      elevation: 3,
      shadowColor: Colors.black54,
    ),
    icon: Icon(icon),
  );
}

class const MapCard({
  super.key,
  required final String title,
  required final String text,
  final String? action,
  final VoidCallback? onAction,
  required final String dismiss,
  required final VoidCallback onDismiss,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    margin: const .all(12),
    constraints: BoxConstraints(
      maxWidth: 440,
      maxHeight: MediaQuery.sizeOf(context).height * 0.5,
    ),
    decoration: BoxDecoration(
      color: context.scheme.surface,
      borderRadius: .circular(16),
      boxShadow: const [
        BoxShadow(
          color: Color(0x33000000),
          blurRadius: 18,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: SingleChildScrollView(
      padding: const .all(16),
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: Column(
              crossAxisAlignment: .start,
              children: [
                Text(title, style: context.text.titleLarge),
                const SizedBox(height: 4),
                Text(text, style: context.text.bodySmall),
              ],
            ),
          ),
          const SizedBox(height: 12),
          OverflowBar(
            spacing: 10,
            overflowSpacing: 10,
            children: [
              if (action case final action?)
                FilledButton(onPressed: onAction, child: Text(action)),
              SoftButton(label: dismiss, onPressed: onDismiss),
            ],
          ),
        ],
      ),
    ),
  );
}
