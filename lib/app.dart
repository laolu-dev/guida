import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/routing/router.dart';
import 'core/theme/guida_theme.dart';
import 'data/catalogue_repository.dart';
import 'features/settings/settings_screen.dart';

class const GuidaApp({super.key}) extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    title: 'Guida',
    debugShowCheckedModeBanner: false,
    theme: GuidaTheme.light,
    darkTheme: GuidaTheme.dark,
    themeMode: ref.watch(appearanceProvider),
    routerConfig: ref.watch(routerProvider),
    builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
      value: context.scheme.brightness == .dark ? .light : .dark,
      child: switch (ref.watch(campusDataProvider)) {
        AsyncData() => child!,
        AsyncError() => const _DataProblem(),
        _ => ColoredBox(color: context.scheme.surface),
      },
    ),
  );
}

/// Only possible if the data built into the app is damaged.
class const _DataProblem() extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Material(
    child: Center(
      child: Padding(
        padding: const .all(20),
        child: Text(
          'Guida’s campus data can’t be read. Reinstall the app to fix it.',
          style: context.text.titleLarge,
        ),
      ),
    ),
  );
}
