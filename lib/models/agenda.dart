/// Moment d'un repas prévu.
enum MomentRepas {
  midi('Midi'),
  soir('Soir');

  const MomentRepas(this.libelle);
  final String libelle;
}

DateTime jourDe(DateTime d) => DateTime(d.year, d.month, d.day);

/// Sorte d'élément de l'agenda (hors repas).
enum TypeEvenement {
  rendezVous('Rendez-vous', 'Dentiste, coiffeur, réunion…'),
  activite('Activité', 'Piscine, randonnée, cinéma…'),
  aFaire('À faire', 'Appeler la banque, arroser les plantes…'),
  evenement('Événement', 'Anniversaire, dîner chez Paul…');

  const TypeEvenement(this.libelle, this.exemples);
  final String libelle;
  final String exemples;
}

/// Filtre de l'agenda : tout, les repas, ou une sorte d'événement.
enum FiltreAgenda {
  tout('Tout', null),
  repas('Repas', null),
  rendezVous('Rendez-vous', TypeEvenement.rendezVous),
  activites('Activités', TypeEvenement.activite),
  aFaire('À faire', TypeEvenement.aFaire),
  evenements('Événements', TypeEvenement.evenement);

  const FiltreAgenda(this.libelle, this.type);
  final String libelle;

  /// Sorte d'événement gardée (null : tout, ou les repas seuls).
  final TypeEvenement? type;

  bool get montreRepas => this == tout || this == repas;

  bool garde(Evenement e) => this == tout || e.type == type;

  /// Anniversaires de l'annuaire montrés (avec « Tout » et « Événements »).
  bool get gardeAnniversaires => this == tout || this == evenements;
}

/// Élément de l'agenda : rendez-vous, activité, chose à faire, événement.
class Evenement {
  const Evenement({
    required this.id,
    required this.titre,
    required this.date,
    this.heure,
    this.notes = '',
    this.type = TypeEvenement.evenement,
    this.fait = false,
  });

  final String id;
  final String titre;
  final TypeEvenement type;

  /// Chose à faire cochée (faite).
  final bool fait;

  /// Jour de l'événement (l'heure éventuelle est dans [heure]).
  final DateTime date;

  /// « 14:30 », ou null pour toute la journée.
  final String? heure;
  final String notes;

  Map<String, dynamic> toJson() => {
    'id': id,
    'titre': titre,
    'date': jourDe(date).toIso8601String(),
    'heure': ?heure,
    'notes': notes,
    'type': type.name,
    if (fait) 'fait': true,
  };

  Evenement avecFait(bool f) => Evenement(
    id: id,
    titre: titre,
    date: date,
    heure: heure,
    notes: notes,
    type: type,
    fait: f,
  );

  factory Evenement.fromJson(Map<String, dynamic> json) => Evenement(
    id: json['id'] as String,
    titre: json['titre'] as String? ?? '',
    date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime(2000),
    heure: json['heure'] as String?,
    notes: json['notes'] as String? ?? '',
    // Événements des versions précédentes : « Événement ».
    type: TypeEvenement.values.firstWhere(
      (t) => t.name == json['type'],
      orElse: () => TypeEvenement.evenement,
    ),
    fait: json['fait'] as bool? ?? false,
  );
}

/// Repas prévu dans l'agenda : une recette du carnet, ou un texte libre
/// (« restaurant », « reste de la veille »…).
class RepasPrevu {
  const RepasPrevu({
    required this.id,
    required this.date,
    required this.moment,
    this.recetteId,
    this.libelle,
  });

  final String id;
  final DateTime date;
  final MomentRepas moment;
  final String? recetteId;

  /// Texte libre, ou nom de la recette au moment où elle a été choisie
  /// (affiché si la recette a été supprimée depuis).
  final String? libelle;

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': jourDe(date).toIso8601String(),
    'moment': moment.name,
    'recetteId': ?recetteId,
    'libelle': ?libelle,
  };

  factory RepasPrevu.fromJson(Map<String, dynamic> json) => RepasPrevu(
    id: json['id'] as String,
    date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime(2000),
    moment: MomentRepas.values.firstWhere(
      (m) => m.name == json['moment'],
      orElse: () => MomentRepas.soir,
    ),
    recetteId: json['recetteId'] as String?,
    libelle: json['libelle'] as String?,
  );
}

/// Article de la liste de courses.
class ArticleCourses {
  const ArticleCourses({
    required this.id,
    required this.nom,
    this.quantite,
    this.coche = false,
    this.origine,
  });

  final String id;
  final String nom;
  final String? quantite;

  /// Acheté (coché dans la liste).
  final bool coche;

  /// D'où vient l'article : « Frigo », « Recette : Quiche lorraine »…
  final String? origine;

  ArticleCourses avecCoche(bool c) => ArticleCourses(
    id: id,
    nom: nom,
    quantite: quantite,
    coche: c,
    origine: origine,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'nom': nom,
    'quantite': ?quantite,
    'coche': coche,
    'origine': ?origine,
  };

  factory ArticleCourses.fromJson(Map<String, dynamic> json) => ArticleCourses(
    id: json['id'] as String,
    nom: json['nom'] as String? ?? '',
    quantite: json['quantite'] as String?,
    coche: json['coche'] as bool? ?? false,
    origine: json['origine'] as String?,
  );
}
