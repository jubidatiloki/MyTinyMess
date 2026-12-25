import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../data/depot.dart';
import '../models/aliment.dart';
import '../models/contrainte.dart';
import '../models/mots.dart';
import '../models/recette.dart';
import 'collection_controller.dart';
import 'contraintes_controller.dart';

export '../models/mots.dart';

/// L'ingrédient est-il dans le frigo ? On compare le premier mot significatif
/// de l'ingrédient (« pomme » pour « pommes de terre ») aux mots des aliments.
bool ingredientDisponible(Ingredient i, Iterable<String> nomsFrigo) {
  final cles = motsCles(i.nom);
  if (cles.isEmpty) {
    return false;
  }
  return nomsFrigo.any((nom) => motsCles(nom).contains(cles.first));
}

/// Une recette proposée, avec ce qu'on a et ce qui manque.
class Suggestion {
  const Suggestion({
    required this.recette,
    required this.disponibles,
    required this.manquants,
  });

  final Recette recette;
  final List<Ingredient> disponibles;

  /// Ingrédients à acheter (hors produits de placard).
  final List<Ingredient> manquants;

  /// Part des ingrédients déjà là (0 à 1).
  double get score {
    final total = disponibles.length + manquants.length;
    return total == 0 ? 0 : disponibles.length / total;
  }

  bool get complete => manquants.isEmpty;
}

/// Carnet de recettes : recettes intégrées (fichier fourni avec l'appli) +
/// recettes personnelles (enregistrées, clé `recettes`).
class RecettesController extends CollectionController<Recette> {
  RecettesController(
    Depot depot, {
    Future<List<Recette>> Function()? chargerIntegrees,
    this.contraintes,
  }) : _chargerIntegrees = chargerIntegrees ?? _depuisFichier,
       super(depot, cle) {
    contraintes?.addListener(_contraintesChangees);
  }

  /// Régimes et aliments exclus : les recettes qui ne les respectent pas ne
  /// sont pas proposées.
  final ContraintesController? contraintes;

  /// Conflits déjà calculés, par recette.
  var _conflits = Expando<List<Conflit>>();

  void _contraintesChangees() {
    _conflits = Expando();
    notifyListeners();
  }

  @override
  void dispose() {
    contraintes?.removeListener(_contraintesChangees);
    super.dispose();
  }

  /// Contraintes que [r] ne respecte pas.
  List<Conflit> conflits(Recette r) =>
      _conflits[r] ??= contraintes?.conflits(r) ?? const [];

  bool convient(Recette r) => conflits(r).isEmpty;

  static const cle = 'recettes';
  static const fichier = 'assets/data/recettes.json';

  /// Favoris et recettes réalisées (toutes recettes, intégrées comprises).
  static const cleSuivi = 'suiviRecettes';
  Map<String, SuiviRecette> _suivi = {};

  /// Photos ajoutées par l'utilisateur (toutes recettes, intégrées
  /// comprises), à part pour ne pas alourdir les recettes.
  static const clePhotos = 'photosRecettes';
  List<Map<String, dynamic>> _photos = [];
  final _octets = <String, Uint8List>{};

  final Future<List<Recette>> Function() _chargerIntegrees;
  List<Recette> _integrees = const [];

  static Future<List<Recette>> _depuisFichier() async {
    final texte = await rootBundle.loadString(fichier);
    return [
      for (final r in jsonDecode(texte) as List)
        Recette.fromJson(
          (r as Map).cast<String, dynamic>(),
          source: SourceRecette.integree,
        ),
    ];
  }

  @override
  Recette depuisJson(Map<String, dynamic> json) => Recette.fromJson(json);
  @override
  Map<String, dynamic> versJson(Recette element) => element.toJson();
  @override
  String idDe(Recette element) => element.id;

  @override
  Future<void> charger() async {
    try {
      _integrees = await _chargerIntegrees();
    } catch (_) {
      _integrees = const []; // carnet intégré illisible : on continue
    }
    _suivi = {
      for (final j in await depot.lire(cleSuivi))
        j['id'] as String: SuiviRecette.fromJson(j),
    };
    await _lirePhotos();
    await super.charger();
  }

  Future<void> _lirePhotos() async {
    _photos = await depot.lire(clePhotos);
    _octets.clear();
  }

  /// Relit seulement les photos (changées sur un autre appareil).
  Future<void> chargerPhotos() async {
    await _lirePhotos();
    notifyListeners();
  }

  /// Photo (JPEG) ajoutée à cette recette, ou null.
  Uint8List? photo(String id) {
    final deja = _octets[id];
    if (deja != null) {
      return deja;
    }
    for (final p in _photos) {
      if (p['id'] == id && p['image'] is String) {
        try {
          return _octets[id] = base64Decode(p['image'] as String);
        } on FormatException {
          return null;
        }
      }
    }
    return null;
  }

