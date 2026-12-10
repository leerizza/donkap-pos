import 'package:hive/hive.dart';

import 'hive_database.dart';

/// One idempotent write: store [value] under [key] in box [box]
/// (or delete the key when [value] is null).
class JournalWrite {
  final String box;
  final dynamic key;
  final Object? value;

  const JournalWrite(this.box, this.key, this.value);

  Map<String, dynamic> toMap() => {'box': box, 'key': key, 'value': value};
}

/// Redo journal for operations that touch several Hive boxes.
///
/// Hive has no transaction spanning boxes, so a multi-box operation is
/// written first as ONE journal record holding every final value (absolute
/// stock, full records — never deltas). Then each write is applied and the
/// record is removed. A crash before the record is stored leaves no trace
/// (Hive drops torn frames on open); a crash after it is stored is finished
/// by [recover] on the next start. Because every write is an absolute put,
/// re-applying a record is harmless. See docs/TRANSACTION_INTEGRITY.md.
///
/// Operations are serialised through [run] so validation and the journal
/// record are computed from the same persisted state.
class OperationJournal {
  final Box Function() _box;
  final Box Function(String name) _target;

  OperationJournal({Box Function()? box, Box Function(String name)? target})
      : _box = box ?? (() => HiveDatabase.journalBox),
        _target = target ?? HiveDatabase.boxByName;

  Future<void> _tail = Future.value();

  /// Runs [action] after every previously queued action has finished.
  Future<T> run<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then((_) {}, onError: (_) {});
    return result;
  }

  bool get hasPending => _box().isNotEmpty;

  bool isPending(String operationId) => _box().containsKey(operationId);

  /// Records [writes] durably, applies them, then clears the record.
  /// Must be called from inside [run].
  Future<void> commit(
      String operationId, String type, List<JournalWrite> writes,
      {Future<void> Function(int applied)? afterEachWrite}) async {
    await _box().put(operationId, {
      'type': type,
      'createdAtMs': DateTime.now().millisecondsSinceEpoch,
      'writes': writes.map((w) => w.toMap()).toList(),
    });
    await _apply(operationId, afterEachWrite: afterEachWrite);
  }

  Future<void> _apply(String operationId,
      {Future<void> Function(int applied)? afterEachWrite}) async {
    final record = (_box().get(operationId) as Map).cast<String, dynamic>();
    final writes = (record['writes'] as List).cast<Map>();
    for (var i = 0; i < writes.length; i++) {
      final w = writes[i];
      final box = _target(w['box'] as String);
      if (w['value'] == null) {
        await box.delete(w['key']);
      } else {
        await box.put(w['key'], w['value']);
      }
      if (afterEachWrite != null) await afterEachWrite(i + 1);
    }
    await _box().delete(operationId);
  }

  /// Finishes every recorded but unfinished operation. Must be called from
  /// inside [run]; operations call it first so a retry never builds on a
  /// half-applied state.
  Future<int> applyPending() async {
    final ids = _box().keys.toList();
    for (final id in ids) {
      await _apply(id as String);
    }
    return ids.length;
  }

  /// Finishes operations interrupted by a crash. Returns how many were
  /// completed. Call once at start-up before any new operation.
  Future<int> recover() => run(applyPending);
}
