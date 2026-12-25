import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../data/photos.dart';
import '../data/recherche_recettes.dart';
import '../models/agenda.dart';
import '../models/aliment.dart';
import '../models/courses_faites.dart';
import '../models/lieu.dart';
import '../models/objet.dart';
import '../models/recette.dart';
import '../models/seance_cuisine.dart';
import 'agenda_controller.dart';
import 'bazar_controller.dart';
import 'cave_controller.dart';
import 'collection_controller.dart';
import 'frigo_controller.dart';
import 'historique_courses_controller.dart';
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
    this.bazar,
    this.historique,
    this.choisirPhoto = choisirPhotoAppareil,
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

  /// Objets de la maison : les objets achetés y sont rangés.
  final BazarController? bazar;

  /// Dernières courses rangées.
  final HistoriqueCoursesController? historique;

  /// Photo d'une recette : galerie ou appareil photo.
  final ChoisirPhoto choisirPhoto;

  /// Recettes à proposer pour le menu d'une semaine : celles réalisables
  /// avec le frigo d'abord, les favorites en tête, puis le reste du carnet
  /// (sans boissons ni apéritifs), et seulement celles qui respectent les
  /// contraintes alimentaires. Celles prévues la semaine d'avant passent en
  /// dernier, pour varier.
  List<Recette> candidatsMenu(DateTime lundi) {
    final avant = {
      for (final r in repas.entre(lundi.subtract(const Duration(days: 7)), 7))
        ?r.recetteId,
    };
    bool plat(Recette r) =>
        recettes.convient(r) &&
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
    ?bazar,
    ?historique,
  ]);

  /// Range les articles cochés (achetés) : les aliments dans le frigo, les
  /// objets dans le bazar. Un de plus s'il y est déjà (même nom), sinon une
  /// nouvelle fiche. Le tout est noté dans l'historique des courses et
  /// renvoyé.
  Future<List<AchatRange>> rangerAchats() async {
    final ranges = <AchatRange>[];
    for (final article in courses.elements.where((a) => a.coche).toList()) {
      if (article.objet && bazar != null) {
        ranges.add(await _rangerObjet(article, bazar!));
      } else {
        ranges.add(await _rangerAliment(article));
      }
      await courses.supprimer(article.id);
    }
    await historique?.retenir(ranges);
    return ranges;
  }

  /// Nom d'un objet du bazar, qui n'est pas aussi un aliment du frigo.
  bool estObjetConnu(String nom) =>
      (bazar?.elements.any((o) => _memeNom(o.nom, nom)) ?? false) &&
      !frigo.elements.any((a) => _memeNom(a.nom, nom));

  static bool _memeNom(String a, String b) =>
      normaliser(a.trim()) == normaliser(b.trim());

  Future<AchatRange> _rangerAliment(ArticleCourses article) async {
    final existant = frigo.elements
        .where((a) => _memeNom(a.nom, article.nom))
        .firstOrNull;
    final Aliment aliment;
    if (existant != null) {
      await frigo.ajouterUn(existant.id);
      aliment = existant;
    } else {
      aliment = Aliment(
        id: const Uuid().v4(),
        nom: article.nom,
        contenance: article.quantite,
        dateAjout: frigo.aujourdhui,
        lieuId: frigo.lieux?.seulLieu(TypeLieu.frigo),
      );
      await frigo.enregistrer(aliment);
    }
    return AchatRange(
      nom: article.nom,
      elementId: aliment.id,
      quantite: article.quantite,
      nouveau: existant == null,
      lieu: frigo.emplacementDe(aliment),
    );
  }

  Future<AchatRange> _rangerObjet(
    ArticleCourses article,
    BazarController bazar,
  ) async {
    final existant = bazar.elements
        .where((o) => _memeNom(o.nom, article.nom))
        .firstOrNull;
    // « 4 » : quatre objets ; « 3 m », « 2 lots » : un objet, précision
    // gardée dans les notes.
    final q = article.quantite?.trim();
    final nombre = int.tryParse(q ?? '');
    final n = nombre == null || nombre < 1 ? 1 : nombre;
    final Objet objet;
    if (existant != null) {
      objet = existant.avecQuantite(existant.quantite + n);
    } else {
      objet = Objet(
        id: const Uuid().v4(),
        nom: article.nom,
        quantite: n,
        dateAchat: frigo.aujourdhui,
        lieuId: bazar.lieux?.seulLieu(TypeLieu.bazar),
        notes: q == null || q.isEmpty || nombre != null ? '' : 'Quantité : $q',
      );
    }
    await bazar.enregistrer(objet);
    return AchatRange(
      nom: article.nom,
      elementId: objet.id,
      quantite: q,
      objet: true,
      nouveau: existant == null,
      lieu: bazar.emplacementDe(objet),
    );
  }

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
        rappels: existant?.rappels,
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
