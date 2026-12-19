import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/routing/router.dart';
import '../../core/theme/guida_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/app_storage.dart';
import '../../data/catalogue_repository.dart';
import '../../data/catalogue_updates.dart';

class AppearanceSetting extends Notifier<ThemeMode> {
  static const _key = 'appearance';

  @override
  ThemeMode build() =>
      ThemeMode.values.asNameMap()[ref
          .watch(sharedPreferencesProvider)
          .getString(_key)] ??
      .system;

  void choose(ThemeMode mode) {
    state = mode;
    ref.read(sharedPreferencesProvider).setString(_key, mode.name);
  }
}

final appearanceProvider = NotifierProvider<AppearanceSetting, ThemeMode>(
  AppearanceSetting.new,
);

void registerFontLicence() => LicenseRegistry.addLicense(() async* {
  yield LicenseEntryWithLineBreaks([
    'Overpass font',
  ], await rootBundle.loadString('assets/fonts/OFL.txt'));
});

class const SettingsScreen({super.key}) extends ConsumerWidget {
  static const _modes = {
    ThemeMode.system: 'Phone setting',
    ThemeMode.light: 'Light',
    ThemeMode.dark: 'Dark',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final waiting = ref.watch(reportOutboxProvider).length;
    final recent = ref.watch(recentPlacesProvider).length;
    final updated = MaterialLocalizations.of(context)
        .formatShortDate(ref.watch(catalogueProvider).publishedAt);
    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: .topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const .only(top: 4, bottom: 32),
              children: [
                Align(
                  alignment: .centerLeft,
                  child: Padding(
                    padding: const .only(left: 8),
                    child: IconButton(
                      onPressed: () => context.canPop()
                          ? context.pop()
                          : context.go(Routes.find),
                      tooltip: 'Back',
                      icon: const Icon(Icons.arrow_back),
                    ),
                  ),
                ),
                Padding(
                  padding: const .symmetric(horizontal: 20),
                  child: Semantics(
                    header: true,
                    child: Text('Settings', style: context.text.headlineLarge),
                  ),
                ),
                const SectionHeading('Appearance'),
                RadioGroup<ThemeMode>(
                  groupValue: ref.watch(appearanceProvider),
                  onChanged: (mode) => ref
                      .read(appearanceProvider.notifier)
                      .choose(mode ?? .system),
                  child: Column(
                    children: [
                      for (final MapEntry(:key, :value) in _modes.entries)
                        RadioListTile<ThemeMode>(
                          value: key,
                          contentPadding: const .symmetric(horizontal: 8),
                          title: Text(value, style: context.text.titleMedium),
                        ),
                    ],
                  ),
                ),
                const SectionHeading('On this phone'),
                ListRow(
                  title: 'Clear recent places',
                  subtitle: recent == 0
                      ? 'Your list is empty'
                      : '$recent in your list',
                  onTap: recent == 0
                      ? null
                      : () {
                          ref.read(recentPlacesProvider.notifier).clear();
                          showMessage(context, 'Recent places cleared');
                        },
                ),
                switch (ref.watch(catalogueUpdatesProvider)) {
                  .checking => const ListRow(
                    title: 'Campus data',
                    subtitle: 'Checking for new places…',
                  ),
                  .failed => ListRow(
                    title: 'Campus data',
                    subtitle: 'Couldn’t update. Showing places from $updated.',
                    trailing: TextButton(
                      onPressed: ref
                          .read(catalogueUpdatesProvider.notifier)
                          .check,
                      child: const Text('Try again'),
                    ),
                  ),
                  .notChecked || .upToDate => ListRow(
                    title: 'Campus data',
                    subtitle: 'Updated $updated',
                  ),
                },
                const ListRow(
                  title: 'Your location',
                  subtitle: 'Only used to show you on the map and lead you to places. It never leaves your phone.',
                ),
                ListRow(
                  title: 'Your reports',
                  subtitle: [
                    if (waiting > 0) '$waiting waiting to be sent.',
                    'Reports and “Did you find it?” answers are sent without your name or position.',
                  ].join(' '),
                ),
                const SectionHeading('About'),
                ListRow(
                  title: 'Map data',
                  subtitle: ref.watch(campusMapProvider).credit,
                ),
                ListRow(
                  title: 'Open source licences',
                  trailing: Icon(
                    Icons.chevron_right,
                    color: context.colors.muted,
                  ),
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: 'Guida',
                    applicationIcon: Padding(
                      padding: const .all(12),
                      child: Image.asset('assets/guida_logo.png', width: 72),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
