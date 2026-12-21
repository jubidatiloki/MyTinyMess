import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../data/recherche_recettes.dart';
import '../models/agenda.dart';
import '../models/aliment.dart';
import '../models/lieu.dart';
import '../models/recette.dart';
import '../models/seance_cuisine.dart';
import 'agenda_controller.dart';
import 'cave_controller.dart';
import 'collection_controller.dart';
import 'frigo_controller.dart';
import 'recettes_controller.dart';
import 'seances_controller.dart';

/// Ce dont ont besoin les écrans Repas, Agenda et Courses : regroupé pour ne
/// pas passer six paramètres partout.
class Cuisine {
  const Cuisine({
    required this.recettes,
    required this.frigo,
    required this.courses,
    required this.repas,
    required this.evenements,
    this.enLigne,
    this.cave,
    this.habituels,
    this.seances,
  });

  final RecettesController recettes;
  final FrigoController frigo;
  final CoursesController courses;
  final RepasController repas;
  final EvenementsController evenements;

  /// Recherche de recettes sur Internet (null = indisponible).
  final RechercheRecettes? enLigne;

  /// Cave : vins qui vont avec une recette (accords mets-vins).
  final CaveController? cave;

  /// Produits achetés régulièrement (liste de courses).
  final HabituelsController? habituels;

  /// Séances de batch cooking (null = indisponible).
  final SeancesController? seances;

  /// Recettes à proposer pour le menu d'une semaine : celles réalisables
  /// avec le frigo d'abord, les favorites en tête, puis le reste du carnet
  /// (sans boissons ni apéritifs). Celles prévues la semaine d'avant
  /// passent en dernier, pour varier.
  List<Recette> candidatsMenu(DateTime lundi) {
    final avant = {
      for (final r in repas.entre(lundi.subtract(const Duration(days: 7)), 7))
        ?r.recetteId,
    };
    bool plat(Recette r) =>
        !r.styles.contains(StyleRecette.boisson) &&
        !r.styles.contains(StyleRecette.aperitif);
    final ordre = <Recette>[
      for (final s in recettes.suggestions(frigo.elements)) s.recette,
      ...recettes.toutes,
    ].where(plat);
    final vus = <String>{};
    final uniques = [
      for (final r in ordre)
        if (vus.add(r.id)) r,
    ];
    int rang(Recette r) =>
        (avant.contains(r.id) ? 2 : 0) + (recettes.estFavorite(r.id) ? 0 : 1);
    // Tri stable : on garde l'ordre (frigo d'abord) à rang égal.
    final indexes = {for (var i = 0; i < uniques.length; i++) uniques[i].id: i};
    return uniques..sort((a, b) {
      final c = rang(a).compareTo(rang(b));
      return c != 0 ? c : indexes[a.id]!.compareTo(indexes[b.id]!);
    });
  }

  /// Ingrédients à acheter pour ces recettes : ni dans le frigo, ni déjà
  /// sur la liste de courses, chacun une seule fois (avec la recette qui en
  /// a besoin).
  List<({Ingredient ingredient, Recette recette})> aAcheterPour(
    Iterable<Recette> liste,
  ) {
    final noms = [
      for (final a in frigo.elements)
        if (a.enStock) a.nom,
    ];
    final vus = <String>{};
    return [
      for (final r in liste)
        for (final i in recettes.analyser(r, noms).manquants)
          if (!courses.contient(i.nom) && vus.add(normaliser(i.nom.trim())))
            (ingredient: i, recette: r),
    ];
  }

  /// Pour redessiner un écran dès que l'un d'eux change.
  Listenable get tout => Listenable.merge([
    recettes,
    frigo,
    courses,
    repas,
    evenements,
    ?cave,
    ?habituels,
    ?seances,
  ]);

  // ---------------------------------------------------------------------
  // Batch cooking

  /// Recettes de la séance, avec leur nombre de fois (recettes supprimées
  /// du carnet ignorées).
  List<({Recette recette, int fois})> platsDe(SeanceCuisine s) => [
    for (final p in s.plats)
      if (recettes.recette(p.recetteId) case final r?)
        (recette: r, fois: p.fois),
  ];

  /// Ingrédients de la séance (hors placard), quantités multipliées.
  Iterable<({Recette recette, Ingredient ingredient})> _ingredients(
    SeanceCuisine s, {
    bool manquants = false,
  }) sync* {
    final noms = [
      for (final a in frigo.elements)
        if (a.enStock) a.nom,
    ];
    for (final (:recette, :fois) in platsDe(s)) {
      final liste = manquants
          ? recettes.analyser(recette, noms).manquants
          : recette.ingredients.where((i) => !i.placard);
      for (final i in liste) {
        yield (
          recette: recette,
          ingredient: Ingredient(
            nom: i.nom,
            quantite: quantiteAjustee(i.quantite, fois.toDouble()),
          ),
        );
      }
    }
  }

  /// Ce qu'il faut acheter pour la séance, ingrédient par ingrédient (les
  /// quantités des recettes additionnées) : ni au frigo, ni déjà sur la
  /// liste de courses.
  List<IngredientCommun> aAcheterPourSeance(SeanceCuisine s) => [
    for (final i in reunirIngredients(
      _ingredients(s, manquants: true),
      normaliser,
    ))
      if (!courses.contient(i.nom)) i,
  ];

  /// Ingrédients de plusieurs recettes, à préparer en une fois (éplucher
  /// et couper tous les oignons d'un coup…).
  List<IngredientCommun> preparationsCommunes(SeanceCuisine s) => [
    for (final i in reunirIngredients(_ingredients(s), normaliser))
      if (i.recettes.length > 1) i,
  ];

