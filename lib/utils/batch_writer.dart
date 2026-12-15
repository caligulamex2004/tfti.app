import 'package:cloud_firestore/cloud_firestore.dart';

/// Wraps Firestore [WriteBatch] writes and automatically flushes/re-allocates
/// a fresh batch before hitting Firestore's 500-operation per-batch limit.
class ChunkedBatchWriter {
  final FirebaseFirestore _firestore;
  final int maxOpsPerBatch;

  WriteBatch _batch;
  int _pendingOps = 0;
  int _totalCommittedOps = 0;

  ChunkedBatchWriter({
    FirebaseFirestore? firestore,
    this.maxOpsPerBatch = 450,
  }) : assert(maxOpsPerBatch > 0 && maxOpsPerBatch <= 500),
       _firestore = firestore ?? FirebaseFirestore.instance,
       _batch = (firestore ?? FirebaseFirestore.instance).batch();

  int get pendingOps => _pendingOps;
  int get totalCommittedOps => _totalCommittedOps;

  Future<void> set(
    DocumentReference<Object?> ref,
    Map<String, dynamic> data, [
    SetOptions? options,
  ]) async {
    _batch.set(ref, data, options);
    await _recordOp();
  }

  Future<void> update(
    DocumentReference<Object?> ref,
    Map<Object, Object?> data,
  ) async {
    _batch.update(ref, data);
    await _recordOp();
  }

  Future<void> delete(DocumentReference<Object?> ref) async {
    _batch.delete(ref);
    await _recordOp();
  }

  Future<void> _recordOp() async {
    _pendingOps++;
    if (_pendingOps >= maxOpsPerBatch) {
      await commit();
    }
  }

  /// Commits any pending writes and allocates a fresh [WriteBatch] so the
  /// writer remains safe to reuse if additional operations are queued later.
  Future<void> commit() async {
    if (_pendingOps == 0) return;
    await _batch.commit();
    _totalCommittedOps += _pendingOps;
    _batch = _firestore.batch();
    _pendingOps = 0;
  }
}
