import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/routing/router.dart';
import '../../core/widgets/common.dart';
import '../../data/catalogue_repository.dart';
import '../../data/location_service.dart';
import '../../data/screen_awake.dart';
import '../../domain/campus_roads.dart';
import '../../domain/place.dart';
import '../map/campus_map_view.dart';
import '../map/map_screen.dart';

/// Leads the walker across campus on Guida's own map, without a connection.
class const WalkScreen({
  super.key,
  required final String placeId,

  /// The written route whose starting point to walk to, if not the place.
  final String? startOf,
}) extends ConsumerStatefulWidget {
  @override
  ConsumerState<WalkScreen> createState() => _WalkScreenState();
}

enum _Stage {
  checking,
  asks,
  off,
  blocked,
  searching,
  failed,
  outside,
  walking,
}

class _WalkScreenState extends ConsumerState<WalkScreen> {
  static const _closeUp = 300.0;

  /// Positions mark the middle of a building, so its door is some way off.
  static const _atBuilding = 40.0, _atStart = 15.0;

  final _camera = MapCamera();
  late final AppLifecycleListener _lifecycle;
  late final ScreenAwake _awake;
  late final _map = ref.read(campusMapProvider);

  // Read once, so an update never moves the destination during a walk.
  late final _place = ref.read(catalogueProvider).placeById(widget.placeId);
  late final _route = _place?.routeById(widget.startOf ?? '');
  late final GeoPoint? _goal = widget.startOf == null
      ? _place?.position
      : _route?.from.position;

  StreamSubscription<GeoPoint>? _positions;
  _Stage _stage = .checking;
  GeoPoint? _walker;
  CampusWalk? _walk;

  @override
  void initState() {
    super.initState();
    _awake = ref.read(screenAwakeProvider);
    if (_goal case final goal?) {
      _camera.show(_map.toMap(goal), span: 420);
      _awake.set(awake: true);
      _check();
    }
    _lifecycle = AppLifecycleListener(onHide: _pause, onShow: _check);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _pause();
    _awake.set(awake: false);
    _camera.dispose();
    super.dispose();
  }

  void _pause() {
    _positions?.cancel();
    _positions = null;
  }

  /// Also runs on return to the app, as location may have been allowed since.
  Future<void> _check() async {
    if (_goal == null) return;
    _apply(await ref.read(locationServiceProvider).check(), asked: false);
  }

  Future<void> _request() async =>
      _apply(await ref.read(locationServiceProvider).request(), asked: true);

  void _apply(LocationAccess access, {required bool asked}) {
    if (!mounted) return;
    switch (access) {
      case LocationAllowed():
        if (_walker == null) setState(() => _stage = .searching);
        _positions ??= ref
            .read(locationServiceProvider)
            .positions()
            .listen(_moved, onError: (_) => _lost(.failed));
      case LocationNotAsked() when !asked:
        _lost(.asks);
      case LocationOff():
        _lost(.off);
      case LocationNotAsked() || LocationBlocked():
        _lost(.blocked);
    }
  }

  void _lost(_Stage stage) {
    _pause();
    if (!mounted) return;
    setState(() {
      _stage = stage;
      _walker = null;
      _walk = null;
    });
  }

  void _moved(GeoPoint point) {
    if (!_map.contains(point)) {
      // Keeps listening, so the walk starts on arrival at the campus.
      setState(() {
        _stage = .outside;
        _walker = null;
        _walk = null;
      });
      return;
    }
    final isFirst = _walker == null;
    final at = _map.toMap(point);
    // Worked out again each time, so a wrong turn corrects itself.
    final walk = _map.roads.walk(at, _map.toMap(_goal!));
    setState(() {
      _stage = .walking;
      _walker = point;
      _walk = walk;
    });
    if (isFirst) {
      var area = Rect.fromCircle(center: at, radius: 60);
      for (final point in walk.points) {
        area = area.expandToInclude(Rect.fromCircle(center: point, radius: 1));
      }
      _camera.fit(area, MediaQuery.sizeOf(context));
    } else if (_camera.follows) {
      _camera.show(at);
    }
  }

