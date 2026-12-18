import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/routing/router.dart';
import '../../core/theme/guida_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/route_arrow.dart';
import '../../data/app_storage.dart';
import '../../data/catalogue_repository.dart';
import '../../domain/place.dart';

class const FindScreen({super.key, final String? selectedPlace})
    extends ConsumerStatefulWidget {
  @override
  ConsumerState<FindScreen> createState() => _FindScreenState();
}

class _FindScreenState extends ConsumerState<FindScreen> {
  final _query = TextEditingController();
  final _focus = FocusNode();
  final _open = <String>{};

  @override
  void initState() {
    super.initState();
    _query.addListener(_refresh);
    _focus.addListener(_refresh);
  }

  @override
  void dispose() {
    _query.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _refresh() => setState(() {});

  void _clear() {
    _query.clear();
    _focus.unfocus();
  }

  void _openPlace(Place place) {
    _focus.unfocus();
    context.go(Routes.place(Routes.find, place.id));
  }

  Widget _row(Place place, {double indent = 20}) => PlaceRow(
    place: place,
    indent: indent,
    selected: place.id == widget.selectedPlace,
    onTap: () => _openPlace(place),
  );

  @override
  Widget build(BuildContext context) {
    final searching = _focus.hasFocus || _query.text.isNotEmpty;
    return PopScope(
      canPop: !searching,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _clear();
      },
      child: Scaffold(
        body: Column(
          children: [
            _SearchHeader(
              query: _query,
              focus: _focus,
              searching: searching,
              onClear: _clear,
            ),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: ListView(
                  keyboardDismissBehavior: .onDrag,
                  padding: .only(
                    bottom: 32 + MediaQuery.paddingOf(context).bottom,
                  ),
                  children: _query.text.trim().isEmpty ? _browse() : _results(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _results() {
    final text = _query.text.trim();
    final hits = ref.watch(placeSearchProvider)(text);
    if (hits.isEmpty) {
      return [
        EmptyMessage(
          text:
              'No place called “$text”. Check the spelling or browse by faculty.',
          actions: [
            FilledButton(
              onPressed: _clear,
              child: const Text('Browse by faculty'),
            ),
            SoftButton(
              label: 'Tell us what’s missing',
              onPressed: () => context.push(Routes.report(looking: text)),
            ),
          ],
        ),
      ];
    }
    return [
      Semantics(
        liveRegion: true,
        label: hits.length == 1
            ? '1 place found'
            : '${hits.length} places found',
        child: const SizedBox(height: 8),
      ),
      for (final place in hits) _row(place),
    ];
  }

  List<Widget> _browse() {
    final catalogue = ref.watch(catalogueProvider);
    final recent = [
      for (final id in ref.watch(recentPlacesProvider))
        ?catalogue.placeById(id),
    ];
    return [
      if (recent.isNotEmpty) ...[
        const SectionHeading('Recent'),
        for (final place in recent) _row(place),
      ],
      const SectionHeading('Browse by faculty'),
      for (final (:name, :departments) in catalogue.faculties) ...[
        _FacultyRow(
          name: name,
          count: departments.fold(0, (sum, d) => sum + d.places.length),
          isOpen: _open.contains(name),
          onTap: () => setState(
            () => _open.contains(name) ? _open.remove(name) : _open.add(name),
          ),
        ),
        if (_open.contains(name))
          for (final department in departments) ...[
            Padding(
              padding: const .fromLTRB(40, 14, 20, 0),
              child: Semantics(
                header: true,
                child: Text(
                  department.name,
                  style: context.text.bodySmall?.copyWith(fontWeight: .w600),
                ),
              ),
            ),
            for (final place in department.places) _row(place, indent: 40),
          ],
      ],
    ];
  }
}

class const _FacultyRow({
  required final String name,
  required final int count,
  required final bool isOpen,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Semantics(
    expanded: isOpen,
    child: ListRow(
      title: name,
      subtitle: count == 1 ? '1 place' : '$count places',
      onTap: onTap,
      trailing: AnimatedRotation(
        turns: isOpen ? 0.25 : 0,
        duration: MediaQuery.disableAnimationsOf(context)
            ? .zero
            : const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        child: Icon(Icons.chevron_right, color: context.colors.muted),
      ),
    ),
  );
}

class const _SearchHeader({
  required final TextEditingController query,
  required final FocusNode focus,
  required final bool searching,
  required final VoidCallback onClear,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    final textScale = MediaQuery.textScalerOf(context).scale(10) / 10;
    // Large text needs the room more than the heading does.
    final compact = searching || height < 480 || height / textScale < 380;
    final largeText = textScale > 1.2;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: .light,
      child: ColoredBox(
        color: context.colors.brand,
        child: CustomPaint(
          painter: compact || largeText
              ? null
              : _HeaderRoadPainter(gap: context.colors.brand),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: .fromLTRB(20, compact ? 12 : 8, 20, compact ? 12 : 24),
              child: Column(
                crossAxisAlignment: .stretch,
                children: [
                  if (!compact) ...[
                    Row(
                      mainAxisAlignment: .spaceBetween,
                      children: [
                        Text(
                          'Guida',
                          style: context.text.headlineSmall?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                        const _SettingsButton(),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Semantics(
                      header: true,
                      child: Text(
                        'Where are\nyou going?',
                        style: context.text.displaySmall?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                  Row(
                    // The same row in both headers, so the keyboard stays connected.
                    key: const ValueKey('search row'),
                    children: [
                      Expanded(child: _field(context)),
                      if (compact && !searching) const _SettingsButton(),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(BuildContext context) => TextField(
    key: const ValueKey('search'),
    controller: query,
    focusNode: focus,
    autocorrect: false,
    textInputAction: .search,
    style: context.text.bodyLarge?.copyWith(fontSize: 19),
    decoration: InputDecoration(
      filled: true,
      fillColor: context.scheme.surface,
      hintText: 'Room, office or building',
      hintStyle: TextStyle(color: context.colors.muted),
      prefixIcon: Icon(Icons.search, color: context.scheme.onSurface),
      suffixIcon: searching
          ? IconButton(
              onPressed: onClear,
              tooltip: 'Clear search',
              icon: const Icon(Icons.close),
            )
          : null,
      contentPadding: const .symmetric(vertical: 18),
      enabledBorder: OutlineInputBorder(
        borderRadius: .circular(16),
        borderSide: .none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: .circular(16),
        borderSide: BorderSide(color: context.scheme.onSurface, width: 3),
      ),
    ),
  );
}

class const _SettingsButton() extends StatelessWidget {
  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: () => context.push(Routes.settings),
    tooltip: 'Settings',
    color: Colors.white,
    icon: const Icon(Icons.tune),
  );
}

/// The logo's road, rising out of the search field.
class const _HeaderRoadPainter({required final Color gap})
    extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final field = size.height - 24 - 30;
    final center = Offset(size.width - 76, field - 108);
    final road = Paint()..color = Colors.white;
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(center.dx, center.dy)
      ..drawRect(const Rect.fromLTRB(-10, 34, 10, 108), road)
      ..drawLine(
        const Offset(42, 8),
        const Offset(84, -13),
        strokeOf(Colors.white, 20)..strokeCap = .butt,
      )
      ..scale(1.1);
    paintRouteArrow(canvas, gap: gap);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HeaderRoadPainter old) => old.gap != gap;
}
