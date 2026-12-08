import '../state/collection_controller.dart';

/// Sans accents, en minuscules et au singulier, mot par mot
/// (« Fromages » → « fromage », « Bœufs » → « boeuf »).
String singulier(String texte) =>
    normaliser(texte.toLowerCase().replaceAll('œ', 'oe').replaceAll('æ', 'ae'))
        .split(RegExp(r'\s+'))
        .map(
          (m) => m.length > 3 && (m.endsWith('s') || m.endsWith('x'))
              ? m.substring(0, m.length - 1)
              : m,
        )
        .join(' ');

/// Endroit exact où sont rangées les bouteilles : un lieu personnalisé
/// (cave, casier, armoire… voir `Lieu`) et une position dans ce lieu.
class Emplacement {
  const Emplacement({
    this.lieuId,
    this.rangee,
    this.colonne,
    this.ancienneZone,
  });

  /// Lieu personnalisé (null = pas encore rangé).
  final String? lieuId;

  /// Rangée / étagère (ex. « 3 » ou « B »).
  final String? rangee;

  /// Colonne / position dans la rangée.
  final String? colonne;

  /// Zone saisie en texte libre avant la version 0.3 : transformée en lieu
  /// au chargement (voir `CaveController.migrerZones`).
  final String? ancienneZone;

  /// « Cave › Casier A · rangée 2 · colonne B ».
  /// [cheminLieu] : chemin du lieu, donné par `LieuxController.chemin`.
  String libelle(String? cheminLieu) => [
    cheminLieu ?? ancienneZone,
    if (rangee != null && rangee!.isNotEmpty) 'rangée $rangee',
    if (colonne != null && colonne!.isNotEmpty) 'colonne $colonne',
  ].whereType<String>().where((t) => t.isNotEmpty).join(' · ');

  Emplacement avecLieu(String? id) =>
      Emplacement(lieuId: id, rangee: rangee, colonne: colonne);

  Map<String, dynamic> toJson() => {
    if (lieuId != null) 'lieuId': lieuId,
    if (rangee != null) 'rangee': rangee,
    if (colonne != null) 'colonne': colonne,
    if (ancienneZone != null) 'zone': ancienneZone,
  };

  factory Emplacement.fromJson(Map<String, dynamic> json) {
    final zone = (json['zone'] as String?)?.trim();
    return Emplacement(
      lieuId: json['lieuId'] as String?,
      rangee: json['rangee'] as String?,
      colonne: json['colonne'] as String?,
      ancienneZone: zone == null || zone.isEmpty ? null : zone,
    );
  }
}

/// Une entrée ou une sortie de bouteilles (historique de la cave).
class Mouvement {
  const Mouvement({
    required this.date,
    required this.quantite,
    this.commentaire,
    this.note,
  });

  final DateTime date;

  /// Positif = ajout, négatif = retrait.
  final int quantite;
  final String? commentaire;

  /// Note de dégustation d'une bouteille bue, de 1 à 5 étoiles.
  final int? note;

  /// Une bouteille retirée (bue, offerte…).
  bool get estSortie => quantite < 0;

  Mouvement avecDegustation({int? note, String? commentaire}) => Mouvement(
    date: date,
    quantite: quantite,
    commentaire: commentaire,
    note: note,
  );

  Map<String, dynamic> toJson() => {
    'date': date.toIso8601String(),
    'quantite': quantite,
    if (commentaire != null) 'commentaire': commentaire,
    if (note != null) 'note': note,
  };

  factory Mouvement.fromJson(Map<String, dynamic> json) => Mouvement(
    date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime(2000),
    quantite: (json['quantite'] as num?)?.toInt() ?? 0,
    commentaire: json['commentaire'] as String?,
    note: (json['note'] as num?)?.toInt(),
  );
}

class Bouteille {
  const Bouteille({
    required this.id,
    required this.nom,
    this.emplacement = const Emplacement(),
    this.typeId = 'rouge',
    this.producteur,
    this.appellation,
    this.region,
    this.millesime,
    this.aBoireAvant,
    this.quantite = 0,
    this.notes = '',
    this.niveau,
    this.adresseId,
    this.mouvements = const [],
    this.accords,
    this.codeBarres,
  });

  final String id;

  /// Nom de la cuvée ou du vin.
  final String nom;
  final Emplacement emplacement;

  /// Type de bouteille (voir `TypeBouteille`, liste paramétrable).
  final String typeId;
  final String? producteur;
  final String? appellation;
  final String? region;
  final int? millesime;

  /// Année limite de garde conseillée.
  final int? aBoireAvant;

  /// Nombre de bouteilles en stock.
  final int quantite;
  final String notes;

  /// Ce qu'il reste de la bouteille entamée, en % (null = pleine).
  final int? niveau;

  /// D'où vient la bouteille : une adresse de l'annuaire.
  final String? adresseId;
  final List<Mouvement> mouvements;