  void _follow() {
    if (_walker case final walker?) {
      _camera
        ..follows = true
        ..show(_map.toMap(walker), span: _closeUp);
    }
  }

  void _leave() => context.canPop()
      ? context.pop()
      : context.go(Routes.place(Routes.find, widget.placeId));

  @override
  Widget build(BuildContext context) {
    final goal = _goal;
    if (goal == null) {
      return Scaffold(
        body: SafeArea(
          child: EmptyMessage(
            text: 'Guida doesn’t know where this place is yet.',
            actions: [
              FilledButton(onPressed: _leave, child: const Text('Go back')),
            ],
          ),
        ),
      );
    }
    final safeArea = MediaQuery.paddingOf(context);
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: CampusMapView(
              camera: _camera,
              selectedId: widget.startOf == null ? widget.placeId : null,
              walker: _walker,
              walk: _walk,
              target: _map.toMap(goal),
              controls: Size(72 + safeArea.right, 188 + safeArea.top),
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
                    if (_walker != null)
                      MapButton(
                        icon: Icons.my_location,
                        tooltip: 'Follow my position',
                        onPressed: _follow,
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
                children: [_card(), MapCredit(_map.credit)],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card() {
    final name = _route?.from.label ?? _place!.name;
    MapCard card(
      String title,
      String text, {
      String? action,
      VoidCallback? onAction,
      String dismiss = 'Stop',
    }) => MapCard(
      title: title,
      text: text,
      action: action,
      onAction: onAction,
      dismiss: dismiss,
      onDismiss: _leave,
    );
    final settings = ref.read(locationServiceProvider).openSettings;
    return switch (_stage) {
      .checking || .searching => card(
        'Finding where you are…',
        'This is quicker outside. Walking to $name.',
      ),
      .asks => card(
        'Show the way from where you are?',
        'Guida needs your position to lead you to $name. It stays on this phone.',
        action: 'Use my position',
        onAction: _request,
        dismiss: 'Not now',
      ),
      .off => card(
        'Location is off on this phone',
        'Turn it on to be led to $name. The pin shows where it is.',
        action: 'Try again',
        onAction: _check,
      ),
      .blocked => card(
        'Location is off for Guida',
        'Allow it in your phone’s settings to be led to $name. The pin shows where it is.',
        action: 'Settings',
        onAction: settings,
      ),
      .failed => card(
        'Your position couldn’t be found',
        'Try again outside. The pin shows where $name is.',
        action: 'Try again',
        onAction: _check,
      ),
      .outside => card(
        'You’re outside the campus',
        'Guida will lead you to $name once you’re on campus.',
      ),
      .walking => _walkingCard(_walk!, name, card),
    };
  }

  Widget _walkingCard(
    CampusWalk walk,
    String name,
    MapCard Function(
      String title,
      String text, {
      String? action,
      VoidCallback? onAction,
      String dismiss,
    })
    card,
  ) {
    final route = _route;
    if (walk.metres <= (route == null ? _atBuilding : _atStart)) {
      return route == null
          ? card('You’re at $name', 'Look for the entrance.', dismiss: 'Finish')
          : card(
              'You’re at the start',
              'The written steps begin at $name.',
              action: 'Start directions',
              onAction: () => context.pushReplacement(
                Routes.directions(widget.placeId, route.id),
              ),
              dismiss: 'Finish',
            );
    }
    final minutes = (walk.metres / 75).ceil();
    return card(
      switch (walk) {
        _ when walk.isDirect => 'Head to the pin, ${_metres(walk.metres)}',
        _ when walk.toRoad > 20 => 'Walk to the road, ${_metres(walk.toRoad)}',
        CampusWalk(nextTurn: (:final metres, :final left)) =>
          'In ${_metres(metres)}, turn ${left ? 'left' : 'right'}',
        _ when walk.metres - walk.fromRoad < 15 =>
          'Leave the road and head to the pin',
        _ => 'Stay on this road for ${_metres(walk.metres - walk.fromRoad)}',
      },
      '$name is ${_metres(walk.metres)} away, about $minutes min. Follow the line and watch for traffic.',
    );
  }

  static String _metres(double metres) => '${(metres / 10).ceil() * 10} metres';
}