  /// Enregistre la séance et son rappel dans l'agenda (une activité).
  Future<void> enregistrerSeance(SeanceCuisine s) async {
    await seances?.enregistrer(s);
    final noms = [for (final p in platsDe(s)) p.recette.nom];
    final existant = evenements.parId(s.idEvenement);
    await evenements.enregistrer(
      Evenement(
        id: s.idEvenement,
        titre: 'Batch cooking',
        date: s.date,
        heure: existant?.heure,
        type: TypeEvenement.activite,
        notes: noms.join(', '),
      ),
    );
  }

  /// Supprime la séance et son rappel.
  Future<void> supprimerSeance(SeanceCuisine s) async {
    await seances?.supprimer(s.id);
    await evenements.supprimer(s.idEvenement);
  }

  /// Emplacement du frigo ou du congélateur, d'après son nom (null si aucun
  /// ne correspond).
  String? lieuPlats({required bool congelateur}) {
    final lieux = [
      for (final n in frigo.lieux?.arbre(type: TypeLieu.frigo) ?? const [])
        n.lieu,
    ];
    bool nomme(Lieu l, List<String> mots) =>
        mots.any(normaliser(l.nom).contains);
    final mots = congelateur
        ? ['congel']
        : ['frigo', 'refrigerateur', 'frigidaire'];
    for (final l in lieux) {
      if (nomme(l, mots) && (congelateur || !nomme(l, ['congel']))) {
        return l.id;
      }
    }
    return null;
  }

  /// Fin de séance : chaque plat entre au frigo (catégorie « Plats
  /// préparés », [PlatRange.boites] boîtes, à manger dans les 3 jours) ou au
  /// congélateur (3 mois), les recettes comptent comme faites et la séance
  /// est retirée. Renvoie les plats rangés.
  Future<List<({Aliment aliment, Recette recette})>> rangerSeance(
    SeanceCuisine s,
    List<PlatRange> plats,
  ) async {
    final ranges = <({Aliment aliment, Recette recette})>[];
    for (final p in plats) {
      if (p.boites < 1) {
        continue;
      }
      final jours = p.congelateur
          ? SeanceCuisine.joursCongelateur
          : SeanceCuisine.joursFrigo;
      final d = s.date;
      final aliment = Aliment(
        id: const Uuid().v4(),
        nom: p.recette.nom,
        categorie: SeanceCuisine.categoriePlats,
        quantite: p.boites,
        unite: SeanceCuisine.unitePlats,
        datePeremption: DateTime(d.year, d.month, d.day + jours),
        dateAjout: d,
        lieuId: p.lieuId ?? lieuPlats(congelateur: p.congelateur),
        notes: p.congelateur
            ? 'Batch cooking du ${d.day}/${d.month} · congelé'
            : 'Batch cooking du ${d.day}/${d.month}',
      );
      await frigo.enregistrer(aliment);
      await recettes.marquerFaite(p.recette.id, d);
      ranges.add((aliment: aliment, recette: p.recette));
    }
    await seances?.supprimer(s.id);
    return ranges;
  }

  /// Répartit les boîtes du frigo dans les repas libres, du soir de
  /// [depuis] jusqu'à leur date limite : d'abord celles qui se gardent le
  /// moins, en évitant le même plat deux repas de suite. Rien n'est
  /// enregistré (voir [RepasController.prevoirMenu]).
  List<RepasPropose> repartirPlats(
    Iterable<({Aliment aliment, Recette recette})> plats,
    DateTime depuis,
  ) {
    final restes =
        [
          for (final p in plats)
            if (p.aliment.datePeremption != null && p.aliment.quantite > 0)
              (p: p, n: p.aliment.quantite),
        ]..sort(
          (a, b) => a.p.aliment.datePeremption!.compareTo(
            b.p.aliment.datePeremption!,
          ),
        );
    if (restes.isEmpty) {
      return [];
    }
    final debut = jourDe(depuis);
    final fin = jourDe(restes.last.p.aliment.datePeremption!);
    final jours = [
      for (
        var j = debut;
        !j.isAfter(fin);
        j = DateTime(j.year, j.month, j.day + 1)
      )
        j,
    ];
    final plan = <RepasPropose>[];
    final compte = List.filled(restes.length, 0);
    String? precedent;
    for (final (jour, moment) in repas.libres(jours)) {
      if (jour == debut && moment == MomentRepas.midi) {
        continue; // la séance occupe la journée
      }
      // Le premier plat encore disponible, autre que le précédent si
      // possible.
      int? choix;
      for (var i = 0; i < restes.length; i++) {
        final r = restes[i];
        if (compte[i] >= r.n ||
            jour.isAfter(jourDe(r.p.aliment.datePeremption!))) {
          continue;
        }
        choix ??= i;
        if (r.p.recette.id != precedent) {
          choix = i;
          break;
        }
      }
      if (choix == null) {
        continue;
      }
      compte[choix]++;
      precedent = restes[choix].p.recette.id;
      plan.add((jour: jour, moment: moment, recette: restes[choix].p.recette));
    }
    return plan;
  }
}

/// Comment ranger un plat en fin de séance.
class PlatRange {
  const PlatRange({
    required this.recette,
    required this.boites,
    this.congelateur = false,
    this.lieuId,
  });

  final Recette recette;
  final int boites;
  final bool congelateur;

  /// Emplacement choisi (sinon : deviné d'après les noms des emplacements).
  final String? lieuId;
}
