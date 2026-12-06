import 'package:cloud_firestore/cloud_firestore.dart';

import 'distant.dart';

/// Espace en ligne dans Firestore : `espaces/{espace}/{clé}/{id}`.
/// Étape 1 : l'espace est celui du compte (son uid).
class DistantFirestore implements Distant {
  DistantFirestore(this.espace, [FirebaseFirestore? base])
    : _base = base ?? FirebaseFirestore.instance;

  final String espace;
  final FirebaseFirestore _base;

  DocumentReference<Map<String, dynamic>> get _espace =>
      _base.collection('espaces').doc(espace);

  CollectionReference<Map<String, dynamic>> _collection(String cle) =>
      _espace.collection(cle);

  /// Crée la fiche de l'espace (propriétaire), utile pour le foyer partagé.
  @override
  Future<void> preparer() => _espace.set({
    'proprietaire': espace,
    'modifieLe': FieldValue.serverTimestamp(),
  }, SetOptions(merge: true));

  @override
  Stream<List<Map<String, dynamic>>> ecouter(String cle) => _collection(
    cle,
  ).snapshots().map((s) => ordonner(s.docs.map((d) => d.data())));

  @override
  Future<List<Map<String, dynamic>>> lire(String cle) async =>
      ordonner((await _collection(cle).get()).docs.map((d) => d.data()));

  @override
  Future<void> appliquer(
    String cle, {
    List<Map<String, dynamic>> ecrits = const [],
    List<String> supprimes = const [],
  }) async {
    // Lots de 400 opérations (limite Firestore : 500 par lot).
    final operations = <void Function(WriteBatch)>[
      for (final e in ecrits)
        (b) => b.set(_collection(cle).doc('${e['id']}'), e),
      for (final id in supprimes) (b) => b.delete(_collection(cle).doc(id)),
    ];
    for (var i = 0; i < operations.length; i += 400) {
      final lot = _base.batch();
      for (final o in operations.skip(i).take(400)) {
        o(lot);
      }
      await lot.commit();
    }
  }

  @override
  Future<void> toutSupprimer(List<String> cles) async {
    for (final cle in cles) {
      final docs = (await _collection(cle).get()).docs;
      await appliquer(cle, supprimes: [for (final d in docs) d.id]);
    }
    await _espace.delete();
  }
}
