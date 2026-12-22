/// Où en est la lecture du livre.
enum StatutLecture {
  aLire('À lire'),
  enCours('En cours'),
  lu('Lu'),

  /// Livre que l'on aimerait avoir : pas encore dans la bibliothèque.
  souhait('Liste de souhaits');

  const StatutLecture(this.libelle);
  final String libelle;
}

/// Qui a le livre en main.
enum Possession {
  /// Le livre est à moi et dans ma bibliothèque.
  possede('Chez moi'),

  /// Le livre est à moi mais je l'ai prêté à quelqu'un.
  prete('Prêté'),

  /// Le livre n'est pas à moi : on me l'a prêté.
  emprunte('Emprunté');

  const Possession(this.libelle);
  final String libelle;
}

T _enumParNom<T extends Enum>(List<T> valeurs, Object? nom, T parDefaut) {
  for (final v in valeurs) {
    if (v.name == nom) {
      return v;
    }
  }
  return parDefaut;
}

class Livre {
  const Livre({
    required this.id,
    required this.titre,
    this.auteur = '',
    this.isbn,
    this.annee,
    this.genre,
    this.statut = StatutLecture.aLire,
    this.note,
    this.notes = '',
    this.possession = Possession.possede,
    this.personne,
    this.datePret,
    this.lieuId,
    this.dateRetour,
    this.dateLu,
    this.serie,
    this.tome,
  });

  final String id;
  final String titre;
  final String auteur;
  final String? isbn;
  final int? annee;
  final String? genre;
  final StatutLecture statut;

  /// Note personnelle de 1 à 5 (null = pas noté).
  final int? note;

  /// Notes libres (avis, citations, résumé…).
  final String notes;
  final Possession possession;

  /// Personne à qui le livre est prêté, ou qui me l'a prêté.
  final String? personne;
  final DateTime? datePret;

  /// Emplacement personnalisé où le livre est rangé (voir `Lieu`).
  final String? lieuId;

  /// Date de retour prévue d'un prêt.
  final DateTime? dateRetour;

  /// Jour où le livre a été marqué « Lu ».
  final DateTime? dateLu;

  /// Série (« Astérix ») et numéro du tome.
  final String? serie;
  final int? tome;

  /// Prêt dont la date de retour est passée.
  bool enRetard([DateTime? aujourdhui]) {
    if (estChezMoi || dateRetour == null) {
      return false;
    }
    final a = aujourdhui ?? DateTime.now();
    return dateRetour!.isBefore(DateTime(a.year, a.month, a.day));
  }

  /// « Naruto, tome 3 : … », « One Piece T12 », « Akira - vol. 2 ».
  static final _titreDeTome = RegExp(
    r'^(.+?)[\s,.:;(–-]+'
    r'(?:(?:tome|vol(?:ume)?\.?|n°)\s*(\d{1,3})\b|t\.?(\d{1,3})(?=$|[\s:,.)–-]))',
    caseSensitive: false,
  );

  /// Saga du livre : la série de sa fiche, sinon celle que dit son titre.
  String? get saga {
    final s = serie?.trim() ?? '';
    return s.isNotEmpty ? s : _titreDeTome.firstMatch(titre.trim())?[1];
  }

  /// Numéro dans la saga : celui de la fiche, sinon celui du titre.
  int? get numeroTome {
    if (tome != null) {
      return tome;
    }
    final m = _titreDeTome.firstMatch(titre.trim());
    return int.tryParse(m?[2] ?? m?[3] ?? '');
  }

  /// Le livre rangé dans cette saga (null : dans aucune).
  Livre avecSaga(String? saga, int? tome) => Livre.fromJson({
    ...toJson()
      ..remove('serie')
      ..remove('tome'),
    'serie': ?saga,
    'tome': ?tome,
  });

  bool get estChezMoi => possession == Possession.possede;

  /// Dans la liste de souhaits (pas encore possédé).
  bool get estSouhait => statut == StatutLecture.souhait;

  /// Le livre est prêté à [a] (ou emprunté si [emprunte] est vrai).
  Livre preter(String a, {DateTime? le, bool emprunte = false}) => _copie(
    possession: emprunte ? Possession.emprunte : Possession.prete,
    personne: a,
    datePret: le ?? DateTime.now(),
  );

  /// Le livre revient : il est de nouveau chez moi, sans prêt en cours.
  Livre rendre() => _copie(
    possession: Possession.possede,
    personne: null,
    datePret: null,
    dateRetour: null,
  );

  /// Livre souhaité enfin arrivé : à lire, rangé dans [lieuId].
  Livre recu(String? lieuId) => Livre.fromJson({
    ...toJson()..remove('lieuId'),
    'statut': StatutLecture.aLire.name,
    'lieuId': ?lieuId,
  });

  /// Change le statut ; passé à « Lu », le jour est retenu.
  Livre avecStatut(StatutLecture s, [DateTime? le]) => _copie(
    statut: s,
    possession: possession,
    personne: personne,
    datePret: datePret,
    dateRetour: dateRetour,
    dateLu: s != StatutLecture.lu
        ? null
        : statut == StatutLecture.lu
        ? dateLu
        : le ?? DateTime.now(),
  );

  Livre _copie({
    StatutLecture? statut,
    required Possession possession,
    required String? personne,
    required DateTime? datePret,
    DateTime? dateRetour,
    DateTime? dateLu,
  }) => Livre(
    id: id,
    titre: titre,
    auteur: auteur,
    isbn: isbn,
    annee: annee,
    genre: genre,
    statut: statut ?? this.statut,
    note: note,
    notes: notes,
    possession: possession,
    personne: personne,
    datePret: datePret,
    lieuId: lieuId,
    dateRetour: dateRetour,
    dateLu: dateLu ?? (statut == null ? this.dateLu : null),
    serie: serie,
    tome: tome,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'titre': titre,
    'auteur': auteur,
    if (isbn != null) 'isbn': isbn,
    if (annee != null) 'annee': annee,
    if (genre != null) 'genre': genre,
    'statut': statut.name,
    if (note != null) 'note': note,
    'notes': notes,
    'possession': possession.name,
    if (personne != null) 'personne': personne,
    if (datePret != null) 'datePret': datePret!.toIso8601String(),
    if (lieuId != null) 'lieuId': lieuId,
    if (dateRetour != null) 'dateRetour': dateRetour!.toIso8601String(),
    if (dateLu != null) 'dateLu': dateLu!.toIso8601String(),
    if (serie != null) 'serie': serie,
    if (tome != null) 'tome': tome,
  };

  factory Livre.fromJson(Map<String, dynamic> json) => Livre(
    id: json['id'] as String,
    titre: json['titre'] as String? ?? '',
    auteur: json['auteur'] as String? ?? '',
    isbn: json['isbn'] as String?,
    annee: (json['annee'] as num?)?.toInt(),
    genre: json['genre'] as String?,
    statut: _enumParNom(
      StatutLecture.values,
      json['statut'],
      StatutLecture.aLire,
    ),
    note: (json['note'] as num?)?.toInt(),
    notes: json['notes'] as String? ?? '',
    possession: _enumParNom(
      Possession.values,
      json['possession'],
      Possession.possede,
    ),
    personne: json['personne'] as String?,
    datePret: DateTime.tryParse(json['datePret'] as String? ?? ''),
    lieuId: json['lieuId'] as String?,
    dateRetour: DateTime.tryParse(json['dateRetour'] as String? ?? ''),
    dateLu: DateTime.tryParse(json['dateLu'] as String? ?? ''),
    serie: json['serie'] as String?,
    tome: (json['tome'] as num?)?.toInt(),
  );
}