  /// Ajoute ou remplace la photo d'une recette ([octets] null : la retire).
  Future<void> definirPhoto(Recette r, Uint8List? octets) async {
    _octets.remove(r.id);
    _photos = [
      for (final p in _photos)
        if (p['id'] != r.id) p,
      if (octets != null)
        {'id': r.id, 'nom': r.nom, 'image': base64Encode(octets)},
    ];
    notifyListeners();
    await depot.ecrire(clePhotos, _photos);
  }

  /// La photo d'une recette supprimée ne sert plus.
  @override
  Future<void> supprimer(String id) async {
    final r = parId(id);
    await super.supprimer(id);
    if (r != null && photo(id) != null) {
      await definirPhoto(r, null);
    }
  }

  List<Recette> get integrees => List.unmodifiable(_integrees);

  SuiviRecette suivi(String id) => _suivi[id] ?? SuiviRecette(id: id);
  bool estFavorite(String id) => suivi(id).favori;

  Future<void> basculerFavori(String id) =>
      _changerSuivi(suivi(id).avec(favori: !estFavorite(id)));

  /// « Je l'ai faite » : une fois de plus, aujourd'hui.
  Future<void> marquerFaite(String id, [DateTime? jour]) {
    final s = suivi(id);
    return _changerSuivi(
      s.avec(fois: s.fois + 1, derniere: jour ?? DateTime.now()),
    );
  }

  Future<void> _changerSuivi(SuiviRecette s) async {
    if (s.vide) {
      _suivi.remove(s.id);
    } else {
      _suivi[s.id] = s;
    }
    notifyListeners();
    await depot.ecrire(cleSuivi, [for (final v in _suivi.values) v.toJson()]);
  }

  /// Carnet complet : intégrées puis personnelles, triées par nom.
  List<Recette> get toutes =>
      [..._integrees, ...elements]
        ..sort((a, b) => normaliser(a.nom).compareTo(normaliser(b.nom)));

  Recette? recette(String? id) {
    if (id == null) {
      return null;
    }
    for (final r in _integrees) {
      if (r.id == id) {
        return r;
      }
    }
    return parId(id);
  }

  /// Ajoute une recette trouvée en ligne au carnet personnel.
  Future<Recette> ajouterAuCarnet(Recette r) async {
    final copie = r.copie(id: const Uuid().v4(), source: SourceRecette.perso);
    await enregistrer(copie);
    return copie;
  }

  /// Recettes du carnet (favorites d'abord, puis par nom).
  List<Recette> rechercher({String texte = '', StyleRecette? style}) {
    final t = normaliser(texte.trim());
    final liste = toutes.where((r) {
      if (style != null && !r.styles.contains(style)) {
        return false;
      }
      if (t.isEmpty) {
        return true;
      }
      return normaliser(
        [r.nom, ...r.ingredients.map((i) => i.nom)].join(' '),
      ).contains(t);
    }).toList();
    // Tri stable : l'ordre alphabétique est gardé dans chaque groupe.
    return [
      ...liste.where((r) => estFavorite(r.id)),
      ...liste.where((r) => !estFavorite(r.id)),
    ];
  }

  Suggestion analyser(Recette r, Iterable<String> nomsFrigo) {
    final dispo = <Ingredient>[];
    final manque = <Ingredient>[];
    for (final i in r.ingredients) {
      if (i.placard) {
        continue;
      }
      (ingredientDisponible(i, nomsFrigo) ? dispo : manque).add(i);
    }
    return Suggestion(recette: r, disponibles: dispo, manquants: manque);
  }

  /// Recettes réalisables avec le frigo (aliments en stock), les plus
  /// complètes d'abord. Au moins un ingrédient doit être déjà là. Celles qui
  /// ne respectent pas les contraintes n'y sont que si
  /// [sansContraintes] est vrai.
  List<Suggestion> suggestions(
    Iterable<Aliment> frigo, {
    StyleRecette? style,
    bool sansContraintes = false,
  }) {
    final noms = [
      for (final a in frigo)
        if (a.enStock) a.nom,
    ];
    final liste = [
      for (final r in toutes)
        if ((style == null || r.styles.contains(style)) &&
            (sansContraintes || convient(r)))
          analyser(r, noms),
    ].where((s) => s.disponibles.isNotEmpty).toList();
    liste.sort((a, b) {
      final c = b.score.compareTo(a.score);
      if (c != 0) {
        return c;
      }
      return a.manquants.length.compareTo(b.manquants.length);
    });
    return liste;
  }
}
