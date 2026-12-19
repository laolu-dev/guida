import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/routing/router.dart';
import '../../core/theme/guida_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/app_storage.dart';
import '../../data/catalogue_repository.dart';
import '../../data/report_sender.dart';
import '../../data/screen_awake.dart';
import '../../domain/place.dart';
import '../../domain/road_shape.dart';
import 'road_painter.dart';

class const DirectionsScreen({
  super.key,
  required final String placeId,
  required final String routeId,
}) extends ConsumerStatefulWidget {
  @override
  ConsumerState<DirectionsScreen> createState() => _DirectionsScreenState();
}

class _DirectionsScreenState extends ConsumerState<DirectionsScreen> {
  /// Read once, so an update never changes the steps during a walk.
  late final _place = ref.read(catalogueProvider).placeById(widget.placeId);

  @override
  Widget build(BuildContext context) {
    final place = _place;
    final route = place?.routeById(widget.routeId);
    if (place == null || route == null) {
      return Scaffold(
        body: SafeArea(
          child: EmptyMessage(
            text: 'These directions are no longer listed.',
            actions: [
              FilledButton(
                onPressed: () => context.go(Routes.find),
                child: const Text('Find a place'),
              ),
            ],
          ),
        ),
      );
    }
    return _Directions(place: place, route: route);
  }
}

class const _Directions({
  required final Place place,
  required final WalkingRoute route,
}) extends ConsumerStatefulWidget {
  @override
  ConsumerState<_Directions> createState() => _DirectionsState();
}

