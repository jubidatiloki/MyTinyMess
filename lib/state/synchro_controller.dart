import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/compte.dart';
import '../data/depot_synchronise.dart';
import '../data/distant.dart';

enum EtatSynchro {
  /// Aucun compte connecté : tout reste sur l'appareil.
  horsLigne('Sur cet appareil seulement'),
  enCours('Synchronisation…'),
  synchronise('Synchronisé'),
  erreur('Synchronisation impossible');

  const EtatSynchro(this.libelle);
  final String libelle;
}

/// Compte en ligne et synchronisation des données (étape 1 : retrouver ses
/// données sur tous ses appareils).
class SynchroController extends ChangeNotifier {
  SynchroController({
    required this.compte,
    required this.depot,
    required this.distantPour,
  });

  final ServiceCompte compte;
  final DepotSynchronise depot;

  /// Espace en ligne d'un compte (Firestore, ou mémoire dans les tests).
  final Distant Function(String uid) distantPour;

  /// Marqueur local : comptes déjà réunis avec cet appareil.
  static const cleMarqueur = 'synchro';

  EtatSynchro _etat = EtatSynchro.horsLigne;
  String? _message;
  Utilisateur? _utilisateur;
  StreamSubscription<Utilisateur?>? _ecoute;
  Future<void> _file = Future.value();

  EtatSynchro get etat => _etat;
  String? get message => _message;
  Utilisateur? get utilisateur => _utilisateur;
  bool get disponible => compte.disponible;

  /// Suit les connexions (celle retrouvée au démarrage comprise).
  void demarrer() {
    _ecoute ??= compte.changements.listen(
      (u) => _file = _file.then((_) => _suivre(u)),
    );
    final u = compte.actuel;
    if (u != null) {
      _file = _file.then((_) => _suivre(u));
    }
  }

  Future<void> _suivre(Utilisateur? u) async {
    if (u?.uid == _utilisateur?.uid && _etat != EtatSynchro.erreur) {
      return;
    }
    _utilisateur = u;
    if (u == null) {
      depot.deconnecter();
      _changer(EtatSynchro.horsLigne);
      return;
    }
    _changer(EtatSynchro.enCours);
    try {
      final marqueurs = await depot.local.lire(cleMarqueur);
      final deja = marqueurs.any((m) => m['uid'] == u.uid);
      await depot.connecter(distantPour(u.uid), reunir: !deja);
      if (!deja) {
        await depot.local.ecrire(cleMarqueur, [
          ...marqueurs,
          {'uid': u.uid},
        ]);
      }
      _changer(EtatSynchro.synchronise);
    } catch (e) {
      _changer(EtatSynchro.erreur, 'Synchronisation impossible : $e');
    }
  }

  void _changer(EtatSynchro e, [String? message]) {
    _etat = e;
    _message = message;
    notifyListeners();
  }

  /// Lance une action du compte ; renvoie le message d'erreur, ou null.
  Future<String?> _essayer(Future<void> Function() action) async {
    try {
      await action();
      return null;
    } on ErreurCompte catch (e) {
      return e.message;
    } catch (e) {
      return 'Erreur : $e';
    }
  }

  Future<String?> connexionGoogle() => _essayer(compte.connexionGoogle);
  Future<String?> connexionEmail(String email, String mdp) =>
      _essayer(() => compte.connexionEmail(email, mdp));
  Future<String?> creerCompte(String email, String mdp) =>
      _essayer(() => compte.creerCompte(email, mdp));
  Future<String?> motDePasseOublie(String email) =>
      _essayer(() => compte.motDePasseOublie(email));
  Future<String?> deconnexion() => _essayer(compte.deconnexion);

  /// Supprime les données en ligne puis le compte. Les données de
  /// l'appareil sont gardées.
  Future<String?> supprimerCompte() => _essayer(() async {
    final u = _utilisateur;
    if (u == null) {
      return;
    }
    depot.deconnecter();
    await distantPour(u.uid).toutSupprimer(depot.cles.toList());
    // À la prochaine connexion, les données de l'appareil seront renvoyées.
    final marqueurs = await depot.local.lire(cleMarqueur);
    await depot.local.ecrire(cleMarqueur, [
      for (final m in marqueurs)
        if (m['uid'] != u.uid) m,
    ]);
    try {
      await compte.supprimerCompte();
    } on ErreurCompte catch (e) {
      // Données en ligne supprimées, mais pas le compte (connexion trop
      // ancienne) : la synchronisation reste arrêtée.
      _changer(EtatSynchro.erreur, e.message);
      rethrow;
    }
  });

  @override
  void dispose() {
    _ecoute?.cancel();
    depot.deconnecter();
    super.dispose();
  }
}
