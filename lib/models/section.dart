/// Rubriques du menu latéral, dans l'ordre d'affichage.
enum Section {
  accueil('Vue d\'ensemble'),
  bibliotheque('Ma bibliothèque'),
  cave('Ma cave'),
  frigo('Mon frigo'),
  recettes('Repas & recettes'),
  courses('Liste de courses'),
  agenda('Agenda'),
  penseBetes('Pense-bêtes'),
  annuaire('Annuaire'),
  emplacements('Emplacements'),
  bazar('Mon bazar'),
  preferences('Préférences'),
  nouveautes('Nouveautés'),
  aPropos('À propos');

  const Section(this.libelle);
  final String libelle;

  /// Rubriques proposées comme écran d'ouverture de l'application.
  static const demarrages = [
    accueil,
    bibliotheque,
    cave,
    frigo,
    agenda,
    penseBetes,
    annuaire,
  ];

  /// Rubriques que l'on peut cacher du menu (préférences). La vue
  /// d'ensemble, les préférences et « À propos » restent toujours.
  static const masquables = [
    bibliotheque,
    cave,
    frigo,
    recettes,
    courses,
    agenda,
    penseBetes,
    annuaire,
    emplacements,
    bazar,
    nouveautes,
  ];

  /// Rubriques « collections » (le reste est séparé par un trait).
  static const collections = [
    accueil,
    bibliotheque,
    cave,
    frigo,
    recettes,
    courses,
    agenda,
    penseBetes,
    annuaire,
    emplacements,
    bazar,
  ];
}
