import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/game_record.dart';
import '../../models/game_result.dart';
import '../../models/machine_category.dart';
import '../repositories/record_repository.dart';

/// Firestoreを使った RecordRepository の実装。
/// パス: users/{uid}/records/{recordId} (トップレベルコレクション)
class FirestoreRecordRepository implements RecordRepository {
  FirestoreRecordRepository(this._uid, {FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final String _uid;
  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _recordsRef =>
      _firestore.collection('users').doc(_uid).collection('records');

  GameRecord _fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return GameRecord(
      id: doc.id,
      date: (data['date'] as Timestamp).toDate(),
      storeId: data['storeId'] as String,
      storeName: data['storeName'] as String,
      machineId: data['machineId'] as String,
      machineName: data['machineName'] as String,
      category: MachineCategory.fromName(data['category'] as String),
      amount: data['amount'] as int,
      result: GameResult.fromName(data['result'] as String),
      memo: data['memo'] as String? ?? '',
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      updatedAt: (data['updatedAt'] as Timestamp).toDate(),
    );
  }

  @override
  Stream<List<GameRecord>> watchRecords({
    DateTime? from,
    DateTime? to,
    String? storeId,
    String? machineId,
  }) {
    Query<Map<String, dynamic>> query = _recordsRef.orderBy('date',
        descending: true);

    if (from != null) {
      query = query.where('date', isGreaterThanOrEqualTo: from);
    }
    if (to != null) {
      query = query.where('date', isLessThanOrEqualTo: to);
    }
    if (storeId != null) {
      query = query.where('storeId', isEqualTo: storeId);
    }
    if (machineId != null) {
      query = query.where('machineId', isEqualTo: machineId);
    }

    return query.snapshots().map(
          (snapshot) => snapshot.docs.map(_fromDoc).toList(),
        );
  }

  @override
  Future<GameRecord> addRecord(GameRecord record) async {
    final now = DateTime.now();
    final data = record.toMap()
      ..['createdAt'] = now
      ..['updatedAt'] = now;
    final docRef = await _recordsRef.add(data);
    return record.copyWith(id: docRef.id, createdAt: now, updatedAt: now);
  }

  @override
  Future<void> updateRecord(GameRecord record) async {
    final data = record.toMap()..['updatedAt'] = DateTime.now();
    await _recordsRef.doc(record.id).update(data);
  }

  @override
  Future<void> deleteRecord(String recordId) async {
    await _recordsRef.doc(recordId).delete();
  }
}
