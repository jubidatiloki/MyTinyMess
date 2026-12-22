import 'package:uuid/uuid.dart';

import '../data/depot.dart';
import '../models/bouteille.dart';
import '../models/lieu.dart';
import '../models/recette.dart';
import 'collection_controller.dart';
import 'lieux_controller.dart';

class CaveController extends CollectionController<Bouteille> {
  CaveController(Depot depot, {this.lieux}) : super(depot, cle);

  static const cle = 'bouteilles';

  /// Emplacements personnalisés (communs avec la bibliothèque).
  LieuxController? lieux;

  @override
  Bouteille depuisJson(Map<String, dynamic> json) => Bouteille.fromJson(json);
  @override
  Map<String, dynamic> versJson(Bouteille element) => element.toJson();
  @override
  String idDe(Bouteille element) => element.id;

  /// Nombre total de bouteilles dans la cave.
  int get totalBouteilles => elements.fold(0, (s, b) => s + b.quantite);

  /// Vins à boire en priorité (garde qui se termine), le plus pressé
  /// d'abord.
  List<Bouteille> aBoireEnPriorite([DateTime? aujourdhui]) {
    final annee = (aujourdhui ?? DateTime.now()).year;
    return elements.where((b) => b.aBoireVite(annee)).toList()
      ..sort((a, b) => a.aBoireAvant!.compareTo(b.aBoireAvant!));
  }

  /// Bouteilles bues (ou sorties) : la plus récente d'abord.
  List<VinBu> get vinsBus => [
    for (final b in elements)
      for (var i = 0; i < b.mouvements.length; i++)
        if (b.mouvements[i].estSortie)
          VinBu(bouteille: b, index: i, mouvement: b.mouvements[i]),
  ]..sort((a, b) => b.mouvement.date.compareTo(a.mouvement.date));

  /// Note et commentaire de dégustation d'une bouteille bue.
  Future<void> noterDegustation(
    String id,
    int index, {
    int? note,
    String? commentaire,
  }) => _modifier(
    id,
    (b) => b.avecDegustation(index, note: note, commentaire: commentaire),
  );

  /// Vins en stock qui vont avec cette recette : un mot de leurs accords
  /// se retrouve dans son nom, ses ingrédients ou ses styles.
  List<Bouteille> accordsPour(Recette r) {
    final cible = singulier(
      [
        r.nom,
        for (final i in r.ingredients) i.nom,
        for (final s in r.styles) s.libelle,
      ].join(' '),
    );
    return elements
        .where((b) => b.enStock && b.motsAccords.any(cible.contains))
        .toList()
      ..sort((a, b) => normaliser(a.nom).compareTo(normaliser(b.nom)));
  }

  /// Nombre de bouteilles de ce type (pour l'écran des types).
  int nombreDeType(String typeId) => elements
      .where((b) => b.typeId == typeId)
      .fold(0, (s, b) => s + b.quantite);

  /// Nombre de bouteilles dans ce lieu, y compris dans ce qu'il contient.
  int nombreDans(String lieuId) {
    final dedans = lieux?.descendantsEtSoi(lieuId) ?? {lieuId};
    return elements
        .where((b) => dedans.contains(b.emplacement.lieuId))
        .fold(0, (s, b) => s + b.quantite);
  }

  /// « Cave › Casier A · rangée 2 » (vide si rien n'est précisé).
  String emplacementDe(Bouteille b) =>
      b.emplacement.libelle(lieux?.chemin(b.emplacement.lieuId));

  /// Bouteille déjà scannée avec ce code-barres.
  Bouteille? parCodeBarres(String code) {
    for (final b in elements) {
      if (b.codeBarres == code) {
        return b;
      }
    }
    return null;
  }

  /// Commentaire des entrées faites par scan.
  static const scannee = 'Scannée';

  /// Une bouteille de plus avec ce code-barres, rangée dans [lieuId] : dans
  /// la fiche de cet emplacement, sinon dans une fiche sans emplacement ou
  /// épuisée (qui y est alors rangée), sinon dans une copie de la fiche.
  /// Sans [lieuId], la première fiche connue. null si le code est inconnu.
  Future<Bouteille?> ajouterScannee(String code, String? lieuId) async {
    final connues = elements.where((b) => b.codeBarres == code).toList();
    if (connues.isEmpty) {
      return null;
    }
    Bouteille? choix = lieuId == null
        ? connues.first
        : connues.where((b) => b.emplacement.lieuId == lieuId).firstOrNull;
    if (choix == null) {
      final libre = connues
          .where((b) => b.emplacement.lieuId == null || !b.enStock)
          .firstOrNull;
      choix = libre != null
          ? libre.avecEmplacement(Emplacement(lieuId: lieuId))
          : Bouteille.fromJson({
              ...connues.first.toJson()
                ..remove('niveau')
                ..remove('mouvements'),
              'id': const Uuid().v4(),
              'quantite': 0,
              'emplacement': Emplacement(lieuId: lieuId).toJson(),
            });
    }
    final b = choix.ajouter(1, commentaire: scannee);
    await enregistrer(b);
    return b;
  }

