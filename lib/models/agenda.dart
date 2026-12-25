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

/// Répétition d'un événement.
enum Repetition {
  aucune('Une seule fois'),
  semaine('Chaque semaine'),
  mois('Chaque mois'),
  annee('Chaque année');

  const Repetition(this.libelle);
  final String libelle;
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
    this.repetition = Repetition.aucune,
    this.sansDate = false,
    this.faits = const {},
    this.dateFin,
    this.rappels,
  });

  final String id;
  final String titre;
  final TypeEvenement type;

  /// Chose à faire cochée (faite) ; pour une chose à faire qui se répète,
  /// voir [faits].
  final bool fait;

  final Repetition repetition;

  /// Chose à faire sans date (liste à part, en haut de l'agenda).
  final bool sansDate;

  /// Jours où une chose à faire répétée a été faite.
  final Set<DateTime> faits;

  /// Dernier jour, pour un événement sur plusieurs jours (week-end au
  /// ski…) ; null : un seul jour.
  final DateTime? dateFin;

  /// Rappels, en minutes avant le début ; sans [heure], en minutes avant
  /// [minuteMatin] (8 h) le premier jour : 1440 = la veille à 8 h, 810 = la
  /// veille à 18 h 30, -60 = le jour même à 9 h. Null : le rappel habituel,
  /// 30 minutes avant un événement qui a une heure (sinon aucun).
  final List<int>? rappels;

  static const rappelsHabituels = [30];
  static const minutesParJour = 24 * 60;

  /// Repère des rappels d'un événement sans heure : 8 h.
  static const minuteMatin = 8 * 60;

  /// Rappels à programmer.
  List<int> get rappelsEffectifs =>
      rappels ?? (heure == null ? const [] : rappelsHabituels);

  /// Nombre de jours d'une occurrence (au moins 1).
  int get nombreJours {
    final f = dateFin;
    if (f == null || sansDate) {
      return 1;
    }
    final ecart = _ecartJours(date, f);
    return ecart < 0 ? 1 : ecart + 1;
  }

  // Écart en jours calculé en UTC (pas de changement d'heure).
  static int _ecartJours(DateTime a, DateTime b) => DateTime.utc(
    b.year,
    b.month,
    b.day,
  ).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

  /// Premier jour de l'occurrence en cours ce jour-là (null : aucune).
  DateTime? debutOccurrence(DateTime jour) {
    for (var n = 0; n < nombreJours; n++) {
      final d = DateTime(jour.year, jour.month, jour.day - n);
      if (commenceLe(d)) {
        return d;
      }
    }
    return null;
  }

  /// L'événement a-t-il lieu ce jour-là (répétitions et jours suivants
  /// compris) ?
  bool tombeLe(DateTime jour) => debutOccurrence(jour) != null;

  /// Rang du jour dans un événement de plusieurs jours : 2 pour « jour 2
  /// sur 3 » (null : un seul jour, ou pas ce jour-là).
  int? rangLe(DateTime jour) {
    final d = nombreJours == 1 ? null : debutOccurrence(jour);
    return d == null ? null : _ecartJours(d, jour) + 1;
  }

  /// Heure ce jour-là : seulement le premier jour.
  String? heureLe(DateTime jour) => commenceLe(jour) ? heure : null;

  /// « Week-end au ski (jour 2/3) » ; le titre seul sur un jour.
  String titreLe(DateTime jour) {
    final rang = rangLe(jour);
    return rang == null ? titre : '$titre (jour $rang/$nombreJours)';
  }

  /// Début ce jour-là d'après [heure] « 14:30 » (null sans heure lisible).
  DateTime? debutLe(DateTime jour) {
    final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(heure ?? '');
    if (m == null) {
      return null;
    }
    return DateTime(
      jour.year,
      jour.month,
      jour.day,
      int.parse(m.group(1)!),
      int.parse(m.group(2)!),
    );
  }

  /// L'événement commence-t-il ce jour-là (répétitions comprises) ?
  bool commenceLe(DateTime jour) {
    if (sansDate) {
      return false;
    }
    final j = jourDe(jour);
    final d = jourDe(date);
    if (j == d) {
      return true;
    }
    if (j.isBefore(d)) {
      return false;
    }
    switch (repetition) {
      case Repetition.aucune:
        return false;
      case Repetition.semaine:
        return _ecartJours(d, j) % 7 == 0;
      case Repetition.mois:
        // Le 31 tombe le dernier jour des mois plus courts.
        final dernier = DateTime(j.year, j.month + 1, 0).day;
        return j.day == (d.day > dernier ? dernier : d.day);
      case Repetition.annee:
        final dernier = DateTime(j.year, d.month + 1, 0).day;
        return j.month == d.month &&
            j.day == (d.day > dernier ? dernier : d.day);
    }
  }

  /// Cochée ce jour-là ?
  bool faitLe(DateTime? jour) => repetition == Repetition.aucune || jour == null
      ? fait
      : faits.contains(jourDe(jour));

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
    if (repetition != Repetition.aucune) 'repetition': repetition.name,
    if (sansDate) 'sansDate': true,
    if (faits.isNotEmpty)
      'faits': [for (final f in faits) jourDe(f).toIso8601String()],
    if (dateFin != null) 'dateFin': jourDe(dateFin!).toIso8601String(),
    'rappels': ?rappels,
  };

  /// Coche ou décoche ([jour] : l'occurrence d'une chose à faire répétée).
  Evenement avecFait(bool f, [DateTime? jour]) {
    final repetee = repetition != Repetition.aucune && jour != null;
    final nouveaux = {...faits};
    if (repetee) {
      f ? nouveaux.add(jourDe(jour)) : nouveaux.remove(jourDe(jour));
    }
    return Evenement(
      id: id,
      titre: titre,
      date: date,
      heure: heure,
      notes: notes,
      type: type,
      fait: repetee ? fait : f,
      repetition: repetition,
      sansDate: sansDate,
      faits: nouveaux,
      dateFin: dateFin,
      rappels: rappels,
    );
  }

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
    repetition: Repetition.values.firstWhere(
      (r) => r.name == json['repetition'],
      orElse: () => Repetition.aucune,
    ),
    sansDate: json['sansDate'] as bool? ?? false,
    faits: {
      for (final f in (json['faits'] as List?) ?? const [])
        ?DateTime.tryParse(f as String),
    },
    dateFin: DateTime.tryParse(json['dateFin'] as String? ?? ''),
    rappels: (json['rappels'] as List?)
        ?.whereType<num>()
        .map((r) => r.toInt())
        .toList(),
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
    this.objet = false,
  });

  final String id;
  final String nom;
  final String? quantite;

  /// Objet (piles, ampoule…) : une fois acheté, il va dans « Mon bazar » et
  /// non dans le frigo.
  final bool objet;

  /// Acheté (coché dans la liste).
  final bool coche;

  /// D'où vient l'article : « Frigo », « Recette : Quiche lorraine »…
  final String? origine;

  /// Même article avec une autre quantité (vide : sans quantité).
  ArticleCourses avecQuantite(String? q) => ArticleCourses(
    id: id,
    nom: nom,
    quantite: q == null || q.trim().isEmpty ? null : q.trim(),
    coche: coche,
    origine: origine,
    objet: objet,
  );

  /// Même article, rangé avec les objets ou avec les aliments.
  ArticleCourses avecObjet(bool o) => ArticleCourses(
    id: id,
    nom: nom,
    quantite: quantite,
    coche: coche,
    origine: origine,
    objet: o,
  );

  ArticleCourses avecCoche(bool c) => ArticleCourses(
    id: id,
    nom: nom,
    quantite: quantite,
    coche: c,
    origine: origine,
    objet: objet,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'nom': nom,
    'quantite': ?quantite,
    'coche': coche,
    'origine': ?origine,
    if (objet) 'objet': true,
  };

  factory ArticleCourses.fromJson(Map<String, dynamic> json) => ArticleCourses(
    id: json['id'] as String,
    nom: json['nom'] as String? ?? '',
    quantite: json['quantite'] as String?,
    coche: json['coche'] as bool? ?? false,
    origine: json['origine'] as String?,
    objet: json['objet'] as bool? ?? false,
  );
}

/// Produit acheté régulièrement (lait, pain…) : ajouté aux courses en un
/// geste.
class ProduitHabituel {
  const ProduitHabituel({required this.id, required this.nom, this.quantite});

  final String id;
  final String nom;
  final String? quantite;

  Map<String, dynamic> toJson() => {
    'id': id,
    'nom': nom,
    'quantite': ?quantite,
  };

  factory ProduitHabituel.fromJson(Map<String, dynamic> json) =>
      ProduitHabituel(
        id: json['id'] as String,
        nom: json['nom'] as String? ?? '',
        quantite: json['quantite'] as String?,
      );
}
