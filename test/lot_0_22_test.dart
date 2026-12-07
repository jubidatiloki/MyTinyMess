import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_tiny_mess/app.dart';
import 'package:my_tiny_mess/data/depot.dart';
import 'package:my_tiny_mess/models/agenda.dart';
import 'package:my_tiny_mess/models/aliment.dart';
import 'package:my_tiny_mess/models/bouteille.dart';
import 'package:my_tiny_mess/models/recette.dart';
import 'package:my_tiny_mess/screens/courses/courses_screen.dart';
import 'package:my_tiny_mess/state/agenda_controller.dart';
import 'package:my_tiny_mess/state/cave_controller.dart';
import 'package:my_tiny_mess/state/frigo_controller.dart';
import 'package:my_tiny_mess/state/recettes_controller.dart';

const _quiche = Recette(
  id: 'quiche',
  nom: 'Quiche',
  personnes: 4,
  ingredients: [
    Ingredient(nom: 'farine', quantite: '200 g'),
    Ingredient(nom: 'lait', quantite: '1/2 l'),
    Ingredient(nom: 'œuf', quantite: '3'),
    Ingredient(nom: 'sel', quantite: 'une pincée', placard: true),
    Ingredient(nom: 'muscade', quantite: 'quelques râpures'),
  ],
);