  /// Annule la dernière entrée par scan : une bouteille de moins, sans la
  /// compter comme bue. La fiche disparaît si elle ne contenait que ça.
  Future<void> annulerScan(String id) async {
    final b = parId(id);
    if (b == null) {
      return;
    }
    final i = b.mouvements.lastIndexWhere((m) => m.commentaire == scannee);
    if (b.quantite <= 1 && b.mouvements.length <= 1) {
      await supprimer(id);
      return;
    }
    await enregistrer(
      Bouteille.fromJson({
        ...b.toJson(),
        'quantite': b.quantite > 0 ? b.quantite - 1 : 0,
        'mouvements': [
          for (final (n, m) in b.mouvements.indexed)
            if (n != i) m.toJson(),
        ],
      }),
    );
  }

  Future<void> ajouterBouteilles(String id, int n, {String? commentaire}) =>
      _modifier(id, (b) => b.ajouter(n, commentaire: commentaire));

  Future<void> retirerBouteilles(String id, int n, {String? commentaire}) =>
      _modifier(id, (b) => b.retirer(n, commentaire: commentaire));

  Future<void> _modifier(String id, Bouteille Function(Bouteille) action) {
    final b = parId(id);
    if (b == null) {
      throw StateError('Bouteille introuvable : $id');
    }
    return enregistrer(action(b));
  }

  /// Transforme les zones saisies en texte libre (versions ≤ 0.2) en lieux
  /// personnalisés : une zone = un lieu de premier niveau, réutilisé s'il
  /// existe déjà sous ce nom.
  Future<void> migrerZones() async {
    final l = lieux;
    if (l == null) {
      return;
    }
    for (final b in elements) {
      final zone = b.emplacement.ancienneZone;
      if (zone == null || b.emplacement.lieuId != null) {
        continue;
      }
      final existant = l
          .enfants(null, type: TypeLieu.cave)
          .where((x) => normaliser(x.nom) == normaliser(zone));
      final lieu = existant.isNotEmpty
          ? existant.first
          : await l.creer(zone, type: TypeLieu.cave);
      await enregistrer(b.avecEmplacement(b.emplacement.avecLieu(lieu.id)));
    }
  }

  /// Bouteilles correspondant à la recherche (nom, appellation, région,
  /// emplacement…), au type et à l'emplacement ([lieuId] : ce lieu et tout
  /// ce qu'il contient). Celles en stock d'abord, puis par nom.
  List<Bouteille> rechercher({
    String texte = '',
    String? typeId,
    bool seulementEnStock = false,
    String? lieuId,
    bool aBoire = false,
  }) {
    final annee = DateTime.now().year;
    final t = normaliser(texte.trim());
    final dansLieu = lieuId == null
        ? null
        : (lieux?.descendantsEtSoi(lieuId) ?? {lieuId});
    final resultat = elements.where((b) {
      if (typeId != null && b.typeId != typeId) {
        return false;
      }
      if (seulementEnStock && !b.enStock) {
        return false;
      }
      if (aBoire && !b.aBoireVite(annee)) {
        return false;
      }
      if (dansLieu != null && !dansLieu.contains(b.emplacement.lieuId)) {
        return false;
      }
      if (t.isEmpty) {
        return true;
      }
      final cible = normaliser(
        [
          b.nom,
          b.producteur ?? '',
          b.appellation ?? '',
          b.region ?? '',
          b.millesime?.toString() ?? '',
          emplacementDe(b),
        ].join(' '),
      );
      return cible.contains(t);
    }).toList();
    resultat.sort((a, b) {
      if (a.enStock != b.enStock) {
        return a.enStock ? -1 : 1;
      }
      if (aBoire && a.aBoireAvant != b.aBoireAvant) {
        return a.aBoireAvant!.compareTo(b.aBoireAvant!);
      }
      return normaliser(a.nom).compareTo(normaliser(b.nom));
    });
    return resultat;
  }
}

/// Une bouteille bue : le vin et le mouvement de sortie (n° [index]).
class VinBu {
  const VinBu({
    required this.bouteille,
    required this.index,
    required this.mouvement,
  });

  final Bouteille bouteille;
  final int index;
  final Mouvement mouvement;
}
