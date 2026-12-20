import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_storage.dart';
import 'firebase_start.dart';

enum SendResult {
  sent,

  /// Not accepted: the report is already there, or the rules refuse it.
  refused,

  /// Not accepted, but App Check may be the reason and not the report.
  unchecked,
}

/// Where reports go. Replaced in tests.
abstract class ReportSink {
  /// Throws when there is no connection.
  Future<SendResult> send(String id, Map<String, Object?> report);
}

final reportSinkProvider = Provider<ReportSink>((ref) => _FirestoreReports());

class _FirestoreReports implements ReportSink {
  @override
  Future<SendResult> send(String id, Map<String, Object?> report) async {
    final database = await openFirestore();
    final created = DateTime.parse(report['createdAt']! as String);
    try {
      // A transaction fails without a connection. A plain write would wait in
      // Firestore's own queue, out of sight of the app.
      await database
          .runTransaction(
            (transaction) async =>
                transaction.set(database.doc('reports/$id'), {
                  ...report,
                  'createdAt': Timestamp.fromDate(created),
                  'sentAt': FieldValue.serverTimestamp(),
                }),
            maxAttempts: 1,
          )
          .timeout(const Duration(seconds: 20));
      return .sent;
    } on FirebaseException catch (error) {
      if (error.code case 'permission-denied' || 'invalid-argument') {
        return await passesAppCheck() ? .refused : .unchecked;
      }
      rethrow;
    }
  }
}

/// Sends what waits in the [ReportOutbox], oldest first.
class ReportSender(final Ref _ref) {
  static const _retry = Duration(minutes: 1);

  /// How often a report may be refused before it is given up.
  static const _mostRefusals = 5;

  bool _isSending = false;
  Timer? _again;

  /// Keeps the report on the phone first, so it is never lost.
  void report(
    ReportKind kind, {
    String? placeId,
    String? routeId,
    String note = '',
  }) {
    _outbox.add(kind, placeId: placeId, routeId: routeId, note: note);
    unawaited(send());
  }

  Future<void> send() async {
    if (_isSending) return;
    _isSending = true;
    _again?.cancel();
    final skipped = <String>{};
    try {
      for (var next = _next(skipped); next != null; next = _next(skipped)) {
        final (:id, :report) = next;
        final refusals = report.remove('refusals') as int? ?? 0;
        switch (await _ref.read(reportSinkProvider).send(id, report)) {
          case .sent:
            _outbox.remove(id);
          case .refused when refusals + 1 >= _mostRefusals:
            _outbox.remove(id);
          case .refused:
            skipped.add(id);
            _outbox.refused(id, refusals + 1);
          case .unchecked:
            // Kept without counting, for when the app is opened again.
            skipped.add(id);
        }
      }
    } catch (error) {
      // Being offline is normal. The reports stay for the next try.
      debugPrint('Reports are waiting: $error');
      if (_ref.mounted) _again = Timer(_retry, send);
    } finally {
      _isSending = false;
    }
  }

  void stop() => _again?.cancel();

  ReportOutbox get _outbox => _ref.read(reportOutboxProvider.notifier);

  ({String id, Map<String, Object?> report})? _next(Set<String> skipped) {
    if (!_ref.mounted) return null;
    for (final stored in _ref.read(reportOutboxProvider).reversed) {
      final report = jsonDecode(stored) as Map<String, Object?>;
      final id = report.remove('id')! as String;
      if (!skipped.contains(id)) return (id: id, report: report);
    }
    return null;
  }
}

final reportSenderProvider = Provider<ReportSender>((ref) {
  final sender = ReportSender(ref);
  ref.onDispose(sender.stop);
  return sender;
});
