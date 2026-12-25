/// Historique des versions, affiché dans l'écran « Nouveautés ».
/// À chaque version : un nouveau bloc **en tête** (un test vérifie que le
/// premier bloc correspond à `kVersionApp`).
library;

enum TypeNouveaute {
  ajout('Ajout'),
  amelioration('Amélioration'),
  correction('Correction');

  const TypeNouveaute(this.libelle);
  final String libelle;
}

class Nouveaute {
  const Nouveaute(this.type, this.texte);

  final TypeNouveaute type;
  final String texte;
}

class VersionApp {
  const VersionApp(this.version, this.date, this.nouveautes);

  final String version;

  /// Date de sortie (jj/mm/aaaa).
  final String date;
  final List<Nouveaute> nouveautes;
}

const _a = TypeNouveaute.ajout;
const _m = TypeNouveaute.amelioration;
const _c = TypeNouveaute.correction;

/// La plus récente en premier.
const historiqueVersions = [
  VersionApp('0.34.0', '25/12/2026', [
    Nouveaute(
      _a,
      'Agenda : plusieurs rappels pour un même rendez-vous ou une même '
      'activité, réglables en jours, heures et minutes : 1 h 30 avant, la '
      'veille à 18:30… (notifications sur Android).',
    ),
    Nouveaute(
      _a,
      'Agenda : un événement peut durer plusieurs jours, comme un week-end au '
      'ski.',
    ),
    Nouveaute(
      _a,
      'Recettes : choisissez un régime ou des aliments à exclure, dans les '
      'préférences ou en haut des recettes. Les recettes concernées ne sont '
      'plus proposées.',
    ),
    Nouveaute(
      _a,
      'Recettes : ajoutez votre photo à n\'importe quelle recette du carnet, '
      'depuis la galerie ou l\'appareil photo. Sans photo, un dessin rappelle '
      'le type de plat.',
    ),
    Nouveaute(
      _m,
      'Vue d\'ensemble : les pense-bêtes épinglés sont tout en haut.',
    ),
  ]),
  VersionApp('0.33.0', '22/12/2026', [
    Nouveaute(
      _a,
      'Après une mise à jour, une fenêtre présente les nouveautés à '
      'l\'ouverture de l\'application (une seule fois par version).',
    ),
  ]),
  VersionApp('0.32.0', '22/12/2026', [
    Nouveaute(
      _a,
      'Bibliothèque : les livres d\'une même saga sont réunis sur une ligne, '
      'ex. « Harry Potter (7 tomes) », à toucher pour la déplier.',
    ),
    Nouveaute(
      _a,
      'Bibliothèque : mettre plusieurs livres dans une saga d\'un coup (appui '
      'long sur un livre), ou retrouver les sagas en ligne grâce aux ISBN.',
    ),
    Nouveaute(
      _m,
      'Bibliothèque : les livres d\'une saga sont triés par numéro de tome, et '
      'la recherche trouve aussi le nom de la saga.',
    ),
  ]),
  VersionApp('0.31.0', '22/12/2026', [
    Nouveaute(
      _a,
      'Pense-bêtes (nouvelle rubrique) : notes, choses à faire et choses à '
      'préparer, à cocher ; épinglés, ils s\'affichent sur la vue d\'ensemble.',
    ),
    Nouveaute(
      _a,
      'Bibliothèque : scanner plusieurs livres à la suite dans un même '
      'emplacement, avec un message si le livre est déjà présent ou pas '
      'reconnu.',
    ),
    Nouveaute(
      _a,
      'Cave : scanner plusieurs bouteilles à la suite dans un même '
      'emplacement, avec un message si le code n\'est pas reconnu.',
    ),
    Nouveaute(
      _a,
      'Liste de courses : objets (piles, ampoules…), rangés dans Mon bazar '
      'une fois achetés. Bouton chariot sur chaque objet du bazar.',
    ),
    Nouveaute(
      _a,
      'Liste de courses : historique des 2 dernières courses, avec ce qui a '
      'été ajouté et où.',
    ),
    Nouveaute(
      _m,
      'Bibliothèque : icônes en couleur (à lire, en cours, lu, souhait).',
    ),
    Nouveaute(
      _m,
      'Cave : le type d\'une bouteille scannée est deviné d\'après son nom.',
    ),
    Nouveaute(
      _c,
      'Batch cooking : les séances sont bien relues après la restauration '
      'd\'une sauvegarde.',
    ),
  ]),
  VersionApp('0.30.0', '21/12/2026', [
    Nouveaute(
      _a,
      'Batch cooking (Repas & recettes) : une séance au jour de votre choix, '
      'plusieurs recettes (× 2, × 3…), une seule liste de courses et les '
      'préparations communes à faire en une fois.',
    ),
    Nouveaute(
      _a,
      'Batch cooking : en fin de séance, les plats sont rangés au frigo ou au '
      'congélateur (en boîtes, avec leur date limite) et répartis dans le '
      'menu.',
    ),
    Nouveaute(_a, 'Frigo : nouvelle catégorie « Plats préparés ».'),
    Nouveaute(
      _a,
      'Vue d\'ensemble : bouton du chariot en haut pour ouvrir tout de suite '
      'la liste de courses (au supermarché), avec le nombre d\'articles.',
    ),
  ]),
  VersionApp('0.29.1', '19/12/2026', [
    Nouveaute(
      _c,
      'Scan d\'un livre : beaucoup plus de livres et de mangas reconnus, grâce '
      'au catalogue de la Bibliothèque nationale de France et à Inventaire.',
    ),
    Nouveaute(
      _m,
      'Scan d\'un livre : la série et le numéro du tome sont remplis '
      'automatiquement quand ils sont connus.',
    ),
  ]),
  VersionApp('0.29.0', '19/12/2026', [
    Nouveaute(
      _a,
      'Rappels d\'anniversaire une semaine avant, la veille et le jour même.',
    ),
    Nouveaute(
      _a,
      'Rappel des rendez-vous 30 minutes avant l\'heure (sur le téléphone).',
    ),
    Nouveaute(
      _a,
      'Courses : appui long sur un article pour changer sa quantité (+ et −).',
    ),
    Nouveaute(
      _m,
      'Agenda : fenêtre d\'ajout plus lisible sur téléphone (sortes en 2 × 2, '
      'date et heure en entier).',
    ),
    Nouveaute(
      _m,
      'Le menu s\'ouvre en glissant le doigt vers la droite depuis la gauche '
      'de l\'écran, et se ferme en glissant vers la gauche.',
    ),
  ]),
  VersionApp('0.28.0', '08/12/2026', [
    Nouveaute(
      _a,
      'Menu de la semaine : récapitulatif des repas proposés et de ce qu\'il faut acheter, avec la possibilité de retirer un repas avant de valider',
    ),
    Nouveaute(
      _a,
      'Cave : scanner le code-barres d\'une bouteille (une de plus si elle est déjà connue)',
    ),
    Nouveaute(
      _a,
      'Cave : indiquer ce qui reste d\'une bouteille entamée dès son ajout',
    ),
    Nouveaute(
      _a,
      'Annuaire : sous-type des personnes (famille, ami, collègue, voisin…) et groupes repliables',
    ),
    Nouveaute(_a, 'Frigo : catégorie Boissons ajoutée'),
    Nouveaute(
      _m,
      'Frigo : icônes plus parlantes pour les fromages et les poissons',
    ),
    Nouveaute(
      _m,
      'Dernières modifications : ajouté ou modifié, et ce qui a changé (quantité : 2 → 3…)',
    ),
    Nouveaute(_m, 'Cartes des listes plus compactes'),
  ]),
  VersionApp('0.27.0', '07/12/2026', [
    Nouveaute(
      _a,
      'Foyer partagé (Compte et synchronisation) : invitez les personnes de votre foyer avec un code valable 48 h, pour partager livres, cave, frigo, recettes, courses et agenda',
    ),
    Nouveaute(
      _a,
      'Dernières modifications : qui a ajouté ou modifié quoi, et quand',
    ),
  ]),
  VersionApp('0.26.0', '07/12/2026', [
    Nouveaute(
      _a,
      'Rappels (Android, Préférences › Rappels) : chaque matin à 8 h, une notification pour l\'agenda du jour, les anniversaires et les aliments à consommer',
    ),
    Nouveaute(
      _a,
      'Widget Android « Aujourd\'hui » pour l\'écran d\'accueil : agenda, anniversaires, aliments à consommer vite et courses à faire',
    ),
  ]),
  VersionApp('0.25.0', '07/12/2026', [
    Nouveaute(
      _a,
      'Frigo : scanner le code-barres d\'un produit (bouton en haut du frigo) ; nom, marque et contenance sont retrouvés sur Open Food Facts',
    ),
    Nouveaute(
      _a,
      'Frigo : un produit déjà scanné est reconnu et ajouté au stock d\'un geste',
    ),
    Nouveaute(
      _a,
      'Annuaire (Android) : importer une personne depuis les contacts du téléphone (nom, téléphone, e-mail, adresse, anniversaire)',
    ),
  ]),
  VersionApp('0.24.0', '07/12/2026', [
    Nouveaute(
      _a,
      'Cave : vins bus et dégustations (bouton en haut de la cave) : chaque bouteille bue se note en étoiles, avec un commentaire',
    ),
    Nouveaute(
      _a,
      'Cave : accords mets-vins sur chaque vin ; la fiche d\'une recette propose les vins de la cave qui vont avec',
    ),
    Nouveaute(
      _a,
      'Courses : produits habituels, ajoutés en un geste (tous ceux qui ne sont ni dans la liste ni dans le frigo)',
    ),
    Nouveaute(
      _a,
      'Agenda : proposer le menu de la semaine (repas libres remplis avec vos recettes, celles faisables avec le frigo et les favorites d\'abord)',
    ),
  ]),
  VersionApp('0.23.0', '07/12/2026', [
    Nouveaute(
      _a,
      'Mon bazar : l\'inventaire de la maison (objets par catégorie, rangés dans vos emplacements, recherche et filtres)',
    ),
    Nouveaute(
      _a,
      'Mon bazar : date d\'achat et fin de garantie, avec une alerte dans la vue d\'ensemble un mois avant la fin',
    ),
    Nouveaute(_a, 'Mon bazar : noter à qui un objet est prêté'),
    Nouveaute(
      _a,
      'Vue d\'ensemble : tuile « objets », et le bazar dans les emplacements et la recherche globale',
    ),
  ]),
  VersionApp('0.22.0', '07/12/2026', [
    Nouveaute(
      _a,
      'Vue d\'ensemble : les anniversaires du jour dans la carte '
      '« Aujourd\'hui ».',
    ),
    Nouveaute(
      _a,
      'Liste de courses rangée par rayon (catégorie de l\'aliment dans le frigo).',
    ),
    Nouveaute(
      _a,
      'Cave : vins à boire en priorité (filtre « À boire » et alerte dans la vue d\'ensemble).',
    ),
    Nouveaute(
      _a,
      'Recettes : favorites en tête du carnet, bouton « Je l\'ai faite » et quantités adaptées au nombre de personnes.',
    ),
    Nouveaute(
      _a,
      'Agenda : événements qui se répètent (chaque semaine, mois ou année) ; une chose à faire répétée se coche jour par jour.',
    ),
    Nouveaute(_a, 'Agenda : choses à faire sans date, en haut de l\'agenda.'),
    Nouveaute(
      _a,
      'Bibliothèque : date de retour d\'un prêt (signalé en retard), série et tome (tomes manquants), livres lus dans l\'année et objectif de lecture (Préférences).',
    ),
    Nouveaute(
      _a,
      'Recherche partout (loupe de la vue d\'ensemble) : livres, vins, aliments, adresses et recettes.',
    ),
    Nouveaute(
      _a,
      'Sauvegarde dans un fichier et restauration (Préférences › Sauvegarde), même sans compte.',
    ),
    Nouveaute(
      _a,
      'Annuaire : idées de cadeaux d\'une personne, rappelées dans la vue d\'ensemble 7 jours avant son anniversaire.',
    ),
  ]),
  VersionApp('0.21.0', '07/12/2026', [
    Nouveaute(
      _a,
      'Cave : un vin dont il ne reste plus de bouteille peut être supprimé '
      'définitivement (corbeille sur sa ligne).',
    ),
    Nouveaute(
      _m,
      'Annuaire : le nombre d\'adresses suit le filtre et la recherche '
      '(« 2 bonnes adresses sur 12 »).',
    ),
  ]),
  VersionApp('0.20.0', '06/12/2026', [
    Nouveaute(
      _a,
      'Annuaire : anniversaire d\'une personne (12/03 ou 12/03/1985), '
      'affiché chaque année dans l\'agenda avec son âge.',
    ),
    Nouveaute(
      _a,
      'Agenda : jours fériés de France (désactivables dans les préférences).',
    ),
    Nouveaute(
      _c,
      'Compte : le lien « Confidentialité » s\'ouvre bien sur Android.',
    ),
  ]),
  VersionApp('0.19.1', '06/12/2026', [
    Nouveaute(
      _c,
      'Android : l\'application se construit avec la synchronisation '
      '(réglage technique).',
    ),
  ]),
  VersionApp('0.19.0', '06/12/2026', [
    Nouveaute(
      _a,
      'Compte et synchronisation (Préférences) : connectez-vous avec Google ou '
      'une adresse e-mail pour retrouver vos données sur tous vos appareils.',
    ),
    Nouveaute(
      _a,
      'Les modifications faites sur un appareil apparaissent sur les autres '
      'en quelques secondes ; sans réseau, tout continue de marcher.',
    ),
    Nouveaute(
      _a,
      'Suppression du compte et des données en ligne depuis l\'application.',
    ),
  ]),
  VersionApp('0.18.1', '03/12/2026', [
    Nouveaute(
      _c,
      'Annuaire : la copie d\'une adresse fonctionne aussi dans la version '
      'web.',
    ),
    Nouveaute(_m, 'Bibliothèque : genres triés par ordre alphabétique.'),
    Nouveaute(
      _m,
      'Frigo : icône en couleur des catégories dans la liste déroulante et '
      'le filtre.',
    ),
  ]),
  VersionApp('0.18.0', '03/12/2026', [
    Nouveaute(
      _a,
      'Agenda : rendez-vous, activités et choses à faire (à cocher), en plus '
      'des événements et des repas.',
    ),
    Nouveaute(
      _a,
      'Agenda : filtre sur les repas, les rendez-vous, les activités ou les '
      'choses à faire.',
    ),
    Nouveaute(
      _a,
      'Bibliothèque : liste de genres (avec « Autre »), remplie au scan de '
      'l\'ISBN quand le genre est trouvé.',
    ),
    Nouveaute(
      _a,
      'Préférences : afficher ou cacher les rubriques du menu latéral.',
    ),
    Nouveaute(
      _a,
      'Annuaire : bouton « Partager » sur chaque adresse de la liste.',
    ),
    Nouveaute(
      _a,
      'Annuaire : partager les informations en texte, ou avec le lien '
      'My Tiny Mess.',
    ),
    Nouveaute(
      _m,
      'Icônes en couleur pour les catégories d\'aliments et les types '
      'd\'adresses.',
    ),
  ]),
  VersionApp('0.17.0', '27/11/2026', [
    Nouveaute(
      _a,
      'Frigo : variante d\'un aliment (pommes de terre grenailles, '
      'rissolées…), proposée ensuite pour le même aliment.',
    ),
    Nouveaute(_a, 'Frigo : icône des aliments selon leur catégorie.'),
    Nouveaute(
      _a,
      'Cave : curseur « reste environ … % » pour une bouteille entamée.',
    ),
    Nouveaute(
      _a,
      'Cave : d\'où vient une bouteille, choisie dans l\'annuaire (ou créée '
      'sur le moment).',
    ),
    Nouveaute(
      _a,
      'Recettes : styles « Apéritif » et « Boisson », avec 8 nouvelles '
      'recettes (72 au total).',
    ),
    Nouveaute(_a, 'Recettes : conseils de préparation ou de dégustation.'),
    Nouveaute(
      _m,
      'Repas & recettes : l\'en-tête donne le nombre de recettes selon '
      'l\'onglet et les filtres.',
    ),
    Nouveaute(_m, 'Catégories d\'aliments triées par ordre alphabétique.'),
  ]),
  VersionApp('0.16.0', '26/11/2026', [
    Nouveaute(_a, 'Écran « Nouveautés » : les évolutions de chaque version.'),
    Nouveaute(
      _a,
      'Frigo : curseur « reste environ … % » pour un aliment entamé '
      '(brique de jus, pot de confiture…), dans la fiche et en touchant '
      'la quantité.',
    ),
    Nouveaute(_a, 'Frigo : nouvelle catégorie d\'aliments « Fromages ».'),
    Nouveaute(_a, 'Annuaire : nouveau type d\'adresse « Application ».'),
    Nouveaute(
      _m,
      'Formulaires : s\'il n\'existe qu\'une catégorie ou qu\'un '
      'emplacement, il est choisi d\'office.',
    ),
  ]),
  VersionApp('0.15.0', '25/11/2026', [
    Nouveaute(
      _a,
      'Frigo : unité de quantité (tranche, paquet, conserve, morceau… ou la '
      'vôtre), avec le pluriel (« 3 tranches »).',
    ),
    Nouveaute(
      _a,
      'Frigo : toucher la quantité d\'un aliment permet de la saisir.',
    ),
    Nouveaute(
      _a,
      'Frigo : bouton pour afficher ou cacher les aliments épuisés, '
      'corbeille pour les supprimer définitivement.',
    ),
  ]),
  VersionApp('0.14.0', '24/11/2026', [
    Nouveaute(
      _a,
      'Annuaire : bouton « Partager » avec le menu de partage du téléphone.',
    ),
    Nouveaute(
      _a,
      'Annuaire : la personne qui reçoit le lien ajoute l\'adresse dans son '
      'application d\'un geste ; sans l\'application, une page web '
      'l\'affiche.',
    ),
  ]),
  VersionApp('0.13.0', '24/11/2026', [
    Nouveaute(
      _a,
      'Annuaire : vos bonnes adresses (personnes, commerçants, artisans, '
      'sites, festivals…) avec coordonnées, avis, favoris et étiquettes.',
    ),
    Nouveaute(
      _a,
      'Annuaire : appeler, écrire, ouvrir le site ou la carte d\'un toucher ; '
      '« Copier la fiche ».',
    ),
  ]),
  VersionApp('0.12.1', '24/11/2026', [
    Nouveaute(
      _c,
      'Listes : les textes longs s\'affichent en entier ; sur téléphone, les '
      'boutons passent sous le texte.',
    ),
    Nouveaute(_c, 'Titres et listes déroulantes : plus de texte coupé.'),
  ]),
  VersionApp('0.12.0', '23/11/2026', [
    Nouveaute(
      _a,
      'Vue d\'ensemble : emplacements regroupés par type et repliables.',
    ),
    Nouveaute(_a, 'Recettes : 30 nouvelles recettes, 64 au total.'),
    Nouveaute(
      _a,
      'Frigo : catégories d\'aliments à définir dans les préférences, filtre '
      'par catégorie.',
    ),
    Nouveaute(_a, 'Agenda : vue calendrier du mois.'),
    Nouveaute(_c, 'Calculs de dates aux changements d\'heure.'),
  ]),
  VersionApp('0.11.0', '21/11/2026', [
    Nouveaute(
      _a,
      'Repas & recettes : idées de repas selon le frigo, carnet de recettes, '
      'vos recettes et recherche en ligne.',
    ),
    Nouveaute(_a, 'Agenda : événements et repas du midi et du soir.'),
    Nouveaute(
      _a,
      'Liste de courses : depuis le frigo ou une recette ; les achats se '
      'rangent dans le frigo en un geste.',
    ),
    Nouveaute(_a, 'Vue d\'ensemble : carte « Aujourd\'hui ».'),
  ]),
  VersionApp('0.10.0', '21/11/2026', [
    Nouveaute(
      _a,
      'Bibliothèque : ajouter un livre en scannant son code-barres ISBN '
      '(titre, auteur et année retrouvés en ligne).',
    ),
    Nouveaute(
      _a,
      'Bibliothèque : signale un ISBN mal recopié, un livre introuvable et un '
      'livre déjà présent.',
    ),
  ]),
  VersionApp('0.9.0', '18/11/2026', [
    Nouveaute(_a, 'Nouvelle icône « l\'étagère ».'),
  ]),
  VersionApp('0.8.0', '18/11/2026', [
    Nouveaute(
      _a,
      'Frigo : aliments avec quantité, date de péremption (alerte à 3 jours) '
      'et emplacement.',
    ),
    Nouveaute(_a, 'Cave : types de bouteille paramétrables (bière, cidre…).'),
    Nouveaute(_m, 'Grand bouton « Enregistrer » en bas des formulaires.'),
    Nouveaute(
      _m,
      'Le bouton précédent ramène à la vue d\'ensemble au lieu de quitter.',
    ),
  ]),
  VersionApp('0.7.1', '13/11/2026', [
    Nouveaute(_a, 'Première livraison : APK Android et version web.'),
    Nouveaute(
      _c,
      'L\'application s\'appelle « My Tiny Mess » sur Android et dans le '
      'navigateur.',
    ),
  ]),
  VersionApp('0.7.0', '13/11/2026', [
    Nouveaute(
      _m,
      'Emplacements : chacun est soit pour les livres, soit pour la cave.',
    ),
  ]),
  VersionApp('0.6.0', '12/11/2026', [
    Nouveaute(_a, 'Écran des emplacements, résumé sur la vue d\'ensemble.'),
    Nouveaute(_a, 'Bibliothèque : liste de souhaits.'),
  ]),
  VersionApp('0.5.0', '12/11/2026', [
    Nouveaute(_a, 'Les données sont gardées dans une base locale.'),
  ]),
  VersionApp('0.4.0', '12/11/2026', [
    Nouveaute(
      _a,
      'Emplacements personnalisés, rangés les uns dans les autres.',
    ),
    Nouveaute(_m, 'Menu latéral fixe et design modernisé.'),
  ]),
  VersionApp('0.2.0', '12/11/2026', [
    Nouveaute(
      _a,
      'Bibliothèque et cave, menu latéral, vue d\'ensemble et préférences.',
    ),
  ]),
];
