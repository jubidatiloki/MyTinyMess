import 'package:flutter/foundation.dart';

import '../data/recherche_recettes.dart';
import '../models/recette.dart';
import 'agenda_controller.dart';
import 'cave_controller.dart';
import 'collection_controller.dart';
import 'frigo_controller.dart';
import 'recettes_controller.dart';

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
  ]);
}
