import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/store.dart';
import '../repositories/store_repository.dart';

/// Firestoreを使った StoreRepository の実装。
/// パス: users/{uid}/stores/{storeId}
class FirestoreStoreRepository implements StoreRepository {
  FirestoreStoreRepository(this._uid, {FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final String _uid;
  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _storesRef =>
      _firestore.collection('users').doc(_uid).collection('stores');

  Store _fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return Store(
      id: doc.id,
      name: data['name'] as String,
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      updatedAt: (data['updatedAt'] as Timestamp).toDate(),
    );
  }

  @override
  Stream<List<Store>> watchStores() {
    return _storesRef.orderBy('name').snapshots().map(
          (snapshot) => snapshot.docs.map(_fromDoc).toList(),
        );
  }

  @override
  Future<Store> addStore(String name) async {
    final now = DateTime.now();
    final docRef = await _storesRef.add({
      'name': name,
      'createdAt': now,
      'updatedAt': now,
    });
    return Store(id: docRef.id, name: name, createdAt: now, updatedAt: now);
  }

  @override
  Future<void> updateStore(String storeId, String name) async {
    await _storesRef.doc(storeId).update({
      'name': name,
      'updatedAt': DateTime.now(),
    });
  }

  @override
  Future<void> deleteStore(String storeId) async {
    await _storesRef.doc(storeId).delete();
  }
}