  /// Plats qui vont bien avec ce vin (« bœuf, fromages, champignons »).
  final String? accords;

  /// Code-barres (EAN) de la bouteille : reconnue au prochain scan.
  final String? codeBarres;

  /// Mots des accords, sans accents ni pluriel (« boeuf », « fromage »).
  List<String> get motsAccords => [
    for (final m in (accords ?? '').split(RegExp(r'[,;/\n]')))
      if (m.trim().length >= 3) singulier(m.trim()),
  ];

  bool get enStock => quantite > 0;

  /// En stock et à boire cette année ou l'an prochain (ou déjà trop tard).
  bool aBoireVite(int annee) =>
      enStock && aBoireAvant != null && aBoireAvant! <= annee + 1;

  /// Ajoute [n] bouteilles au stock (et note le mouvement).
  Bouteille ajouter(int n, {String? commentaire, DateTime? le}) {
    if (n <= 0) {
      throw ArgumentError.value(n, 'n', 'doit être positif');
    }
    return _avecMouvement(n, commentaire, le);
  }

  /// Retire [n] bouteilles du stock (bue, offerte…).
  Bouteille retirer(int n, {String? commentaire, DateTime? le}) {
    if (n <= 0) {
      throw ArgumentError.value(n, 'n', 'doit être positif');
    }
    if (n > quantite) {
      throw StateError('Seulement $quantite bouteille(s) en stock');
    }
    return _avecMouvement(-n, commentaire, le);
  }

  Bouteille _avecMouvement(int delta, String? commentaire, DateTime? le) =>
      _copie(
        quantite: quantite + delta,
        // Une bouteille retirée (finie) : la suivante est pleine.
        changerNiveau: delta < 0,
        mouvements: [
          ...mouvements,
          Mouvement(
            date: le ?? DateTime.now(),
            quantite: delta,
            commentaire: commentaire,
          ),
        ],
      );

  Bouteille avecEmplacement(Emplacement e) => _copie(emplacement: e);

  /// Note et commentaire de dégustation du mouvement n° [index].
  Bouteille avecDegustation(int index, {int? note, String? commentaire}) =>
      _copie(
        mouvements: [
          for (var i = 0; i < mouvements.length; i++)
            i == index
                ? mouvements[i].avecDegustation(
                    note: note,
                    commentaire: commentaire,
                  )
                : mouvements[i],
        ],
      );

  Bouteille _copie({
    Emplacement? emplacement,
    int? quantite,
    List<Mouvement>? mouvements,
    bool changerNiveau = false,
  }) => Bouteille(
    id: id,
    nom: nom,
    emplacement: emplacement ?? this.emplacement,
    typeId: typeId,
    producteur: producteur,
    appellation: appellation,
    region: region,
    millesime: millesime,
    aBoireAvant: aBoireAvant,
    quantite: quantite ?? this.quantite,
    notes: notes,
    niveau: changerNiveau || (quantite ?? this.quantite) == 0 ? null : niveau,
    adresseId: adresseId,
    mouvements: mouvements ?? this.mouvements,
    accords: accords,
    codeBarres: codeBarres,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'nom': nom,
    'emplacement': emplacement.toJson(),
    'type': typeId,
    if (producteur != null) 'producteur': producteur,
    if (appellation != null) 'appellation': appellation,
    if (region != null) 'region': region,
    if (millesime != null) 'millesime': millesime,
    if (aBoireAvant != null) 'aBoireAvant': aBoireAvant,
    'quantite': quantite,
    'notes': notes,
    if (niveau != null) 'niveau': niveau,
    if (adresseId != null) 'adresseId': adresseId,
    if (accords != null) 'accords': accords,
    if (codeBarres != null) 'codeBarres': codeBarres,
    'mouvements': mouvements.map((m) => m.toJson()).toList(),
  };

  factory Bouteille.fromJson(Map<String, dynamic> json) => Bouteille(
    id: json['id'] as String,
    nom: json['nom'] as String? ?? '',
    emplacement: Emplacement.fromJson(
      (json['emplacement'] as Map?)?.cast<String, dynamic>() ?? const {},
    ),
    typeId: json['type'] as String? ?? 'autre',
    producteur: json['producteur'] as String?,
    appellation: json['appellation'] as String?,
    region: json['region'] as String?,
    millesime: (json['millesime'] as num?)?.toInt(),
    aBoireAvant: (json['aBoireAvant'] as num?)?.toInt(),
    quantite: (json['quantite'] as num?)?.toInt() ?? 0,
    notes: json['notes'] as String? ?? '',
    niveau: (json['niveau'] as num?)?.toInt(),
    adresseId: json['adresseId'] as String?,
    accords: json['accords'] as String?,
    codeBarres: json['codeBarres'] as String?,
    mouvements: [
      for (final m in (json['mouvements'] as List?) ?? const [])
        Mouvement.fromJson((m as Map).cast<String, dynamic>()),
    ],
  );
}
