import 'dart:math';
import 'dart:ui';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/find/find_screen.dart';
import '../../features/map/map_place_list.dart';
import '../../features/saved/saved_screen.dart';
import '../theme/guida_theme.dart';
import '../widgets/common.dart';

const _tabs = [
  (icon: Icons.search, label: 'Find'),
  (icon: Icons.map_outlined, label: 'Map'),
  (icon: Icons.bookmark_outline, label: 'Saved'),
];

/// Tabs along the bottom on phones and down the side on wider windows.
class const HomeShell({
  super.key,
  required final StatefulNavigationShell shell,
  required final bool showsDetail,
  final String? selectedPlace,
}) extends StatelessWidget {
  void _open(int index) =>
      shell.goBranch(index, initialLocation: index == shell.currentIndex);

  @override
  Widget build(BuildContext context) {
    final size = WindowSize.of(context);
    if (size == .phone) {
      return Scaffold(
        // Pages show through the bar.
        extendBody: true,
        body: shell,
        bottomNavigationBar: showsDetail
            ? null
            : _BottomBar(selected: shell.currentIndex, onSelected: _open),
      );
    }
    return Scaffold(
      body: Row(
        children: [
          SafeArea(
            right: false,
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: IntrinsicHeight(
                    child: NavigationRail(
                      selectedIndex: shell.currentIndex,
                      onDestinationSelected: _open,
                      labelType: .all,
                      destinations: [
                        for (final tab in _tabs)
                          NavigationRailDestination(
                            icon: Icon(tab.icon),
                            label: Text(tab.label),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const VerticalDivider(),
          if (size == .wide) ...[
            SizedBox(
              width: 380,
              child: switch (shell.currentIndex) {
                0 => FindScreen(selectedPlace: selectedPlace),
                1 => MapPlaceList(selectedPlace: selectedPlace),
                _ => SavedScreen(selectedPlace: selectedPlace),
              },
            ),
            const VerticalDivider(),
          ],
          Expanded(child: shell),
        ],
      ),
    );
  }
}

/// A slim, see-through bar with its tabs centred from top to bottom.
class const _BottomBar({
  required final int selected,
  required final ValueChanged<int> onSelected,
}) extends StatelessWidget {
  /// 65% transparent.
  static const _opacity = 0.35;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.paddingOf(context).bottom;
    // A swipe area only needs a small gap, so the same gap goes above the
    // tabs. Android's three buttons are taller and must stay clear.
    final swipes = inset > 0 && inset <= 34;
    final top = swipes ? min(inset, 16.0) : 4.0;
    final bottom = swipes ? top : inset + 4;
    // NavigationBar stops its labels growing at 1.3 times.
    final label = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: 1.3)
        .scale(14);
    return ClipRect(
      child: BackdropFilter(
        // Blurs the page behind, so the labels stay readable.
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          padding: .only(top: top, bottom: bottom),
          decoration: BoxDecoration(
            color: context.scheme.surface.withValues(alpha: _opacity),
            border: Border(top: Divider.createBorderSide(context)),
          ),
          child: MediaQuery.removePadding(
            context: context,
            removeBottom: true,
            child: NavigationBar(
              height: 38 + label * 1.2,
              backgroundColor: Colors.transparent,
              selectedIndex: selected,
              onDestinationSelected: onSelected,
              destinations: [
                for (final tab in _tabs)
                  NavigationDestination(icon: Icon(tab.icon), label: tab.label),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
