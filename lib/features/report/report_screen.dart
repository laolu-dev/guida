import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/routing/router.dart';
import '../../core/theme/guida_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/app_storage.dart';
import '../../data/catalogue_repository.dart';
import '../../data/report_sender.dart';

const _reasons = {
  ReportKind.wrongDirections: 'The directions are wrong',
  ReportKind.movedOrClosed: 'The place has moved or closed',
  ReportKind.missing: 'Something is missing',
  ReportKind.other: 'Something else',
};

class const ReportScreen({
  super.key,
  final String? placeId,
  final String? routeId,
  final String? looking,
}) extends ConsumerStatefulWidget {
  @override
  ConsumerState<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends ConsumerState<ReportScreen> {
  late final _note = TextEditingController(text: widget.looking);
  late ReportKind _kind = widget.routeId == null
      ? ReportKind.missing
      : ReportKind.wrongDirections;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _leave() => context.canPop() ? context.pop() : context.go(Routes.find);

  void _save() {
    if (widget.placeId == null && _note.text.trim().isEmpty) {
      setState(() => _error = 'Tell us which place you were looking for.');
      return;
    }
    ref
        .read(reportSenderProvider)
        .report(
          _kind,
          placeId: widget.placeId,
          routeId: widget.routeId,
          note: _note.text,
        );
    showMessage(context, 'Thank you. Reports are sent when you’re online.');
    _leave();
  }

  @override
  Widget build(BuildContext context) {
    final place = ref.watch(catalogueProvider).placeById(widget.placeId ?? '');
    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: .topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const .fromLTRB(20, 4, 20, 32),
              children: [
                Align(
                  alignment: .centerLeft,
                  child: IconButton(
                    onPressed: _leave,
                    tooltip: 'Back',
                    icon: const Icon(Icons.arrow_back),
                  ),
                ),
                Semantics(
                  header: true,
                  child: Text(
                    place == null ? 'What’s missing?' : 'What’s wrong?',
                    style: context.text.headlineLarge,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  place?.name ?? 'A place we don’t list',
                  style: context.text.bodyLarge?.copyWith(
                    color: context.colors.muted,
                  ),
                ),
                const SizedBox(height: 12),
                if (place != null)
                  RadioGroup<ReportKind>(
                    groupValue: _kind,
                    onChanged: (kind) => setState(() => _kind = kind ?? _kind),
                    child: Column(
                      children: [
                        for (final MapEntry(:key, :value) in _reasons.entries)
                          RadioListTile<ReportKind>(
                            value: key,
                            contentPadding: .zero,
                            title: Text(value, style: context.text.titleMedium),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),
                Text(
                  place == null
                      ? 'What were you looking for?'
                      : 'Tell us more (optional)',
                  style: context.text.titleLarge,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _note,
                  minLines: 4,
                  maxLines: 8,
                  maxLength: ReportOutbox.noteLimit,
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  decoration: InputDecoration(
                    errorText: _error,
                    semanticCounterText: '',
                  ),
                ),
                Text(
                  'Sent without your name or position. Please leave out names and phone numbers.',
                  style: context.text.bodySmall,
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _save,
                  child: const Text('Send report'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