class _DirectionsState extends ConsumerState<_Directions>
    with SingleTickerProviderStateMixin {
  late final RoadShape _road = RoadShape(widget.route.steps);
  late final ScreenAwake _awake = ref.read(screenAwakeProvider);
  late final AnimationController _walker;

  /// Equal to the number of steps once the walker has arrived.
  late int _step;
  bool _showsAll = false;
  bool _found = false;

  String get _key => '${widget.place.id}/${widget.route.id}';
  List<RouteStep> get _steps => widget.route.steps;
  bool get _arrived => _step == _steps.length;

  @override
  void initState() {
    super.initState();
    _step = switch (ref.read(routeProgressProvider)) {
      (:final route, :final step) when route == _key => step.clamp(
        0,
        _steps.length,
      ),
      _ => 0,
    };
    _walker = AnimationController.unbounded(
      vsync: this,
      value: _road.stopFor(_step),
    );
    _awake.set(awake: true);
  }

  @override
  void dispose() {
    _awake.set(awake: false);
    _walker.dispose();
    super.dispose();
  }

  void _goTo(int step) {
    setState(() {
      _step = step;
      _showsAll = false;
    });
    ref.read(routeProgressProvider.notifier).reached(_key, step);
    final target = _road.stopFor(step);
    if (MediaQuery.disableAnimationsOf(context)) {
      _walker.value = target;
      return;
    }
    final milliseconds = (450 + (target - _walker.value).abs()).clamp(450, 900);
    _walker.animateTo(
      target,
      duration: Duration(milliseconds: milliseconds.round()),
      curve: Curves.easeInOutCubic,
    );
  }

  void _leave() => context.canPop()
      ? context.pop()
      : context.go(Routes.place(Routes.find, widget.place.id));

  void _answerYes() {
    ref
        .read(reportSenderProvider)
        .report(.arrived, placeId: widget.place.id, routeId: widget.route.id);
    setState(() => _found = true);
  }

  void _answerNo() {
    ref.read(routeProgressProvider.notifier).finish();
    context.pushReplacement(
      Routes.report(placeId: widget.place.id, routeId: widget.route.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sideBySide = WindowSize.of(context) != .phone;
    final road = Stack(
      children: [
        Positioned.fill(
          // The step text says the same thing in words.
          child: ExcludeSemantics(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: RoadPainter(
                  shape: _road,
                  distance: _walker,
                  colors: context.colors,
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const .all(12),
            child: IconButton.filled(
              onPressed: _leave,
              tooltip: 'Leave directions',
              style: IconButton.styleFrom(
                backgroundColor: GuidaColors.darkInk,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.close),
            ),
          ),
        ),
      ],
    );
    const corner = Radius.circular(26);
    final panel = DecoratedBox(
      decoration: BoxDecoration(
        color: context.scheme.surface,
        borderRadius: sideBySide
            ? const BorderRadius.horizontal(left: corner)
            : const BorderRadius.vertical(top: corner),
      ),
      child: SafeArea(
        top: sideBySide,
        left: false,
        child: Padding(
          padding: sideBySide
              ? const .fromLTRB(28, 16, 28, 20)
              : const .fromLTRB(20, 12, 20, 20),
          child: _panel(sideBySide),
        ),
      ),
    );
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && _arrived) {
          ref.read(routeProgressProvider.notifier).finish();
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: .light,
        child: Scaffold(
          backgroundColor: context.colors.brand,
          body: sideBySide
              ? Row(
                  crossAxisAlignment: .stretch,
                  children: [
                    Expanded(child: road),
                    Expanded(child: panel),
                  ],
                )
              : LayoutBuilder(
                  builder: (context, box) => Column(
                    crossAxisAlignment: .stretch,
                    children: [
                      Expanded(child: road),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: box.maxHeight - 110,
                        ),
                        child: panel,
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _panel(bool fills) {
    final body = SingleChildScrollView(
      key: ValueKey((_step, _showsAll)),
      child: _showsAll ? _allSteps() : _message(),
    );
    return Column(
      mainAxisSize: fills ? .max : .min,
      crossAxisAlignment: .stretch,
      spacing: 10,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            spacing: 8,
            children: [
              Expanded(
                child: Text(
                  _arrived
                      ? 'You’ve arrived'
                      : _showsAll
                      ? '${_steps.length} steps'
                      : 'Step ${_step + 1} of ${_steps.length}',
                  style: context.text.titleMedium?.copyWith(
                    color: context.colors.muted,
                  ),
                ),
              ),
              if (!_arrived)
                TextButton.icon(
                  onPressed: () => setState(() => _showsAll = !_showsAll),
                  icon: Icon(
                    _showsAll ? Icons.close : Icons.format_list_numbered,
                  ),
                  label: Text(_showsAll ? 'Close list' : 'All steps'),
                ),
            ],
          ),
        ),
        if (fills)
          Expanded(
            child: _showsAll
                ? body
                : Align(alignment: .centerLeft, child: body),
          )
        else
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 140),
              child: body,
            ),
          ),
        if (!_showsAll) _buttons(),
      ],
    );
  }

  Widget _message() {
    final style = context.text.headlineMedium?.copyWith(
      fontSize: WindowSize.of(context) == .wide ? 38 : null,
    );
    if (_arrived) {
      return Semantics(
        liveRegion: true,
        child: Column(
          crossAxisAlignment: .start,
          spacing: 8,
          children: [
            Text(
              _found
                  ? 'Glad you found it.'
                  : 'Did you find ${widget.place.name}?',
              style: style,
            ),
            if (_found)
              Text(
                'Thanks for checking these directions.',
                style: context.text.bodyLarge?.copyWith(
                  color: context.colors.muted,
                ),
              ),
          ],
        ),
      );
    }
    final step = _steps[_step];
    final isLast = _step == _steps.length - 1;
    final distance = switch (step.metres) {
      1 => '1 metre',
      final metres? => '$metres metres',
      null => isLast ? 'You’re almost there' : null,
    };
    final icon = isLast ? Icons.door_front_door_outlined : _iconFor(step.turn);
    return Semantics(
      liveRegion: true,
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: .start,
          spacing: 8,
          children: [
            if (distance != null || icon != null)
              Row(
                spacing: 10,
                children: [
                  if (icon != null)
                    Icon(icon, size: 32, color: context.colors.link),
                  if (distance != null)
                    Flexible(
                      child: Text(
                        distance,
                        style: context.text.headlineSmall?.copyWith(
                          color: context.colors.link,
                        ),
                      ),
                    ),
                ],
              ),
            Text(step.text, style: style),
            if (_step == 0)
              Text(
                'Start from ${widget.route.from.label}.',
                style: context.text.bodyLarge?.copyWith(
                  color: context.colors.muted,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _allSteps() => Column(
    children: [
      for (final (index, step) in _steps.indexed)
        ListRow(
          title: step.text,
          subtitle: switch (step.metres) {
            1 => '1 metre',
            final metres? => '$metres metres',
            null => index == _steps.length - 1 ? 'Your destination' : null,
          },
          selected: index == _step,
          indent: 0,
          leading: Icon(
            index == _steps.length - 1
                ? Icons.door_front_door_outlined
                : _iconFor(step.turn) ?? Icons.directions_walk,
            color: context.colors.link,
          ),
          onTap: () => _goTo(index),
        ),
    ],
  );

  Widget _buttons() {
    final tall = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(48, 64)),
    );
    if (_found) {
      return FilledButton(
        onPressed: _leave,
        style: tall,
        child: const Text('Finish'),
      );
    }
    final (back, next) = _arrived
        ? (
            SoftButton(label: 'No', onPressed: _answerNo),
            FilledButton.icon(
              onPressed: _answerYes,
              icon: const Icon(Icons.check),
              label: const Text('Yes'),
            ),
          )
        : (
            SoftButton(
              label: 'Back',
              onPressed: _step == 0 ? null : () => _goTo(_step - 1),
            ),
            FilledButton(
              onPressed: () => _goTo(_step + 1),
              child: Text(_step == _steps.length - 1 ? 'I’m there' : 'Next'),
            ),
          );
    // Equal heights, so large text in one button does not shrink the other.
    return IntrinsicHeight(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Row(
          crossAxisAlignment: .stretch,
          spacing: 10,
          children: [
            Expanded(flex: _arrived ? 1 : 2, child: back),
            Expanded(flex: _arrived ? 1 : 3, child: next),
          ],
        ),
      ),
    );
  }

  static IconData? _iconFor(Turn? turn) => switch (turn) {
    .straight => Icons.arrow_upward,
    .left => Icons.turn_left,
    .right => Icons.turn_right,
    .slightLeft => Icons.turn_slight_left,
    .slightRight => Icons.turn_slight_right,
    .upstairs || .downstairs => Icons.stairs_outlined,
    .enter => Icons.meeting_room_outlined,
    .arrive => Icons.door_front_door_outlined,
    null => null,
  };
}
