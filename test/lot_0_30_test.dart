import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_tiny_mess/app.dart';
import 'package:my_tiny_mess/data/depot.dart';
import 'package:my_tiny_mess/models/agenda.dart';
import 'package:my_tiny_mess/models/aliment.dart';
import 'package:my_tiny_mess/models/recette.dart';
import 'package:my_tiny_mess/models/seance_cuisine.dart';
import 'package:my_tiny_mess/screens/repas/batch_cooking_screen.dart';
import 'package:my_tiny_mess/state/agenda_controller.dart';
import 'package:my_tiny_mess/state/categories_controller.dart';
import 'package:my_tiny_mess/state/collection_controller.dart';
import 'package:my_tiny_mess/state/cuisine.dart';
import 'package:my_tiny_mess/state/frigo_controller.dart';
import 'package:my_tiny_mess/state/recettes_controller.dart';
import 'package:my_tiny_mess/state/seances_controller.dart';
import 'package:my_tiny_mess/widgets/icones_aliments.dart';

const _curry = Recette(
  id: 'curry',
  nom: 'Curry de légumes',
  source: SourceRecette.integree,
  personnes: 4,
  ingredients: [
    Ingredient(nom: 'oignons', quantite: '2'),
    Ingredient(nom: 'riz', quantite: '300 g'),
    Ingredient(nom: 'sel', placard: true),
  ],
  etapes: '1. Émincer les oignons\n2) Cuire le riz',
);

const _bolo = Recette(
  id: 'bolo',
  nom: 'Bolognaise',
  source: SourceRecette.integree,
  ingredients: [
    Ingredient(nom: 'Oignons', quantite: '1'),
    Ingredient(nom: 'bœuf haché', quantite: '500 g'),
  ],
);

/// Cuisine complète en mémoire, frigo avec du riz.
Future<Cuisine> _cuisine(DepotMemoire depot) async {
  await depot.ecrire(FrigoController.cle, [
    {'id': 'riz', 'nom': 'Riz', 'quantite': 1},
  ]);
  final c = Cuisine(
    recettes: RecettesController(
      depot,
      chargerIntegrees: () async => const [_curry, _bolo],
    ),
    frigo: FrigoController(depot),
    courses: CoursesController(depot),
    repas: RepasController(depot),
    evenements: EvenementsController(depot),
    seances: SeancesController(depot),
  );
  await Future.wait([
    c.recettes.charger(),
    c.frigo.charger(),
    c.courses.charger(),
    c.repas.charger(),
    c.evenements.charger(),
    c.seances!.charger(),
  ]);
  return c;
}

final _lundi = DateTime(2026, 12, 21);

SeanceCuisine _seance() => SeanceCuisine(
  id: 's1',
  date: _lundi,
  plats: const [
    PlatSeance(recetteId: 'curry', fois: 2),
    PlatSeance(recetteId: 'bolo'),
  ],
);

