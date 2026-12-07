import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/compte.dart';
import '../data/depot_synchronise.dart';
import '../data/distant.dart';
import '../data/foyer.dart';

enum EtatSynchro {
  /// Aucun compte connecté : tout reste sur l'appareil.
  horsLigne('Sur cet appareil seulement'),
  enCours('Synchronisation…'),
  synchronise('Synchronisé'),
  erreur('Synchronisation impossible');

  const EtatSynchro(this.libelle);
  final String libelle;
}

/// Compte en ligne et synchronisation des données : retrouver ses données
/// sur tous ses appareils (étape 1) et les partager en foyer (étape 2).
class SynchroController extends ChangeNotifier {
  SynchroController({
    required this.compte,
    required this.depot,
    required this.distantPour,
    this.foyer = const AucunFoyer(),
  });

  final ServiceCompte compte;
  final DepotSynchronise depot;

  /// Espace en ligne (Firestore, ou mémoire dans les tests) : celui d'un
  /// compte (son uid) ou celui d'un foyer.
  final Distant Function(String espace) distantPour;

  /// Foyer partagé : quel espace utiliser, invitations.
  final ServiceFoyer foyer;

  /// Marqueur local : comptes déjà réunis avec cet appareil.
  static const cleMarqueur = 'synchro';

  EtatSynchro _etat = EtatSynchro.horsLigne;
  String? _message;
  Utilisateur? _utilisateur;
  String? _espace;
  List<MembreFoyer> _membres = const [];
  StreamSubscription<Utilisateur?>? _ecoute;
  Future<void> _file = Future.value();

  EtatSynchro get etat => _etat;
  String? get message => _message;
  Utilisateur? get utilisateur => _utilisateur;
  bool get disponible => compte.disponible;

  /// Espace en ligne utilisé (null : pas connecté).
  String? get espace => _espace;

  /// true : l'espace est celui d'un foyer rejoint (pas le sien).
  bool get dansUnFoyer =>
      _espace != null && _utilisateur != null && _espace != _utilisateur!.uid;

  /// Membres de l'espace (le propriétaire en premier) ; vide si personne
  /// n'a été invité.
  List<MembreFoyer> get membres => _membres;

  /// Nom montré aux autres membres (« modifié par … »).
  static String nomDe(Utilisateur u) {
    final nom = u.nom?.trim();
    if (nom != null && nom.isNotEmpty) {
      return nom;
    }
    final email = u.email;
    return email != null && email.contains('@')
        ? email.substring(0, email.indexOf('@'))
        : 'Membre';
  }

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
      _espace = null;
      _membres = const [];
      _changer(EtatSynchro.horsLigne);
      return;
    }
    _changer(EtatSynchro.enCours);
    try {
      await _brancher(u, await foyer.espaceDe(u.uid));
    } catch (e) {
      _changer(EtatSynchro.erreur, 'Synchronisation impossible : $e');
    }
  }

  /// Branche l'appareil sur [espace]. Première fois pour ce compte et cet
  /// espace : les données de l'appareil y sont ajoutées. Sinon, ce qui est
  /// en ligne fait foi.
  Future<void> _brancher(Utilisateur u, String espace) async {
    final marqueurs = await depot.local.lire(cleMarqueur);
    bool memeEspace(Map<String, dynamic> m) =>
        m['uid'] == u.uid && (m['espace'] ?? m['uid']) == espace;
    final deja = marqueurs.any(memeEspace);
    await depot.connecter(distantPour(espace), reunir: !deja, auteur: nomDe(u));
    if (!deja) {
      await depot.local.ecrire(cleMarqueur, [
        ...marqueurs,
        {'uid': u.uid, 'espace': espace},
      ]);
    }
    _espace = espace;
    await _lireMembres();
    _changer(EtatSynchro.synchronise);
  }

  Future<void> _lireMembres() async {
    final e = _espace;
    if (e == null || !foyer.disponible) {
      _membres = const [];
      return;
    }
    try {
      final m = await foyer.membres(e);
      _membres = m.length > 1 ? m : const [];
    } catch (_) {
      _membres = const [];
    }
  }

  /// Relit la liste des membres (écran du foyer).
  Future<void> actualiserMembres() async {
    await _lireMembres();
    notifyListeners();
  }

  /// Crée un code pour inviter quelqu'un dans l'espace utilisé.
  Future<Invitation> inviter() async {
    final u = _utilisateur;
    final e = _espace;
    if (u == null || e == null) {
      throw const ErreurFoyer('Connectez-vous d\'abord.');
    }
    return foyer.inviter(uid: u.uid, nom: nomDe(u), espace: e);
  }

  /// Rejoint le foyer d'un code : les données de l'appareil y sont
  /// ajoutées. Renvoie le message d'erreur, ou null.
  Future<String?> rejoindre(String code) => _changerEspace((u) async {
    final e = await foyer.rejoindre(uid: u.uid, nom: nomDe(u), code: code);
    return e;
  });

  /// Quitte le foyer : retour à son espace personnel (ses données d'avant).
  Future<String?> quitter() => _changerEspace((u) async {
    final e = _espace;
    if (e != null) {
      await foyer.quitter(uid: u.uid, espace: e);
    }
    return u.uid;
  });

  Future<String?> _changerEspace(
    Future<String> Function(Utilisateur u) action,
  ) {
    final fini = Completer<String?>();
    _file = _file.then((_) async {
      final u = _utilisateur;
      if (u == null) {
        fini.complete('Connectez-vous d\'abord.');
        return;
      }
      String espace;
      try {
        espace = await action(u);
      } on ErreurFoyer catch (e) {
        fini.complete(e.message);
        return;
      } catch (e) {
        fini.complete('Erreur : $e');
        return;
      }
      _changer(EtatSynchro.enCours);
      try {
        await _brancher(u, espace);
        fini.complete(null);
      } catch (e) {
        _changer(EtatSynchro.erreur, 'Synchronisation impossible : $e');
        fini.complete('Synchronisation impossible : $e');
      }
    });
    return fini.future;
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
    final e = _espace;
    if (e != null && e != u.uid) {
      await foyer.quitter(uid: u.uid, espace: e);
    }
    _espace = null;
    _membres = const [];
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
