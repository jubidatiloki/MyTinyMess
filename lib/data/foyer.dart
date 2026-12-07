import 'dart:math';

/// Foyer partagé (étape 2 de la synchronisation) : plusieurs comptes
/// utilisent le même espace en ligne.
///
/// - Chaque compte a son espace personnel (identifiant = son uid) ;
/// - un membre de l'espace crée un code d'invitation (valable 48 h) ;
/// - un autre compte entre ce code : il devient membre et son appareil
///   utilise désormais l'espace du foyer ;
/// - quitter le foyer : retour à son espace personnel.

/// Erreur du foyer, avec un message en français.
class ErreurFoyer implements Exception {
  const ErreurFoyer(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Code d'invitation dans un foyer.
class Invitation {
  const Invitation({required this.code, required this.expire});

  final String code;
  final DateTime expire;
}

/// Membre d'un foyer.
class MembreFoyer {
  const MembreFoyer({required this.uid, required this.nom});

  final String uid;
  final String nom;
}

/// Durée de validité d'un code d'invitation.
const dureeInvitation = Duration(hours: 48);

/// Lettres des codes : sans 0/O ni 1/I/L, faciles à recopier.
const _lettresCode = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

/// Nouveau code d'invitation (6 caractères).
String nouveauCode([Random? hasard]) {
  final r = hasard ?? Random.secure();
  return [
    for (var i = 0; i < 6; i++) _lettresCode[r.nextInt(_lettresCode.length)],
  ].join();
}

/// Code saisi, mis au propre (majuscules, sans espaces ni tirets).
String nettoyerCode(String saisi) =>
    saisi.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

abstract class ServiceFoyer {
  /// false : pas de foyer partagé (pas de compte en ligne).
  bool get disponible;

  /// Espace utilisé par un compte : celui du foyer rejoint, ou le sien.
  /// Un foyer dont le compte a été retiré n'est plus proposé.
  Future<String> espaceDe(String uid);

  /// Crée un code pour inviter quelqu'un dans [espace].
  Future<Invitation> inviter({
    required String uid,
    required String nom,
    required String espace,
  });

  /// Rejoint le foyer d'un code ; renvoie l'espace du foyer.
  Future<String> rejoindre({
    required String uid,
    required String nom,
    required String code,
  });

  /// Quitte le foyer [espace] : retour à l'espace personnel.
  Future<void> quitter({required String uid, required String espace});

  /// Membres de [espace] (le propriétaire en premier).
  Future<List<MembreFoyer>> membres(String espace);
}

/// Pas de foyer : chacun son espace.
class AucunFoyer implements ServiceFoyer {
  const AucunFoyer();

  static const _message = ErreurFoyer(
    'Le foyer partagé n\'est pas disponible.',
  );

  @override
  bool get disponible => false;
  @override
  Future<String> espaceDe(String uid) async => uid;
  @override
  Future<Invitation> inviter({
    required String uid,
    required String nom,
    required String espace,
  }) => Future.error(_message);
  @override
  Future<String> rejoindre({
    required String uid,
    required String nom,
    required String code,
  }) => Future.error(_message);
  @override
  Future<void> quitter({required String uid, required String espace}) async {}
  @override
  Future<List<MembreFoyer>> membres(String espace) async => const [];
}

/// Foyers en mémoire, pour les tests (partagé entre plusieurs comptes).
class FoyerMemoire implements ServiceFoyer {
  FoyerMemoire({DateTime Function()? maintenant})
    : _maintenant = maintenant ?? DateTime.now;

  final DateTime Function() _maintenant;

  /// Espace choisi par chaque compte (absent : le sien).
  final Map<String, String> espaces = {};

  /// Membres invités de chaque espace : uid → nom.
  final Map<String, Map<String, String>> invites = {};

  /// Noms connus des propriétaires.
  final Map<String, String> noms = {};
  final Map<String, ({String espace, DateTime expire})> _codes = {};

  @override
  bool get disponible => true;

  @override
  Future<String> espaceDe(String uid) async {
    final e = espaces[uid];
    if (e == null || e == uid) {
      return uid;
    }
    if (invites[e]?.containsKey(uid) ?? false) {
      return e;
    }
    espaces.remove(uid);
    return uid;
  }

  @override
  Future<Invitation> inviter({
    required String uid,
    required String nom,
    required String espace,
  }) async {
    if (uid == espace) {
      noms[uid] = nom;
    }
    final code = nouveauCode();
    final expire = _maintenant().add(dureeInvitation);
    _codes[code] = (espace: espace, expire: expire);
    return Invitation(code: code, expire: expire);
  }

  @override
  Future<String> rejoindre({
    required String uid,
    required String nom,
    required String code,
  }) async {
    final c = _codes[nettoyerCode(code)];
    if (c == null || c.expire.isBefore(_maintenant())) {
      throw const ErreurFoyer('Code inconnu ou expiré.');
    }
    if (c.espace == uid) {
      throw const ErreurFoyer('Ce code est celui de votre propre foyer.');
    }
    (invites[c.espace] ??= {})[uid] = nom;
    espaces[uid] = c.espace;
    return c.espace;
  }

  @override
  Future<void> quitter({required String uid, required String espace}) async {
    invites[espace]?.remove(uid);
    espaces.remove(uid);
  }

  @override
  Future<List<MembreFoyer>> membres(String espace) async => [
    MembreFoyer(uid: espace, nom: noms[espace] ?? 'Propriétaire'),
    for (final m in (invites[espace] ?? const <String, String>{}).entries)
      MembreFoyer(uid: m.key, nom: m.value),
  ];
}
