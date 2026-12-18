import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/routing/router.dart';
import '../../core/theme/guida_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/app_storage.dart';
import '../../data/catalogue_repository.dart';

class const SavedScreen({super.key, final String? selectedPlace})
    extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogue = ref.watch(catalogueProvider);
    final saved = ref.watch(savedPlacesProvider);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: .only(bottom: 32 + MediaQuery.paddingOf(context).bottom),
          children: [
            const SectionHeading('Saved places'),
            if (saved.isEmpty)
              EmptyMessage(
                text: 'Save the places you visit often to open them quickly.',
                actions: [
                  FilledButton.icon(
                    onPressed: () => context.go(Routes.find),
                    icon: const Icon(Icons.search),
                    label: const Text('Find a place'),
                  ),
                ],
              ),
            for (final id in saved)
              if (catalogue.placeById(id) case final place?)
                PlaceRow(
                  place: place,
                  selected: id == selectedPlace,
                  onTap: () => context.go(Routes.place(Routes.saved, id)),
                )
              else
                ListRow(
                  title: 'This place is no longer listed.',
                  trailing: TextButton(
                    onPressed: () =>
                        ref.read(savedPlacesProvider.notifier).toggle(id),
                    style: TextButton.styleFrom(
                      foregroundColor: context.colors.link,
                    ),
                    child: const Text('Remove'),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
