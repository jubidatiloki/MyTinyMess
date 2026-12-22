/// Catégories d'objets du bazar (liste fixe).
enum CategorieObjet {
  outils('Outils'),
  electromenager('Électroménager'),
  electronique('Électronique'),
  jeux('Jeux'),
  linge('Linge'),
  decoration('Décoration'),
  sport('Sport'),
  papiers('Papiers'),
  autre('Autre');

  const CategorieObjet(this.libelle);
  final String libelle;

  static CategorieObjet depuis(String? nom) => CategorieObjet.values.firstWhere(
    (c) => c.name == nom,
    orElse: () => CategorieObjet.autre,
  );
}

/// Un objet de la maison (« Mon bazar ») : où il est rangé, sa garantie,
/// à qui il est prêté.
class Objet {
  const Objet({
    required this.id,
    required this.nom,
    this.categorie = CategorieObjet.autre,
    this.lieuId,
    this.quantite = 1,
    this.dateAchat,
    this.finGarantie,
    this.pretA,
    this.datePret,
    this.notes = '',
  });

  final String id;
  final String nom;
  final CategorieObjet categorie;

  /// Emplacement (lieu de type « Bazar »), null = pas rangé.
  final String? lieuId;
  final int quantite;
  final DateTime? dateAchat;

  /// Dernier jour de la garantie.
  final DateTime? finGarantie;

  /// À qui l'objet est prêté (null = à la maison).
  final String? pretA;
  final DateTime? datePret;
  final String notes;

  bool get estPrete => pretA != null;

  static DateTime _jour(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Garantie encore valable ce jour-là.
  bool sousGarantie([DateTime? aujourdhui]) =>
      finGarantie != null &&
      !_jour(finGarantie!).isBefore(_jour(aujourdhui ?? DateTime.now()));

  /// Garantie valable mais qui se termine dans moins de [jours] jours.
  bool garantieBientotFinie([DateTime? aujourdhui, int jours = 30]) {
    final a = _jour(aujourdhui ?? DateTime.now());
    return sousGarantie(a) && _jour(finGarantie!).difference(a).inDays <= jours;
  }

  Objet preter(String a, {DateTime? le}) =>
      _copie(pretA: a, datePret: le ?? DateTime.now());

  Objet rendre() => _copie(pretA: null, datePret: null);

  Objet avecQuantite(int n) =>
      _copie(pretA: pretA, datePret: datePret, quantite: n);

  Objet _copie({
    required String? pretA,
    required DateTime? datePret,
    int? quantite,
  }) => Objet(
    id: id,
    nom: nom,
    categorie: categorie,
    lieuId: lieuId,
    quantite: quantite ?? this.quantite,
    dateAchat: dateAchat,
    finGarantie: finGarantie,
    pretA: pretA,
    datePret: datePret,
    notes: notes,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'nom': nom,
    'categorie': categorie.name,
    if (lieuId != null) 'lieuId': lieuId,
    'quantite': quantite,
    if (dateAchat != null) 'dateAchat': dateAchat!.toIso8601String(),
    if (finGarantie != null) 'finGarantie': finGarantie!.toIso8601String(),
    if (pretA != null) 'pretA': pretA,
    if (datePret != null) 'datePret': datePret!.toIso8601String(),
    'notes': notes,
  };

  static DateTime? _date(Object? v) =>
      v is String ? DateTime.tryParse(v) : null;

  factory Objet.fromJson(Map<String, dynamic> json) => Objet(
    id: json['id'] as String,
    nom: json['nom'] as String? ?? '',
    categorie: CategorieObjet.depuis(json['categorie'] as String?),
    lieuId: json['lieuId'] as String?,
    quantite: (json['quantite'] as num?)?.toInt() ?? 1,
    dateAchat: _date(json['dateAchat']),
    finGarantie: _date(json['finGarantie']),
    pretA: json['pretA'] as String?,
    datePret: _date(json['datePret']),
    notes: json['notes'] as String? ?? '',
  );
}