void main() {
  test('additionner des quantités', () {
    expect(additionnerQuantites(['200 g', '300 g']), '500 g');
    expect(additionnerQuantites(['2', '3']), '5');
    expect(additionnerQuantites(['0,5 l', '1 l']), '1,5 l');
    expect(additionnerQuantites(['2', '200 g']), '2 + 200 g');
    expect(additionnerQuantites(['1 boîte', '1 boîte']), '2 boîtes');
    expect(additionnerQuantites(['1 boîte', '2 boîtes']), '3 boîtes');
    expect(additionnerQuantites(['1 kg', '2 kg']), '3 kg');
    expect(additionnerQuantites(['quelques', null]), 'quelques');
    expect(additionnerQuantites([null, ' ']), isNull);
  });

  test('nom accordé à un simple nombre', () {
    expect(nomAccorde('oignon', '2'), 'oignons');
    expect(nomAccorde('pomme de terre', '3'), 'pommes de terre');
    expect(nomAccorde('oignon', '1'), 'oignon');
    expect(nomAccorde('farine', '200 g'), 'farine');
  });

  test('étapes sans leur numéro', () {
    expect(etapesDe(_curry), ['Émincer les oignons', 'Cuire le riz']);
  });

  test('catégorie Plats préparés : par défaut, avec son icône', () {
    expect(CategorieAliment.parDefaut, contains('Plats préparés'));
    expect(CategorieAliment.ajouts, contains('Plats préparés'));
    expect(
      iconeCategorie(SeanceCuisine.categoriePlats),
      Icons.takeout_dining_outlined,
    );
  });

  test('séance : courses réunies, préparations communes, agenda', () async {
    final depot = DepotMemoire();
    final c = await _cuisine(depot);
    final s = _seance();
    // Riz au frigo, sel au placard : seuls oignons et bœuf sont à acheter,
    // les oignons des deux recettes réunis (2 × 2 + 1).
    final achats = c.aAcheterPourSeance(s);
    expect(
      {for (final a in achats) a.nom: a.quantite},
      {'oignons': '5', 'bœuf haché': '500 g'},
    );
    expect(achats.first.recettes, ['Curry de légumes', 'Bolognaise']);
    final communs = c.preparationsCommunes(s);
    expect(communs.single.libelle, '5 oignons');
    // « oignon » et « oignons » : le même ingrédient.
    expect(
      reunirIngredients([
        (
          recette: _curry,
          ingredient: const Ingredient(nom: 'oignon', quantite: '1'),
        ),
        (
          recette: _bolo,
          ingredient: const Ingredient(nom: 'Oignons', quantite: '2'),
        ),
      ], normaliser).single.libelle,
      '3 Oignons',
    );
    // Déjà sur la liste : plus proposé.
    await c.courses.ajouter('Oignons');
    expect(c.aAcheterPourSeance(s).map((a) => a.nom), ['bœuf haché']);

    await c.enregistrerSeance(s);
    final e = c.evenements.parId(s.idEvenement)!;
    expect(e.titre, 'Batch cooking');
    expect(e.type, TypeEvenement.activite);
    expect(e.date, _lundi);
    expect(e.notes, 'Curry de légumes, Bolognaise');
    expect(c.seances!.prochaine(DateTime(2026, 12, 18))!.id, 's1');
    expect(c.seances!.prochaine(DateTime(2026, 12, 10)), isNull);
    await c.supprimerSeance(s);
    expect(c.seances!.elements, isEmpty);
    expect(c.evenements.parId(s.idEvenement), isNull);
  });

  test('fin de séance : plats rangés puis répartis dans le menu', () async {
    final depot = DepotMemoire();
    final c = await _cuisine(depot);
    final s = _seance();
    await c.enregistrerSeance(s);
    final ranges = await c.rangerSeance(s, const [
      PlatRange(recette: _curry, boites: 2),
      PlatRange(recette: _bolo, boites: 3, congelateur: true),
    ]);
    expect(c.seances!.elements, isEmpty);
    final curry = c.frigo.elements.firstWhere((a) => a.nom == _curry.nom);
    expect(curry.categorie, 'Plats préparés');
    expect(curry.quantiteLisible, '2 boîtes');
    expect(curry.datePeremption, DateTime(2026, 12, 24));
    final bolo = c.frigo.elements.firstWhere((a) => a.nom == _bolo.nom);
    expect(bolo.datePeremption, DateTime(2027, 3, 21));
    expect(c.recettes.suivi('curry').fois, 1);

    // Mardi midi déjà pris : le curry va lundi soir et mardi soir.
    await c.repas.prevoir(
      DateTime(2026, 12, 22),
      MomentRepas.midi,
      libelle: 'Restaurant',
    );
    final plan = c.repartirPlats([
      for (final r in ranges)
        if (r.recette.id == 'curry') r,
    ], _lundi);
    expect(
      [for (final p in plan) (p.jour.day, p.moment)],
      [(21, MomentRepas.soir), (22, MomentRepas.soir)],
    );
  });

  test('répartition : deux plats alternés, jusqu\'à la date limite', () async {
    final c = await _cuisine(DepotMemoire());
    Aliment boites(String id, int n) => Aliment(
      id: id,
      nom: id,
      quantite: n,
      datePeremption: DateTime(2026, 12, 23),
    );
    final plan = c.repartirPlats([
      (aliment: boites('a', 3), recette: _curry),
      (aliment: boites('b', 3), recette: _bolo),
    ], _lundi);
    expect(
      [for (final p in plan) p.recette.id],
      [
        'curry', // lundi soir
        'bolo', // mardi midi
        'curry',
        'bolo', // mercredi midi
        'curry',
      ],
    );
  });

  group('écrans', () {
    Future<DepotMemoire> lancer(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final depot = DepotMemoire();
      await depot.ecrire(CoursesController.cle, [
        {'id': 'p', 'nom': 'Pommes'},
      ]);
      await tester.pumpWidget(
        MyTinyMessApp(
          depot: depot,
          chargerRecettesIntegrees: () async => const [_curry, _bolo],
          partager: (_, _) async => true,
        ),
      );
      await tester.pumpAndSettle();
      return depot;
    }

    Future<void> toucher(WidgetTester tester, Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    testWidgets('vue d\'ensemble : accès direct à la liste de courses', (
      tester,
    ) async {
      await lancer(tester);
      final bouton = find.byKey(const Key('acces-courses'));
      expect(
        find.descendant(of: bouton, matching: find.text('1')),
        findsOneWidget,
      );
      await toucher(tester, bouton);
      expect(find.text('Pommes'), findsOneWidget);
    });

    testWidgets('batch cooking : de la séance aux plats rangés', (
      tester,
    ) async {
      final depot = await lancer(tester);
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      await toucher(tester, find.byKey(const Key('menu-recettes')));
      await toucher(tester, find.byKey(const Key('ouvrir-batch-cooking')));
      expect(find.byKey(const Key('aucune-seance')), findsOneWidget);

      await toucher(tester, find.byKey(const Key('nouvelle-seance')));
      for (final id in ['curry', 'bolo']) {
        await toucher(tester, find.byKey(const Key('ajouter-recette-seance')));
        await toucher(tester, find.byKey(Key('choix-recette-$id')));
      }
      await toucher(tester, find.byKey(const Key('plus-curry')));
      expect(find.text('× 2'), findsOneWidget);
      expect(find.byKey(const Key('preparations-communes')), findsOneWidget);
      // Enregistrée, avec son rappel dans l'agenda.
      expect(await depot.lire(SeancesController.cle), hasLength(1));
      expect(
        (await depot.lire(EvenementsController.cle)).single['titre'],
        'Batch cooking',
      );

      await toucher(tester, find.byKey(const Key('seance-vers-courses')));
      final noms = [
        for (final a in await depot.lire(CoursesController.cle)) a['nom'],
      ];
      expect(noms, containsAll(['Pommes', 'oignons', 'bœuf haché']));

      await toucher(tester, find.byKey(const Key('terminer-seance')));
      expect(find.text('2 boîtes'), findsOneWidget);
      await toucher(tester, find.byKey(const Key('congeler-bolo')));
      await toucher(tester, find.byKey(const Key('ranger-plats')));
      // Les boîtes de curry proposées dans le menu.
      expect(find.text('Répartir dans le menu'), findsOneWidget);
      expect(find.byKey(const Key('rien-a-acheter')), findsNothing);
      await toucher(tester, find.byKey(const Key('valider-menu')));
      expect(find.textContaining('3 boîtes rangées'), findsOneWidget);
      expect(find.textContaining('2 repas prévus'), findsOneWidget);

      final aliments = [
        for (final a in await depot.lire(FrigoController.cle))
          if (a['categorie'] == 'Plats préparés') a['nom'],
      ];
      expect(aliments, ['Curry de légumes', 'Bolognaise']);
      expect(await depot.lire(SeancesController.cle), isEmpty);
      expect(await depot.lire(RepasController.cle), hasLength(2));
    });
  });
}
