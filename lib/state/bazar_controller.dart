import '../data/depot.dart';
import '../models/objet.dart';
import 'collection_controller.dart';
import 'lieux_controller.dart';

/// « Mon bazar » : les objets de la maison.
class BazarController extends CollectionController<Objet> {
  BazarController(Depot depot, {this.lieux}) : super(depot, cle);

  static const cle = 'objets';

  /// Emplacements personnalisés (lieux de type « Bazar »).
  LieuxController? lieux;

  @override
  Objet depuisJson(Map<String, dynamic> json) => Objet.fromJson(json);
  @override
  Map<String, dynamic> versJson(Objet element) => element.toJson();
  @override
  String idDe(Objet element) => element.id;

  /// Nombre total d'objets.
  int get total => elements.fold(0, (s, o) => s + o.quantite);

  /// Nombre d'objets dans ce lieu, y compris dans ce qu'il contient.
  int nombreDans(String lieuId) {
    final dedans = lieux?.descendantsEtSoi(lieuId) ?? {lieuId};
    return elements
        .where((o) => dedans.contains(o.lieuId))
        .fold(0, (s, o) => s + o.quantite);
  }

  /// « Garage › Établi » (null si pas rangé).
  String? emplacementDe(Objet o) => lieux?.chemin(o.lieuId);

  /// Objets prêtés.
  List<Objet> get pretes => elements.where((o) => o.estPrete).toList();

  /// Garanties qui se terminent dans le mois, la plus proche d'abord.
  List<Objet> garantiesBientotFinies([DateTime? aujourdhui]) =>
      elements.where((o) => o.garantieBientotFinie(aujourdhui)).toList()
        ..sort((a, b) => a.finGarantie!.compareTo(b.finGarantie!));

  Future<void> preter(String id, String a) async {
    final o = parId(id);
    if (o != null) {
      await enregistrer(o.preter(a));
    }
  }

  Future<void> rendre(String id) async {
    final o = parId(id);
    if (o != null) {
      await enregistrer(o.rendre());
    }
  }

  /// Objets correspondant à la recherche (nom, notes, emplacement, personne
  /// à qui il est prêté), à la catégorie et à l'emplacement ([lieuId] : ce
  /// lieu et tout ce qu'il contient). Triés par nom.
  List<Objet> rechercher({
    String texte = '',
    CategorieObjet? categorie,
    String? lieuId,
    bool seulementPretes = false,
  }) {
    final t = normaliser(texte.trim());
    final dansLieu = lieuId == null
        ? null
        : (lieux?.descendantsEtSoi(lieuId) ?? {lieuId});
    return elements.where((o) {
      if (categorie != null && o.categorie != categorie) {
        return false;
      }
      if (seulementPretes && !o.estPrete) {
        return false;
      }
      if (dansLieu != null && !dansLieu.contains(o.lieuId)) {
        return false;
      }
      if (t.isEmpty) {
        return true;
      }
      return normaliser(
        [
          o.nom,
          o.categorie.libelle,
          o.notes,
          o.pretA ?? '',
          emplacementDe(o) ?? '',
        ].join(' '),
      ).contains(t);
    }).toList()..sort((a, b) => normaliser(a.nom).compareTo(normaliser(b.nom)));
  }
}
