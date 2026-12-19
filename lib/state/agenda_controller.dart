import 'package:uuid/uuid.dart';

import '../data/depot.dart';
import '../models/agenda.dart';
import '../models/aliment.dart';
import '../models/recette.dart';
import 'collection_controller.dart';
import 'frigo_controller.dart';

/// Événements de l'agenda (clé `evenements`).
class EvenementsController extends CollectionController<Evenement> {
  EvenementsController(Depot depot) : super(depot, cle);

  static const cle = 'evenements';

  @override
  Evenement depuisJson(Map<String, dynamic> json) => Evenement.fromJson(json);
  @override
  Map<String, dynamic> versJson(Evenement element) => element.toJson();
  @override
  String idDe(Evenement element) => element.id;

  /// Événements d'un jour, triés par heure (journée entière d'abord).
  List<Evenement> du(DateTime jour) {
    final j = jourDe(jour);
    return elements.where((e) => e.tombeLe(j)).toList()
      ..sort((a, b) => (a.heure ?? '').compareTo(b.heure ?? ''));
  }

  /// Choses à faire sans date : pas faites d'abord, puis par titre.
  List<Evenement> get sansDate =>
      elements.where((e) => e.sansDate).toList()..sort((a, b) {
        if (a.fait != b.fait) {
          return a.fait ? 1 : -1;
        }
        return a.titre.toLowerCase().compareTo(b.titre.toLowerCase());
      });

  /// Coche ou décoche une chose à faire ([jour] : l'occurrence d'une chose
  /// à faire répétée).
  Future<void> basculerFait(String id, [DateTime? jour]) async {
    final e = parId(id);
    if (e != null) {
      await enregistrer(e.avecFait(!e.faitLe(jour), jour));
    }
  }
}

/// Repas prévus (clé `repas`) : un par jour et par moment.
class RepasController extends CollectionController<RepasPrevu> {
  RepasController(Depot depot) : super(depot, cle);

  static const cle = 'repas';

  @override
  RepasPrevu depuisJson(Map<String, dynamic> json) => RepasPrevu.fromJson(json);
  @override
  Map<String, dynamic> versJson(RepasPrevu element) => element.toJson();
  @override
  String idDe(RepasPrevu element) => element.id;

  RepasPrevu? du(DateTime jour, MomentRepas moment) {
    final j = jourDe(jour);
    for (final r in elements) {
      if (jourDe(r.date) == j && r.moment == moment) {
        return r;
      }
    }
    return null;
  }

  /// Prévoit une recette (ou un texte libre) ; remplace ce qui était prévu.
  Future<void> prevoir(
    DateTime jour,
    MomentRepas moment, {
    Recette? recette,
    String? libelle,
  }) async {
    final existant = du(jour, moment);
    await enregistrer(
      RepasPrevu(
        id: existant?.id ?? const Uuid().v4(),
        date: jourDe(jour),
        moment: moment,
        recetteId: recette?.id,
        libelle: recette?.nom ?? libelle,
      ),
    );
  }

  /// Repas libres (ni recette ni texte) de ces jours, midi et soir.
  List<(DateTime, MomentRepas)> libres(Iterable<DateTime> jours) => [
    for (final j in jours)
      for (final m in MomentRepas.values)
        if (du(j, m) == null) (jourDe(j), m),
  ];

  /// Remplit les repas libres de ces jours avec les [candidats], dans
  /// l'ordre et sans en prévoir deux fois la même (ni une recette déjà
  /// prévue ces jours-là). Renvoie le nombre de repas prévus.
  Future<int> proposerMenu(
    Iterable<DateTime> jours,
    Iterable<Recette> candidats,
  ) async {
    final plan = planifierMenu(jours, candidats);
    await prevoirMenu(plan);
    return plan.length;
  }

  /// Enregistre les repas d'un menu proposé.
  Future<void> prevoirMenu(Iterable<RepasPropose> plan) async {
    for (final p in plan) {
      await prevoir(p.jour, p.moment, recette: p.recette);
    }
  }

  /// Menu proposé pour les repas libres de ces jours, sans rien enregistrer
  /// (voir [proposerMenu]).
  List<RepasPropose> planifierMenu(
    Iterable<DateTime> jours,
    Iterable<Recette> candidats,
  ) {
    final dejaPrevues = {
      for (final j in jours)
        for (final m in MomentRepas.values) ?du(j, m)?.recetteId,
    };
    final restants = [
      for (final r in candidats)
        if (dejaPrevues.add(r.id)) r,
    ];
    final plan = <RepasPropose>[];
    for (final (jour, moment) in libres(jours)) {
      if (plan.length >= restants.length) {
        break;
      }
      plan.add((jour: jour, moment: moment, recette: restants[plan.length]));
    }
    return plan;
  }

  /// Repas prévus du jour [debut] (inclus) à [debut] + [jours] (exclu).
  List<RepasPrevu> entre(DateTime debut, int jours) {
    final d = jourDe(debut);
    final f = DateTime(d.year, d.month, d.day + jours);
    return elements
        .where((r) => !jourDe(r.date).isBefore(d) && jourDe(r.date).isBefore(f))
        .toList();
  }
}

/// Repas d'un menu proposé (pas encore enregistré).
typedef RepasPropose = ({DateTime jour, MomentRepas moment, Recette recette});

