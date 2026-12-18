import 'package:material_ui/material_ui.dart';

import '../../domain/place.dart';
import '../theme/guida_theme.dart';

/// Widths from docs/design.md. They follow the window, not the device type.
enum WindowSize {
  phone,
  medium,
  wide;

  static WindowSize of(BuildContext context) {
    final Size(:width, :height) = MediaQuery.sizeOf(context);
    if (width >= 840 && height >= 500) return wide;
    return width >= 600 ? medium : phone;
  }
}

/// A filled button in the quieter panel colour.
class const SoftButton({
  super.key,
  required final String label,
  required final VoidCallback? onPressed,
  final IconData? icon,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: onPressed,
    icon: icon == null ? null : Icon(icon, size: 24),
    label: Text(label, textAlign: .center),
    style: FilledButton.styleFrom(
      backgroundColor: context.colors.panel,
      foregroundColor: context.scheme.onSurface,
    ),
  );
}

class const SectionHeading(final String text, {super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Padding(
      padding: const .fromLTRB(20, 24, 20, 4),
      child: Text(text, style: context.text.titleLarge),
    ),
  );
}

/// A tappable line with a name and a supporting line.
class const ListRow({
  super.key,
  required final String title,
  final String? subtitle,
  final VoidCallback? onTap,
  final Widget? leading,
  final Widget? trailing,
  final bool selected = false,
  final double indent = 20,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: onTap != null,
      selected: selected ? true : null,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          margin: .only(left: indent, right: 20),
          padding: const .symmetric(vertical: 10),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: context.colors.line)),
          ),
          child: Row(
            spacing: 14,
            children: [
              ?leading,
              Expanded(
                child: Column(
                  crossAxisAlignment: .start,
                  mainAxisAlignment: .center,
                  children: [
                    Text(
                      title,
                      style: context.text.titleMedium?.copyWith(
                        color: selected ? context.colors.link : null,
                      ),
                    ),
                    if (subtitle case final subtitle?)
                      Text(subtitle, style: context.text.bodySmall),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    ),
  );
}

class const PlaceRow({
  super.key,
  required final Place place,
  required final VoidCallback onTap,
  final bool selected = false,
  final double indent = 20,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ListRow(
    title: place.name,
    subtitle: place.summary,
    onTap: onTap,
    selected: selected,
    indent: indent,
    trailing: Icon(Icons.chevron_right, color: context.colors.muted),
  );
}

/// Explains an empty screen and offers a way forward.
class const EmptyMessage({
  super.key,
  required final String text,
  required final List<Widget> actions,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const .all(20),
    child: Column(
      crossAxisAlignment: .start,
      spacing: 16,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            text,
            style: context.text.bodyLarge?.copyWith(fontSize: 19),
          ),
        ),
        ...actions,
      ],
    ),
  );
}

void showMessage(BuildContext context, String text, {SnackBarAction? action}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(text), action: action, persist: false),
    );
}
