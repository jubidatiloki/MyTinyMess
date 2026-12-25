import '../data/depot.dart';
import '../models/contrainte.dart';
import '../models/mots.dart';
import '../models/recette.dart';
import 'collection_controller.dart';

/// Contraintes alimentaires (clé `contraintesRecettes`) : régimes et aliments
/// à exclure des recettes, partagés par tout le foyer.
class ContraintesController extends CollectionController<Contrainte> {
  ContraintesController(Depot depot) : super(depot, cle);

  static const cle = 'contraintesRecettes';

  @override
  Contrainte depuisJson(Map<String, dynamic> json) => Contrainte.fromJson(json);
  @override
  Map<String, dynamic> versJson(Contrainte element) => element.toJson();
  @override
  String idDe(Contrainte element) => element.id;

  /// Contraintes à respecter : régimes, puis aliments exclus par nom.
  List<Contrainte> get actives {
    final aliments = exclus;
    return [
      for (final r in Regime.values)
        for (final c in elements)
          if (c.regime == r) c,
      ...aliments,
    ];
  }

  List<Contrainte> get exclus => [
    for (final c in elements)
      if (c.aliment != null) c,
  ]..sort((a, b) => normaliser(a.aliment!).compareTo(normaliser(b.aliment!)));

  bool suit(Regime r) => parId(Contrainte.regime(r).id) != null;

  Future<void> changerRegime(Regime r, bool actif) {
    final c = Contrainte.regime(r);
    return actif ? enregistrer(c) : supprimer(c.id);
  }

  /// Exclut un aliment ; false si le nom ne veut rien dire.
  Future<bool> exclure(String aliment) async {
    final nom = aliment.trim();
    if (motsCles(nom).isEmpty) {
      return false;
    }
    await enregistrer(Contrainte.aliment(nom));
    return true;
  }

  /// « Végétarien, sans champignons », ou null sans contrainte.
  String? get resume {
    final l = actives.map((c) => c.libelle).join(', ').toLowerCase();
    return l.isEmpty ? null : '${l[0].toUpperCase()}${l.substring(1)}';
  }

  List<Conflit> conflits(Recette r) => [
    for (final c in actives)
      if (c.interditsDans(r) case final i when i.isNotEmpty)
        (contrainte: c, ingredients: i),
  ];
}
