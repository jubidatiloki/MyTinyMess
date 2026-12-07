import 'package:cloud_firestore/cloud_firestore.dart';

import 'foyer.dart';

/// Foyer partagé dans Firestore :
/// - `utilisateurs/{uid}` : `espace` utilisé par le compte ;
/// - `espaces/{espace}` : `nom` du propriétaire, `membres` (uid → nom) ;
/// - `codes/{code}` : `espace`, `creePar`, `expire` (invitation).
/// Les règles de sécurité (`firestore.rules`) vérifient chaque étape.
class FoyerFirestore implements ServiceFoyer {
  FoyerFirestore([FirebaseFirestore? base])
    : _base = base ?? FirebaseFirestore.instance;

  final FirebaseFirestore _base;

  DocumentReference<Map<String, dynamic>> _utilisateur(String uid) =>
      _base.collection('utilisateurs').doc(uid);
  DocumentReference<Map<String, dynamic>> _espace(String espace) =>
      _base.collection('espaces').doc(espace);
  DocumentReference<Map<String, dynamic>> _code(String code) =>
      _base.collection('codes').doc(code);

  @override
  bool get disponible => true;

  @override
  Future<String> espaceDe(String uid) async {
    final e = (await _utilisateur(uid).get()).data()?['espace'];
    if (e is! String || e.isEmpty || e == uid) {
      return uid;
    }
    try {
      final membres = (await _espace(e).get()).data()?['membres'];
      if (membres is Map && membres.containsKey(uid)) {
        return e;
      }
    } on FirebaseException {
      // Plus membre (retiré du foyer) : lecture refusée.
    }
    await _utilisateur(uid).set({'espace': uid});
    return uid;
  }

  @override
  Future<Invitation> inviter({
    required String uid,
    required String nom,
    required String espace,
  }) async {
    if (uid == espace) {
      await _espace(
        espace,
      ).set({'proprietaire': espace, 'nom': nom}, SetOptions(merge: true));
    }
    final code = nouveauCode();
    final expire = DateTime.now().add(dureeInvitation);
    await _code(code).set({
      'espace': espace,
      'creePar': uid,
      'expire': Timestamp.fromDate(expire),
    });
    return Invitation(code: code, expire: expire);
  }

  @override
  Future<String> rejoindre({
    required String uid,
    required String nom,
    required String code,
  }) async {
    final c = nettoyerCode(code);
    const inconnu = ErreurFoyer('Code inconnu ou expiré.');
    if (c.length != 6) {
      throw inconnu;
    }
    final d = (await _code(c).get()).data();
    final espace = d?['espace'];
    final expire = d?['expire'];
    if (espace is! String ||
        expire is! Timestamp ||
        expire.toDate().isBefore(DateTime.now())) {
      throw inconnu;
    }
    if (espace == uid) {
      throw const ErreurFoyer('Ce code est celui de votre propre foyer.');
    }
    try {
      await _espace(espace).update({'membres.$uid': nom, 'dernierCode': c});
    } on FirebaseException {
      throw inconnu;
    }
    await _utilisateur(uid).set({'espace': espace});
    return espace;
  }

  @override
  Future<void> quitter({required String uid, required String espace}) async {
    if (espace != uid) {
      try {
        await _espace(espace).update({'membres.$uid': FieldValue.delete()});
      } on FirebaseException {
        // Déjà retiré du foyer.
      }
    }
    await _utilisateur(uid).set({'espace': uid});
  }

  @override
  Future<List<MembreFoyer>> membres(String espace) async {
    final d = (await _espace(espace).get()).data() ?? const {};
    final membres = d['membres'];
    return [
      MembreFoyer(uid: espace, nom: '${d['nom'] ?? 'Propriétaire'}'),
      if (membres is Map)
        for (final m in membres.entries)
          MembreFoyer(uid: '${m.key}', nom: '${m.value}'),
    ];
  }
}
