import 'dart:async';

/// Compte en ligne (synchronisation entre appareils). L'interface permet de
/// remplacer Firebase par un faux compte dans les tests.

/// Utilisateur connecté.
class Utilisateur {
  const Utilisateur({required this.uid, this.email, this.nom});

  /// Identifiant unique du compte (Firebase).
  final String uid;
  final String? email;

  /// Nom affiché (compte Google).
  final String? nom;
}

/// Erreur de connexion, avec un message en français.
class ErreurCompte implements Exception {
  const ErreurCompte(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Connexion, création de compte, déconnexion et suppression.
abstract class ServiceCompte {
  /// false : pas de compte possible sur cette plateforme (Windows).
  bool get disponible;

  /// Utilisateur connecté, ou null.
  Utilisateur? get actuel;

  /// Connexions et déconnexions (y compris celle retrouvée au démarrage).
  Stream<Utilisateur?> get changements;

  Future<void> connexionGoogle();
  Future<void> connexionEmail(String email, String motDePasse);
  Future<void> creerCompte(String email, String motDePasse);

  /// Envoie un e-mail pour choisir un nouveau mot de passe.
  Future<void> motDePasseOublie(String email);
  Future<void> deconnexion();

  /// Supprime le compte (les données en ligne sont supprimées avant).
  Future<void> supprimerCompte();
}

/// Plateforme sans compte (Windows) : tout reste sur l'appareil.
class AucunCompte implements ServiceCompte {
  const AucunCompte();

  static const _message = ErreurCompte(
    'Le compte n\'est pas disponible sur cet appareil.',
  );

  @override
  bool get disponible => false;
  @override
  Utilisateur? get actuel => null;
  @override
  Stream<Utilisateur?> get changements => const Stream.empty();
  @override
  Future<void> connexionGoogle() => Future.error(_message);
  @override
  Future<void> connexionEmail(String email, String motDePasse) =>
      Future.error(_message);
  @override
  Future<void> creerCompte(String email, String motDePasse) =>
      Future.error(_message);
  @override
  Future<void> motDePasseOublie(String email) => Future.error(_message);
  @override
  Future<void> deconnexion() async {}
  @override
  Future<void> supprimerCompte() async {}
}

/// Faux compte pour les tests : connexion immédiate.
class CompteMemoire implements ServiceCompte {
  CompteMemoire({Utilisateur? deja}) : _actuel = deja;

  Utilisateur? _actuel;
  final _flux = StreamController<Utilisateur?>.broadcast();

  void _changer(Utilisateur? u) {
    _actuel = u;
    _flux.add(u);
  }

  @override
  bool get disponible => true;
  @override
  Utilisateur? get actuel => _actuel;
  @override
  Stream<Utilisateur?> get changements => _flux.stream;
  @override
  Future<void> connexionGoogle() async => _changer(
    const Utilisateur(uid: 'uid-test', email: 'test@example.org', nom: 'Test'),
  );
  @override
  Future<void> connexionEmail(String email, String motDePasse) async {
    if (motDePasse.length < 6) {
      throw const ErreurCompte('E-mail ou mot de passe incorrect.');
    }
    _changer(Utilisateur(uid: 'uid-$email', email: email));
  }

  @override
  Future<void> creerCompte(String email, String motDePasse) =>
      connexionEmail(email, motDePasse);
  @override
  Future<void> motDePasseOublie(String email) async {}
  @override
  Future<void> deconnexion() async => _changer(null);
  @override
  Future<void> supprimerCompte() async => _changer(null);
}
