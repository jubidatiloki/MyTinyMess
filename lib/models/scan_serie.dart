/// Ce que donne un code-barres pendant un scan à la chaîne.
enum EtatScan {
  /// Recherche en ligne en cours.
  enCours,
  ajoute,

  /// Déjà dans la liste : rien n'a été ajouté.
  dejaPresent,

  /// Code lu, mais introuvable en ligne.
  inconnu,

  /// Ce n'est pas le bon genre de code-barres.
  invalide,

  /// Pas de réponse du service en ligne.
  horsLigne,
}

class ResultatScan {
  const ResultatScan(this.etat, {this.elementId, this.precision});

  final EtatScan etat;

  /// Livre ou bouteille ajouté, ou déjà présent.
  final String? elementId;

  /// Complément du message (« était dans la liste de souhaits »).
  final String? precision;
}

/// L'appareil photo relit le même code plusieurs fois par seconde : un code
/// ne compte à nouveau que s'il a quitté l'image pendant [absence].
class AntiRebond {
  AntiRebond({
    this.absence = const Duration(seconds: 2),
    DateTime Function()? maintenant,
  }) : _maintenant = maintenant ?? DateTime.now;

  final Duration absence;
  final DateTime Function() _maintenant;
  final _vus = <String, DateTime>{};

  /// Vrai si ce code vient d'arriver devant l'appareil photo.
  bool nouveau(String code) {
    final m = _maintenant();
    final avant = _vus[code];
    _vus[code] = m;
    return avant == null || m.difference(avant) >= absence;
  }
}
