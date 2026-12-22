/// Sorte de pense-bête.
enum TypePenseBete {
  note('Note', 'Un texte libre : code, idée, mémo…'),
  aFaire('À faire', 'Des tâches à cocher'),
  aPreparer(
    'À préparer',
    'Valise, fête, sortie… : à cocher au fur et à mesure',
  );

  const TypePenseBete(this.libelle, this.aide);
  final String libelle;
  final String aide;

  /// Avec des lignes à cocher (sinon, un texte).
  bool get estListe => this != note;

  static TypePenseBete depuis(Object? nom) => TypePenseBete.values.firstWhere(
    (t) => t.name == nom,
    orElse: () => TypePenseBete.note,
  );
}

/// Une ligne à cocher d'une liste.
class LignePenseBete {
  const LignePenseBete({
    required this.id,
    required this.texte,
    this.fait = false,
  });

  final String id;
  final String texte;
  final bool fait;

  LignePenseBete avec({String? texte, bool? fait}) => LignePenseBete(
    id: id,
    texte: texte ?? this.texte,
    fait: fait ?? this.fait,
  );

  Map<String, dynamic> toJson() => {'id': id, 'texte': texte, 'fait': fait};

  factory LignePenseBete.fromJson(Map<String, dynamic> json) => LignePenseBete(
    id: json['id'] as String? ?? '',
    texte: json['texte'] as String? ?? '',
    fait: json['fait'] as bool? ?? false,
  );
}

/// Pense-bête : une note, ou une liste de choses à faire ou à préparer.
class PenseBete {
  const PenseBete({
    required this.id,
    this.type = TypePenseBete.note,
    this.titre = '',
    this.texte = '',
    this.lignes = const [],
    this.epingle = false,
    required this.modifieLe,
  });

  final String id;
  final TypePenseBete type;
  final String titre;

  /// Contenu d'une note.
  final String texte;

  /// Lignes d'une liste.
  final List<LignePenseBete> lignes;

  /// En tête de liste et sur la vue d'ensemble.
  final bool epingle;
  final DateTime modifieLe;

  int get nombreFaits => lignes.where((l) => l.fait).length;
  int get nombreRestants => lignes.length - nombreFaits;

  bool get estVide =>
      titre.trim().isEmpty && texte.trim().isEmpty && lignes.isEmpty;

  /// Titre, ou à défaut le début du contenu.
  String get nom {
    if (titre.trim().isNotEmpty) {
      return titre.trim();
    }
    final debut = type.estListe
        ? (lignes.isEmpty ? '' : lignes.first.texte)
        : texte.trim().split('\n').first;
    return debut.isEmpty ? type.libelle : debut;
  }

  /// « 2 sur 5 faits », ou le texte de la note.
  String get resume {
    if (!type.estListe) {
      return titre.trim().isEmpty
          ? texte.trim().split('\n').skip(1).join('\n').trim()
          : texte.trim();
    }
    final n = nombreFaits;
    return lignes.isEmpty
        ? 'Liste vide'
        : '$n sur ${lignes.length} ${type == TypePenseBete.aPreparer ? 'prêt' : 'fait'}${n > 1 ? 's' : ''}';
  }

  PenseBete avec({
    String? titre,
    String? texte,
    List<LignePenseBete>? lignes,
    bool? epingle,
    DateTime? modifieLe,
  }) => PenseBete(
    id: id,
    type: type,
    titre: titre ?? this.titre,
    texte: texte ?? this.texte,
    lignes: lignes ?? this.lignes,
    epingle: epingle ?? this.epingle,
    modifieLe: modifieLe ?? this.modifieLe,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.name,
    'titre': titre,
    'texte': texte,
    'lignes': [for (final l in lignes) l.toJson()],
    'epingle': epingle,
    'modifieLe': modifieLe.toIso8601String(),
  };

  factory PenseBete.fromJson(Map<String, dynamic> json) => PenseBete(
    id: json['id'] as String,
    type: TypePenseBete.depuis(json['type']),
    titre: json['titre'] as String? ?? '',
    texte: json['texte'] as String? ?? '',
    lignes: [
      for (final l in (json['lignes'] as List?) ?? const [])
        LignePenseBete.fromJson((l as Map).cast<String, dynamic>()),
    ],
    epingle: json['epingle'] as bool? ?? false,
    modifieLe:
        DateTime.tryParse(json['modifieLe'] as String? ?? '') ?? DateTime(2000),
  );
}
