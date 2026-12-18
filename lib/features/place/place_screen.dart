import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/routing/router.dart';
import '../../core/theme/guida_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/app_storage.dart';
import '../../data/catalogue_repository.dart';
import '../../data/maps_launcher.dart';
import '../../domain/place.dart';
import '../map/campus_map_view.dart';
import '../map/map_screen.dart';

class const PlaceScreen({super.key, required final String placeId})
    extends ConsumerStatefulWidget {
  @override
  ConsumerState<PlaceScreen> createState() => _PlaceScreenState();
}

class _PlaceScreenState extends ConsumerState<PlaceScreen> {
  String? _routeId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          ref.read(catalogueProvider).placeById(widget.placeId) != null) {
        ref.read(recentPlacesProvider.notifier).opened(widget.placeId);
      }
    });
  }

  void _back() => context.canPop() ? context.pop() : context.go(Routes.find);

  Future<void> _walkTo(GeoPoint point) async {
    final opened = await ref.read(mapsLauncherProvider).open(point);
    if (!opened && mounted) {
      showMessage(context, 'No map app could be opened on this phone.');
    }
  }

  void _showOnMap(Place place) {
    ref.read(mapFocusProvider.notifier).show(place.id);
    context.go(Routes.map);
  }

  void _toggleSaved() {
    final saved = ref.read(savedPlacesProvider.notifier);
    final before = ref.read(savedPlacesProvider);
    saved.toggle(widget.placeId);
    final wasSaved = before.contains(widget.placeId);
    showMessage(
      context,
      wasSaved ? 'Removed from saved' : 'Saved on this phone',
      action: wasSaved
          ? SnackBarAction(label: 'Undo', onPressed: () => saved.set(before))
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final place = ref.watch(catalogueProvider).placeById(widget.placeId);
    final isSaved = ref.watch(savedPlacesProvider).contains(widget.placeId);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const .symmetric(horizontal: 8, vertical: 4),
              child: Row(
                mainAxisAlignment: .spaceBetween,
                children: [
                  IconButton(
                    onPressed: _back,
                    tooltip: 'Back',
                    icon: const Icon(Icons.arrow_back),
                  ),
                  if (place != null)
                    TextButton.icon(
                      onPressed: _toggleSaved,
                      icon: Icon(
                        isSaved ? Icons.check : Icons.bookmark_outline,
                      ),
                      label: Text(isSaved ? 'Saved' : 'Save'),
                    ),
                ],
              ),
            ),
            Expanded(
              child: place == null
                  ? EmptyMessage(
                      text: 'This place is no longer listed.',
                      actions: [
                        FilledButton(
                          onPressed: () => context.go(Routes.find),
                          child: const Text('Find a place'),
                        ),
                      ],
                    )
                  : Align(
                      alignment: .topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 640),
                        child: ListView(
                          padding: const .fromLTRB(20, 4, 20, 32),
                          children: _details(place),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _details(Place place) {
    final route = place.routeById(_routeId ?? '') ?? place.routes.firstOrNull;
    final hasMap = place.position != null;
    Widget full(Widget child) => Padding(
      padding: const .only(top: 10),
      child: SizedBox(width: double.infinity, child: child),
    );
    return [
      Semantics(
        header: true,
        child: Text(place.name, style: context.text.headlineLarge),
      ),
      const SizedBox(height: 8),
      Text(
        place.summary,
        style: context.text.bodyLarge?.copyWith(color: context.colors.muted),
      ),
      const SizedBox(height: 20),
      if (place.photo case final photo?)
        _PlacePhoto(photo: photo, name: place.name),
      if (hasMap) PlaceMapPreview(place: place),
      if (route == null) ...[
        const SizedBox(height: 24),
        Text('No directions yet', style: context.text.titleLarge),
        const SizedBox(height: 4),
        Text(
          hasMap
              ? 'We know where this is, but nobody has written the steps to it.'
              : 'Nobody has written the steps to this place.',
        ),
        const SizedBox(height: 10),
        if (place.position case final position?) ...[
          full(
            FilledButton.icon(
              onPressed: () => _walkTo(position),
              icon: const Icon(Icons.open_in_new),
              label: const Text('Walk there with your map app'),
            ),
          ),
          full(
            SoftButton(
              label: 'Show on map',
              icon: Icons.map_outlined,
              onPressed: () => _showOnMap(place),
            ),
          ),
        ],
        full(
          SoftButton(
            label: 'Suggest directions',
            icon: Icons.outlined_flag,
            onPressed: () => context.push(Routes.report(placeId: place.id)),
          ),
        ),
      ] else ...[
        const SizedBox(height: 24),
        Text(
          place.routes.length > 1 ? 'Where will you start?' : 'Starting point',
          style: context.text.titleLarge,
        ),
        if (place.routes.length == 1)
          Padding(
            padding: const .only(top: 4),
            child: Text('Start from ${route.from.label}. ${_steps(route)}.'),
          )
        else
          RadioGroup<String>(
            groupValue: route.id,
            onChanged: (id) => setState(() => _routeId = id),
            child: Column(
              children: [
                for (final option in place.routes)
                  RadioListTile<String>(
                    value: option.id,
                    contentPadding: .zero,
                    title: Text(
                      option.from.label,
                      style: context.text.titleMedium,
                    ),
                    subtitle: Text(
                      _steps(option),
                      style: context.text.bodySmall,
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 10),
        full(
          FilledButton.icon(
            onPressed: () =>
                context.push(Routes.directions(place.id, route.id)),
            icon: const Icon(Icons.arrow_upward),
            label: const Text('Start directions'),
          ),
        ),
        if (route.from.position case final start?)
          full(
            SoftButton(
              label: 'Take me to the start',
              icon: Icons.open_in_new,
              onPressed: () => _walkTo(start),
            ),
          ),
        if (hasMap)
          full(
            SoftButton(
              label: 'Show on map',
              icon: Icons.map_outlined,
              onPressed: () => _showOnMap(place),
            ),
          ),
        Align(
          alignment: .centerLeft,
          child: Padding(
            padding: const .only(top: 12),
            child: TextButton(
              onPressed: () => context.push(
                Routes.report(placeId: place.id, routeId: route.id),
              ),
              child: const Text('Report a problem'),
            ),
          ),
        ),
      ],
    ];
  }

  static String _steps(WalkingRoute route) =>
      route.steps.length == 1 ? '1 step' : '${route.steps.length} steps';
}

/// A photo that leaves no gap when it cannot be shown.
class const _PlacePhoto({
  required final String photo,
  required final String name,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Image.asset(
    photo,
    semanticLabel: 'Photo of $name',
    errorBuilder: (_, _, _) => const SizedBox.shrink(),
    frameBuilder: (_, child, frame, _) => frame == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const .only(bottom: 12),
            child: ClipRRect(borderRadius: .circular(16), child: child),
          ),
  );
}
