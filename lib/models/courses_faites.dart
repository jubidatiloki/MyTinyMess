/// Ce qui a été rangé après des courses, et où.
class AchatRange {
  const AchatRange({
    required this.nom,
    required this.elementId,
    this.quantite,
    this.objet = false,
    this.nouveau = false,
    this.lieu,
  });

  final String nom;

  /// Aliment ou objet où l'achat a été rangé.
  final String elementId;
  final String? quantite;

  /// Rangé dans le bazar (sinon : dans le frigo).
  final bool objet;

  /// Fiche créée à cette occasion (sinon : un de plus dans l'existant).
  final bool nouveau;

  /// Emplacement au moment du rangement (« Cuisine › Placard »).
  final String? lieu;

  Map<String, dynamic> toJson() => {
    'nom': nom,
    'elementId': elementId,
    'quantite': ?quantite,
    'objet': objet,
    'nouveau': nouveau,
    'lieu': ?lieu,
  };

  factory AchatRange.fromJson(Map<String, dynamic> json) => AchatRange(
    nom: json['nom'] as String? ?? '',
    elementId: json['elementId'] as String? ?? '',
    quantite: json['quantite'] as String?,
    objet: json['objet'] as bool? ?? false,
    nouveau: json['nouveau'] as bool? ?? false,
    lieu: json['lieu'] as String?,
  );
}

/// Des courses rangées : la date et tout ce qui a été ajouté.
class CoursesFaites {
  const CoursesFaites({
    required this.id,
    required this.date,
    required this.achats,
  });

  final String id;

  /// Dernier rangement de ces courses.
  final DateTime date;
  final List<AchatRange> achats;

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'achats': [for (final a in achats) a.toJson()],
  };

  factory CoursesFaites.fromJson(Map<String, dynamic> json) => CoursesFaites(
    id: json['id'] as String,
    date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime(2000),
    achats: [
      for (final a in (json['achats'] as List?) ?? const [])
        AchatRange.fromJson((a as Map).cast<String, dynamic>()),
    ],
  );
}