/// Liste de courses (clé `courses`).
class CoursesController extends CollectionController<ArticleCourses> {
  CoursesController(Depot depot, {DateTime Function()? maintenant})
    : _maintenant = maintenant ?? DateTime.now,
      super(depot, cle);

  static const cle = 'courses';
  final DateTime Function() _maintenant;

  @override
  ArticleCourses depuisJson(Map<String, dynamic> json) =>
      ArticleCourses.fromJson(json);
  @override
  Map<String, dynamic> versJson(ArticleCourses element) => element.toJson();
  @override
  String idDe(ArticleCourses element) => element.id;

  int get nombreAAcheter => elements.where((a) => !a.coche).length;

  /// Article pas encore acheté portant ce nom ?
  bool contient(String nom) => elements.any(
    (a) => !a.coche && normaliser(a.nom.trim()) == normaliser(nom.trim()),
  );

  /// Ajoute un article ; renvoie false s'il est déjà dans la liste.
  Future<bool> ajouter(String nom, {String? quantite, String? origine}) async {
    if (nom.trim().isEmpty || contient(nom)) {
      return false;
    }
    await enregistrer(
      ArticleCourses(
        id: const Uuid().v4(),
        nom: nom.trim(),
        quantite: quantite,
        origine: origine,
      ),
    );
    return true;
  }

  /// Ajoute des ingrédients (manquants d'une recette…) ; renvoie le nombre
  /// d'articles réellement ajoutés.
  Future<int> ajouterIngredients(
    Iterable<Ingredient> ingredients, {
    String? origine,
  }) async {
    var n = 0;
    for (final i in ingredients) {
      if (await ajouter(i.nom, quantite: i.quantite, origine: origine)) {
        n++;
      }
    }
    return n;
  }

  Future<void> basculer(String id) async {
    final a = parId(id);
    if (a != null) {
      await enregistrer(a.avecCoche(!a.coche));
    }
  }

  /// Change la quantité d'un article (vide : sans quantité).
  Future<void> changerQuantite(String id, String? quantite) async {
    final a = parId(id);
    if (a != null) {
      await enregistrer(a.avecQuantite(quantite));
    }
  }

  Future<void> supprimerCoches() async {
    for (final a in elements.where((a) => a.coche).toList()) {
      await supprimer(a.id);
    }
  }

  /// Range les articles cochés (achetés) dans le frigo : +1 si l'aliment y
  /// est déjà (même nom), sinon il est créé. Renvoie le nombre d'articles.
  Future<int> rangerDansFrigo(FrigoController frigo) async {
    final achetes = elements.where((a) => a.coche).toList();
    for (final article in achetes) {
      Aliment? existant;
      for (final al in frigo.elements) {
        if (normaliser(al.nom.trim()) == normaliser(article.nom.trim())) {
          existant = al;
          break;
        }
      }
      if (existant != null) {
        await frigo.ajouterUn(existant.id);
      } else {
        await frigo.enregistrer(
          Aliment(
            id: const Uuid().v4(),
            nom: article.nom,
            contenance: article.quantite,
            dateAjout: _maintenant(),
          ),
        );
      }
      await supprimer(article.id);
    }
    return achetes.length;
  }
}

/// Produits habituels (clé `habituels`).
class HabituelsController extends CollectionController<ProduitHabituel> {
  HabituelsController(Depot depot) : super(depot, cle);

  static const cle = 'habituels';

  @override
  ProduitHabituel depuisJson(Map<String, dynamic> json) =>
      ProduitHabituel.fromJson(json);
  @override
  Map<String, dynamic> versJson(ProduitHabituel element) => element.toJson();
  @override
  String idDe(ProduitHabituel element) => element.id;

  /// Par ordre alphabétique.
  List<ProduitHabituel> get tries =>
      [...elements]
        ..sort((a, b) => normaliser(a.nom).compareTo(normaliser(b.nom)));

  bool connu(String nom) =>
      elements.any((p) => normaliser(p.nom.trim()) == normaliser(nom.trim()));

  /// Ajoute un produit ; renvoie false s'il est déjà connu.
  Future<bool> ajouter(String nom, {String? quantite}) async {
    if (nom.trim().isEmpty || connu(nom)) {
      return false;
    }
    await enregistrer(
      ProduitHabituel(
        id: const Uuid().v4(),
        nom: nom.trim(),
        quantite: quantite,
      ),
    );
    return true;
  }

  /// Ni dans la liste de courses, ni en stock dans le frigo.
  List<ProduitHabituel> manquants(
    CoursesController courses,
    FrigoController frigo,
  ) => [
    for (final p in tries)
      if (!courses.contient(p.nom) && !enStock(p, frigo)) p,
  ];

  static bool enStock(ProduitHabituel p, FrigoController frigo) =>
      frigo.elements.any(
        (a) =>
            a.enStock && normaliser(a.nom.trim()) == normaliser(p.nom.trim()),
      );

  /// Ajoute aux courses les produits manquants ; renvoie leur nombre.
  Future<int> ajouterManquants(
    CoursesController courses,
    FrigoController frigo,
  ) async {
    var n = 0;
    for (final p in manquants(courses, frigo)) {
      if (await courses.ajouter(
        p.nom,
        quantite: p.quantite,
        origine: 'Habituel',
      )) {
        n++;
      }
    }
    return n;
  }
}
