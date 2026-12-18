import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/routing/router.dart';
import '../../core/widgets/common.dart';
import '../../data/catalogue_repository.dart';
import 'map_screen.dart';

/// Every place on the map, shown beside it on wide windows.
class const MapPlaceList({super.key, final String? selectedPlace})
    extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = selectedPlace ?? ref.watch(mapFocusProvider);
    return Scaffold(
      body: SafeArea(
        right: false,
        bottom: false,
        child: ListView(
          padding: .only(bottom: 32 + MediaQuery.paddingOf(context).bottom),
          children: [
            const SectionHeading('On the map'),
            for (final place in ref.watch(catalogueProvider).places)
              if (place.position != null)
                PlaceRow(
                  place: place,
                  selected: place.id == selected,
                  onTap: () {
                    ref.read(mapFocusProvider.notifier).show(place.id);
                    context.go(Routes.map);
                  },
                ),
          ],
        ),
      ),
    );
  }
}