void main() {
  test('quantités adaptées au nombre de personnes', () {
    expect(quantiteAjustee('200 g', 1.5), '300 g');
    expect(quantiteAjustee('1/2 l', 2), '1 l');
    expect(quantiteAjustee('3', 0.5), '1,5');
    expect(quantiteAjustee('1,5 kg', 2), '3 kg');
    expect(quantiteAjustee('une pincée', 2), '2 pincée');
    expect(quantiteAjustee('quelques râpures', 2), 'quelques râpures');
    expect(quantiteAjustee('200 g', 1), '200 g');
    expect(quantiteAjustee(null, 2), isNull);
  });

  test('recettes : favoris d\'abord, réalisées, enregistrés', () async {
    final depot = DepotMemoire();
    final c = RecettesController(
      depot,
      chargerIntegrees: () async => [
        _quiche,
        const Recette(id: 'tarte', nom: 'Tarte'),
      ],
    );
    await c.charger();
    expect(c.rechercher().map((r) => r.id), ['quiche', 'tarte']);
    await c.basculerFavori('tarte');
    expect(c.rechercher().map((r) => r.id), ['tarte', 'quiche']);
    await c.marquerFaite('quiche', DateTime(2026, 12, 7));
    await c.marquerFaite('quiche', DateTime(2026, 12, 8));
    final relu = RecettesController(
      depot,
      chargerIntegrees: () async => [_quiche],
    );
    await relu.charger();
    expect(relu.estFavorite('tarte'), isTrue);
    expect(relu.suivi('quiche').fois, 2);
    expect(relu.suivi('quiche').derniere, DateTime(2026, 12, 8));
    await relu.basculerFavori('tarte');
    expect(await depot.lire(RecettesController.cleSuivi), hasLength(1));
  });

  test('courses : articles rangés par rayon, « Divers » en dernier', () {
    final articles = [
      const ArticleCourses(id: '1', nom: 'Piles'),
      const ArticleCourses(id: '2', nom: 'Comté'),
      const ArticleCourses(id: '3', nom: 'lait'),
      const ArticleCourses(id: '4', nom: 'Emmental'),
    ];
    final categories = {'comte': 'Fromages', 'emmental': 'Fromages'};
    final r = rayons(
      articles,
      (n) =>
          categories[n.toLowerCase().replaceAll('é', 'e')] ??
          (n == 'lait' ? 'Crèmerie' : null),
    );
    expect(r.keys, ['Crèmerie', 'Fromages', rayonDivers]);
    expect(r['Fromages']!.map((a) => a.id), ['2', '4']);
  });

  test('frigo : catégorie d\'un aliment par son nom', () async {
    final depot = DepotMemoire();
    await depot.ecrire(FrigoController.cle, [
      const Aliment(id: 'a', nom: 'Comté', categorie: 'Fromages').toJson(),
    ]);
    final f = FrigoController(depot);
    await f.charger();
    expect(f.categorieDe(' comte '), 'Fromages');
    expect(f.categorieDe('Pain'), isNull);
  });

  test('cave : vins à boire en priorité', () async {
    final depot = DepotMemoire();
    await depot.ecrire(CaveController.cle, [
      const Bouteille(
        id: 'a',
        nom: 'A',
        quantite: 1,
        aBoireAvant: 2027,
      ).toJson(),
      const Bouteille(
        id: 'b',
        nom: 'B',
        quantite: 1,
        aBoireAvant: 2025,
      ).toJson(),
      const Bouteille(
        id: 'c',
        nom: 'C',
        quantite: 1,
        aBoireAvant: 2030,
      ).toJson(),
      const Bouteille(
        id: 'd',
        nom: 'D',
        quantite: 0,
        aBoireAvant: 2025,
      ).toJson(),
      const Bouteille(id: 'e', nom: 'E', quantite: 2).toJson(),
    ]);
    final c = CaveController(depot);
    await c.charger();
    expect(c.aBoireEnPriorite(DateTime(2026, 6, 1)).map((b) => b.id), [
      'b',
      'a',
    ]);
  });

  Future<void> lancer(WidgetTester tester, DepotMemoire depot) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MyTinyMessApp(
        depot: depot,
        chargerRecettesIntegrees: () async => [_quiche],
        partager: (_, _) async => true,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> toucher(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Future<void> ouvrirMenu(WidgetTester tester, String section) async {
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    final rubrique = find.byKey(Key('menu-$section'));
    await tester.scrollUntilVisible(
      rubrique,
      100,
      scrollable: find
          .descendant(
            of: find.byType(Drawer),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await toucher(tester, rubrique);
  }

  testWidgets('courses : titres de rayon', (tester) async {
    final depot = DepotMemoire();
    await depot.ecrire(FrigoController.cle, [
      const Aliment(id: 'a', nom: 'Comté', categorie: 'Fromages').toJson(),
    ]);
    await depot.ecrire(CoursesController.cle, [
      const ArticleCourses(id: '1', nom: 'Comté').toJson(),
      const ArticleCourses(id: '2', nom: 'Piles').toJson(),
    ]);
    await lancer(tester, depot);
    await ouvrirMenu(tester, 'courses');
    expect(find.byKey(const Key('rayon-Fromages')), findsOneWidget);
    expect(find.byKey(const Key('rayon-$rayonDivers')), findsOneWidget);
  });

  testWidgets('cave : alerte, filtre « À boire »', (tester) async {
    final depot = DepotMemoire();
    final annee = DateTime.now().year;
    await depot.ecrire(CaveController.cle, [
      Bouteille(
        id: 'a',
        nom: 'Chinon',
        quantite: 1,
        aBoireAvant: annee,
      ).toJson(),
      const Bouteille(id: 'b', nom: 'Morgon', quantite: 1).toJson(),
    ]);
    await lancer(tester, depot);
    expect(find.text('1 vin à boire en priorité'), findsOneWidget);
    await toucher(tester, find.byKey(const Key('alerte-cave')));
    expect(find.byKey(const Key('a-boire-a')), findsOneWidget);
    await toucher(tester, find.byKey(const Key('filtre-a-boire')));
    expect(find.text('Chinon'), findsOneWidget);
    expect(find.text('Morgon'), findsNothing);
  });

  testWidgets('recette : personnes, favori, je l\'ai faite', (tester) async {
    final depot = DepotMemoire();
    await lancer(tester, depot);
    await ouvrirMenu(tester, 'recettes');
    await toucher(tester, find.text('Carnet'));
    await toucher(tester, find.byKey(const Key('recette-quiche')));
    expect(find.text('Pour 4 personnes'), findsOneWidget);
    expect(find.text('200 g farine'), findsOneWidget);
    await toucher(tester, find.byTooltip('Une personne de plus'));
    await toucher(tester, find.byTooltip('Une personne de plus'));
    expect(find.text('Pour 6 personnes'), findsOneWidget);
    expect(find.text('300 g farine'), findsOneWidget);
    expect(find.text('4,5 œuf'), findsOneWidget);

    await toucher(tester, find.byKey(const Key('favori-recette')));
    await toucher(tester, find.byKey(const Key('recette-je-l-ai-faite')));
    await toucher(tester, find.text('OK'));
    expect(find.byKey(const Key('recette-faite')), findsOneWidget);
    final suivi = await depot.lire(RecettesController.cleSuivi);
    expect(suivi.single['favori'], isTrue);
    expect(suivi.single['fois'], 1);
  });
}
