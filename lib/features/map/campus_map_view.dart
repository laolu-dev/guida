import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/guida_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/catalogue_repository.dart';
import '../../domain/campus_map.dart';
import '../../domain/campus_roads.dart';
import '../../domain/place.dart';

/// What part of the campus is on screen.
class MapCamera extends ChangeNotifier {
  Offset _center = CampusMap.start.center;

  /// Metres of campus across the screen.
  double _span = CampusMap.start.width;

  /// Whether the map moves along with the walker. Ends when it is dragged.
  bool follows = false;

  Offset get center => _center;
  double get span => _span;

  void show(Offset center, {double? span}) => _set(center, span ?? _span);

  /// Shows all of [area] on a map of this [size], clear of its edges.
  void fit(Rect area, Size size) => _set(
    area.center,
    max(area.width, area.height * size.width / size.height) * 1.5,
  );

  void zoom(double factor) => _set(_center, _span / factor);

  /// Moves the map with the fingers, keeping the ground under [focal] still.
  void drag({
    required Offset focal,
    required Offset delta,
    required double factor,
    required Size size,
  }) {
    follows = false;
    final before = _span / size.width;
    final span = _limit(_span / factor);
    final fromCenter = focal - size.center(.zero);
    _set(
      _center - delta * before + fromCenter * (before - span / size.width),
      span,
    );
  }

  static double _limit(double span) => span.clamp(160, 2600);

  void _set(Offset center, double span) {
    const bounds = CampusMap.bounds;
    _center = Offset(
      center.dx.clamp(bounds.left, bounds.right),
      center.dy.clamp(bounds.top, bounds.bottom),
    );
    _span = _limit(span);
    notifyListeners();
  }
}

/// The offline campus map with a pin for every place that has a position.
class const CampusMapView({
  super.key,
  required final MapCamera camera,

  /// Without this, places are shown but cannot be picked.
  final ValueChanged<Place>? onPlaceTap,
  final String? selectedId,
  final GeoPoint? walker,

  /// The way to show, and where it leads.
  final CampusWalk? walk,
  final Offset? target,

  /// Space in the top right corner that names must not enter.
  final Size controls = Size.zero,
}) extends ConsumerStatefulWidget {
  @override
  ConsumerState<CampusMapView> createState() => _CampusMapViewState();
}

class _CampusMapViewState extends ConsumerState<CampusMapView> {
  var _lastScale = 1.0;

  MapCamera get _camera => widget.camera;

