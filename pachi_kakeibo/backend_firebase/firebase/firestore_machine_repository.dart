import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/machine.dart';
import '../../models/machine_category.dart';
import '../repositories/machine_repository.dart';

/// Firestoreを使った MachineRepository の実装。
/// パス: users/{uid}/stores/{storeId}/machines/{machineId}
class FirestoreMachineRepository implements MachineRepository {
  FirestoreMachineRepository(this._uid, {FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final String _uid;
  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _machinesRef(String storeId) =>
      _firestore
          .collection('users')
          .doc(_uid)
          .collection('stores')
          .doc(storeId)
          .collection('machines');

  Machine _fromDoc(
    String storeId,
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data()!;
    return Machine(
      id: doc.id,
      storeId: storeId,
      name: data['name'] as String,
      category: MachineCategory.fromName(data['category'] as String),
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      updatedAt: (data['updatedAt'] as Timestamp).toDate(),
    );
  }

  @override
  Stream<List<Machine>> watchMachines(String storeId) {
    return _machinesRef(storeId).orderBy('name').snapshots().map(
          (snapshot) =>
              snapshot.docs.map((doc) => _fromDoc(storeId, doc)).toList(),
        );
  }

  @override
  Future<Machine> addMachine(
    String storeId,
    String name,
    MachineCategory category,
  ) async {
    final now = DateTime.now();
    final docRef = await _machinesRef(storeId).add({
      'name': name,
      'category': category.name,
      'createdAt': now,
      'updatedAt': now,
    });
    return Machine(
      id: docRef.id,
      storeId: storeId,
      name: name,
      category: category,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  Future<void> updateMachine(
    String storeId,
    String machineId,
    String name,
    MachineCategory category,
  ) async {
    await _machinesRef(storeId).doc(machineId).update({
      'name': name,
      'category': category.name,
      'updatedAt': DateTime.now(),
    });
  }

  @override
  Future<void> deleteMachine(String storeId, String machineId) async {
    await _machinesRef(storeId).doc(machineId).delete();
  }
}