  @override
  Widget build(BuildContext context) {
    final map = ref.watch(campusMapProvider);
    final places = ref.watch(catalogueProvider).places;
    final labels = _labels(context, places);
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        return Listener(
          onPointerSignal: (event) {
            if (event is! PointerScrollEvent) return;
            _camera.drag(
              focal: event.localPosition,
              delta: .zero,
              factor: exp(-event.scrollDelta.dy * 0.0015),
              size: size,
            );
          },
          child: GestureDetector(
            behavior: .opaque,
            onScaleStart: (_) => _lastScale = 1,
            onScaleUpdate: (details) {
              _camera.drag(
                focal: details.localFocalPoint,
                delta: details.focalPointDelta,
                factor: details.scale / _lastScale,
                size: size,
              );
              _lastScale = details.scale;
            },
            child: ClipRect(
              child: ListenableBuilder(
                listenable: _camera,
                builder: (context, _) =>
                    _layers(context, map, places, labels, size),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _layers(
    BuildContext context,
    CampusMap map,
    List<Place> places,
    Map<String, TextPainter> labels,
    Size size,
  ) {
    final scale = size.width / _camera.span;
    Offset onScreen(GeoPoint point) =>
        (map.toMap(point) - _camera.center) * scale + size.center(.zero);
    final screen = Offset.zero & size;
    final pins = [
      for (final place in places)
        if (place.position case final position?)
          if (onScreen(position) case final at when screen.contains(at))
            (place: place, at: at, selected: place.id == widget.selectedId),
    ];
    // Drawn last, so the chosen pin sits above its neighbours.
    pins.sort((a, b) => (a.selected ? 1 : 0) - (b.selected ? 1 : 0));
    final walker = switch (widget.walker) {
      final point? => onScreen(point),
      null => null,
    };
    final target = switch (widget.target) {
      final point? => (point - _camera.center) * scale + size.center(.zero),
      null => null,
    };
    return Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: CampusPainter(
                map: map,
                colors: context.colors,
                center: _camera.center,
                scale: scale,
              ),
            ),
          ),
        ),
        if (widget.walk case final walk?)
          Positioned.fill(
            child: CustomPaint(
              painter: _WalkPainter(
                walk: walk,
                color: context.scheme.primary,
                edge: context.scheme.surface,
                center: _camera.center,
                scale: scale,
              ),
            ),
          ),
        Positioned.fill(
          child: CustomPaint(
            painter: _LabelPainter(
              pins: [for (final pin in pins) (at: pin.at, id: pin.place.id)],
              labels: labels,
              hidden: widget.selectedId,
              controls: Rect.fromLTWH(
                size.width - widget.controls.width,
                0,
                widget.controls.width,
                widget.controls.height,
              ),
            ),
          ),
        ),
        for (final pin in pins)
          Positioned(
            key: ValueKey(pin.place.id),
            left: pin.at.dx - 24,
            top: pin.at.dy - 24,
            child: switch (widget.onPlaceTap) {
              null => IgnorePointer(
                child: SizedBox.square(
                  dimension: 48,
                  child: Center(child: MapPin(small: widget.target != null)),
                ),
              ),
              final onTap => Semantics(
                button: true,
                selected: pin.selected,
                label: pin.place.name,
                child: InkResponse(
                  onTap: () => onTap(pin.place),
                  radius: 24,
                  child: SizedBox.square(
                    dimension: 48,
                    child: Center(child: MapPin(selected: pin.selected)),
                  ),
                ),
              ),
            },
          ),
        if (target != null && screen.contains(target))
          Positioned(
            left: target.dx - 24,
            top: target.dy - 24,
            child: const IgnorePointer(
              child: SizedBox.square(
                dimension: 48,
                child: Center(child: MapPin(selected: true)),
              ),
            ),
          ),
        if (walker != null && screen.contains(walker))
          Positioned(
            left: walker.dx - 14,
            top: walker.dy - 14,
            child: Semantics(
              label: 'Your position',
              child: const IgnorePointer(child: _WalkerDot()),
            ),
          ),
      ],
    );
  }

  Map<String, TextPainter> _labels(BuildContext context, List<Place> places) {
    final style = context.text.labelMedium!.copyWith(
      fontSize: 15,
      fontWeight: .w700,
      shadows: [
        for (final offset in const [
          Offset(-1.5, 0), Offset(1.5, 0), Offset(0, -1.5), Offset(0, 1.5), //
        ])
          Shadow(color: context.colors.campus, offset: offset, blurRadius: 1),
      ],
    );
    return {
      for (final place in places)
        if (place.position != null)
          place.id: TextPainter(
            text: TextSpan(
              text: place.name.replaceFirst(
                RegExp('^(Faculty|Department) of '),
                '',
              ),
              style: style,
            ),
            textDirection: .ltr,
            textScaler: MediaQuery.textScalerOf(context),
          )..layout(),
    };
  }
}

class const MapPin({
  super.key,
  final bool selected = false,
  final bool small = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final size = selected ? 25.0 : (small ? 13.0 : 19.0);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: context.scheme.primary,
        shape: .circle,
        border: .all(
          color: selected ? context.scheme.onSurface : context.scheme.surface,
          width: 3,
        ),
      ),
    );
  }
}

class const _WalkerDot() extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    width: 28,
    height: 28,
    decoration: BoxDecoration(
      color: const Color(0xFF1766C2),
      shape: .circle,
      border: .all(color: Colors.white, width: 4),
      boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 6)],
    ),
  );
}

/// Roads, buildings and greens, drawn from data inside the app.
class CampusPainter({
  required final CampusMap map,
  required final GuidaColors colors,
  required final Offset center,
  required final double scale,
}) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    Paint fill(Color color) => Paint()..color = color;
    Paint road(double metres) => Paint()
      ..color = colors.road
      ..style = .stroke
      ..strokeWidth = metres
      ..strokeCap = .round
      ..strokeJoin = .round;
    canvas
      ..clipRect(Offset.zero & size)
      ..drawColor(colors.land, .src)
      ..translate(size.width / 2, size.height / 2)
      ..scale(scale)
      ..translate(-center.dx, -center.dy);
    for (final layer in MapLayer.values) {
      final path = map.layers[layer];
      if (path == null) continue;
      canvas.drawPath(path, switch (layer) {
        .campus => fill(colors.campus),
        .pitch => fill(colors.pitch),
        .water => fill(colors.water),
        .path => road(3),
        .minor => road(7),
        .main => road(13),
        .buildings => fill(colors.building),
      });
    }
  }

  @override
  bool shouldRepaint(CampusPainter old) =>
      old.center != center ||
      old.scale != scale ||
      old.colors != colors ||
      old.map != map;
}

/// The way to walk: solid along roads, dotted where no road is mapped.
class _WalkPainter({
  required final CampusWalk walk,
  required final Color color,
  required final Color edge,
  required final Offset center,
  required final double scale,
}) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final points = [
      for (final point in walk.points)
        (point - center) * scale + size.center(.zero),
    ];
    canvas.clipRect(Offset.zero & size);
    final roads = walk.isDirect
        ? const <Offset>[]
        : points.sublist(1, points.length - 1);
    for (final (color, width) in [(edge, 11.0), (color, 6.0)]) {
      canvas.drawPath(
        Path()..addPolygon(roads, false),
        Paint()
          ..color = color
          ..style = .stroke
          ..strokeWidth = width
          ..strokeCap = .round
          ..strokeJoin = .round,
      );
    }
    _dots(canvas, points[0], points[1]);
    if (!walk.isDirect) _dots(canvas, points[points.length - 2], points.last);
  }

  void _dots(Canvas canvas, Offset from, Offset to) {
    final line = to - from;
    for (var at = 8.0; at < line.distance - 4; at += 11) {
      final dot = from + line * (at / line.distance);
      canvas
        ..drawCircle(dot, 4.5, Paint()..color = edge)
        ..drawCircle(dot, 3, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_WalkPainter old) =>
      old.walk != walk ||
      old.center != center ||
      old.scale != scale ||
      old.color != color;
}

/// Writes place names only where they have clear space.
class _LabelPainter({
  required final List<({Offset at, String id})> pins,
  required final Map<String, TextPainter> labels,
  required final String? hidden,
  required final Rect controls,
}) extends CustomPainter {
  static const _gap = 15.0;

  @override
  void paint(Canvas canvas, Size size) {
    final taken = [
      for (final pin in pins) Rect.fromCircle(center: pin.at, radius: 12),
      controls,
    ];
    for (final (index, pin) in pins.indexed) {
      final label = labels[pin.id];
      if (label == null || pin.id == hidden) continue;
      final top = pin.at.dy - label.height / 2;
      for (final left in [pin.at.dx + _gap, pin.at.dx - _gap - label.width]) {
        final box = Rect.fromLTWH(left, top, label.width, label.height);
        final isClear =
            left >= 4 &&
            box.right <= size.width - 4 &&
            !taken.indexed.any(
              (entry) => entry.$1 != index && entry.$2.overlaps(box),
            );
        if (!isClear) continue;
        label.paint(canvas, box.topLeft);
        taken.add(box);
        break;
      }
    }
  }

  @override
  bool shouldRepaint(_LabelPainter old) => true;
}

class const MapCredit(final String text, {super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ColoredBox(
    // Solid and roomy, so no map detail shows through or crowds the text.
    color: context.colors.campus,
    child: Padding(
      padding: const .all(6),
      child: Text(
        text,
        style: context.text.bodySmall?.copyWith(
          fontSize: 12,
          fontWeight: .w600,
          color: context.scheme.onSurface,
        ),
      ),
    ),
  );
}

/// A still map around one place.
class const PlaceMapPreview({super.key, required final Place place})
    extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final position = place.position;
    if (position == null) return const SizedBox.shrink();
    final map = ref.watch(campusMapProvider);
    return Semantics(
      image: true,
      label: 'Map around ${place.name}',
      child: ClipRRect(
        borderRadius: .circular(16),
        child: SizedBox(
          height: WindowSize.of(context) == .wide ? 260 : 170,
          child: LayoutBuilder(
            builder: (context, box) => Stack(
              alignment: .center,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: CampusPainter(
                      map: map,
                      colors: context.colors,
                      center: map.toMap(position),
                      scale: max(box.maxWidth / 320, box.maxHeight / 170),
                    ),
                  ),
                ),
                const MapPin(selected: true),
                Positioned(right: 0, bottom: 0, child: MapCredit(map.credit)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
