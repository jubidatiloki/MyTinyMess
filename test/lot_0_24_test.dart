import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_tiny_mess/app.dart';
import 'package:my_tiny_mess/data/depot.dart';
import 'package:my_tiny_mess/main.dart';
import 'package:my_tiny_mess/models/agenda.dart';
import 'package:my_tiny_mess/models/aliment.dart';
import 'package:my_tiny_mess/models/bouteille.dart';
import 'package:my_tiny_mess/models/recette.dart';
import 'package:my_tiny_mess/state/agenda_controller.dart';
import 'package:my_tiny_mess/state/cave_controller.dart';
import 'package:my_tiny_mess/state/frigo_controller.dart';
import 'package:my_tiny_mess/widgets/communs.dart';

const _boeuf = Recette(
  id: 'boeuf',
  nom: 'Bœuf bourguignon',
  ingredients: [
    Ingredient(nom: 'bœuf', quantite: '1 kg'),
    Ingredient(nom: 'champignons', quantite: '250 g'),
  ],
);

const _cocktail = Recette(
  id: 'cocktail',
  nom: 'Cocktail',
  styles: {StyleRecette.boisson},
);

void main() {
  test('dégustation : note, commentaire et vins bus', () async {
    final cave = CaveController(DepotMemoire());
    await cave.charger();
    await cave.enregistrer(
      const Bouteille(
        id: 'b',
        nom: 'Chinon',
      ).ajouter(3, le: DateTime(2026, 1, 1)),
    );
    await cave.retirerBouteilles('b', 1);
    expect(cave.vinsBus, hasLength(1));
    final vin = cave.vinsBus.single;
    await cave.noterDegustation(
      'b',
      vin.index,
      note: 4,
      commentaire: 'Avec le gigot',
    );
    final relu = Bouteille.fromJson(cave.parId('b')!.toJson());
    expect(relu.mouvements[vin.index].note, 4);
    expect(relu.mouvements[vin.index].commentaire, 'Avec le gigot');
    expect(relu.quantite, 2);
    expect(etoiles(4), '★★★★☆');
  });

  test('accords mets-vins : mots sans accents ni pluriel', () async {
    expect(singulier('Bœufs Fromages'), 'boeuf fromage');
    final cave = CaveController(DepotMemoire());
    await cave.charger();
    await cave.enregistrer(
      const Bouteille(
        id: 'a',
        nom: 'Pommard',
        quantite: 1,
        accords: 'Bœuf, gibier',
      ),
    );
    await cave.enregistrer(
      const Bouteille(id: 'b', nom: 'Chablis', quantite: 1, accords: 'huîtres'),
    );
    await cave.enregistrer(
      const Bouteille(id: 'c', nom: 'Vide', accords: 'bœuf'),
    );
    expect(cave.accordsPour(_boeuf).map((b) => b.id), ['a']);
    expect(
      Bouteille.fromJson(cave.parId('a')!.toJson()).accords,
      'Bœuf, gibier',
    );
  });

  test('produits habituels : manquants et ajout aux courses', () async {
    final depot = DepotMemoire();
    final habituels = HabituelsController(depot);
    final courses = CoursesController(depot);
    final frigo = FrigoController(depot);
    await Future.wait([
      habituels.charger(),
      courses.charger(),
      frigo.charger(),
    ]);
    expect(await habituels.ajouter('Lait'), isTrue);
    expect(await habituels.ajouter('lait'), isFalse);
    await habituels.ajouter('Pain');
    await habituels.ajouter('Beurre');
    await courses.ajouter('Pain');
    await frigo.enregistrer(const Aliment(id: 'b', nom: 'Beurre', quantite: 1));
    expect(habituels.manquants(courses, frigo).map((p) => p.nom), ['Lait']);
    expect(await habituels.ajouterManquants(courses, frigo), 1);
    expect(courses.contient('Lait'), isTrue);
    expect(clesSynchronisees, contains(HabituelsController.cle));
  });

  test('menu de la semaine : repas libres remplis sans répétition', () async {
    final repas = RepasController(DepotMemoire());
    await repas.charger();
    final lundi = DateTime(2026, 12, 7);
    final jours = [lundi, DateTime(2026, 12, 8)];
    await repas.prevoir(lundi, MomentRepas.midi, recette: _boeuf);
    expect(repas.libres(jours), hasLength(3));
    final n = await repas.proposerMenu(jours, const [
      _boeuf,
      Recette(id: 'q', nom: 'Quiche'),
      Recette(id: 's', nom: 'Soupe'),
    ]);
    // Le bœuf est déjà prévu : seules la quiche et la soupe sont placées.
    expect(n, 2);
    expect(repas.du(lundi, MomentRepas.soir)!.recetteId, 'q');
    expect(repas.libres(jours), hasLength(1));
  });

  Future<void> lancer(WidgetTester tester, DepotMemoire depot) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MyTinyMessApp(
        depot: depot,
        chargerRecettesIntegrees: () async => [_boeuf, _cocktail],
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

  testWidgets('cave : noter une bouteille bue', (tester) async {
    final depot = DepotMemoire();
    await depot.ecrire(CaveController.cle, [
      const Bouteille(id: 'b', nom: 'Chinon')
          .ajouter(2, le: DateTime(2026, 1, 1))
          .retirer(1, le: DateTime(2026, 2, 1))
          .toJson(),
    ]);
    await lancer(tester, depot);
    await ouvrirMenu(tester, 'cave');
    await toucher(tester, find.byKey(const Key('vins-bus')));
    expect(find.textContaining('Pas encore notée'), findsOneWidget);
    await toucher(tester, find.byKey(const Key('vin-bu-b-1')));
    await toucher(tester, find.byKey(const Key('etoile-5')));
    await tester.enterText(
      find.byKey(const Key('champ-degustation')),
      'Superbe',
    );
    await toucher(tester, find.byKey(const Key('valider-degustation')));
    expect(find.textContaining('★★★★★'), findsOneWidget);
    expect(find.textContaining('Superbe'), findsOneWidget);
  });

  testWidgets('recette : le vin qui va avec', (tester) async {
    final depot = DepotMemoire();
    await depot.ecrire(CaveController.cle, [
      const Bouteille(
        id: 'p',
        nom: 'Pommard',
        quantite: 2,
        accords: 'bœuf',
      ).toJson(),
    ]);
    await lancer(tester, depot);
    await ouvrirMenu(tester, 'recettes');
    await toucher(tester, find.text('Carnet'));
    await toucher(tester, find.byKey(const Key('recette-boeuf')));
    expect(find.text('Quel vin ?'), findsOneWidget);
    expect(find.byKey(const Key('accord-p')), findsOneWidget);
  });

  testWidgets('courses : produits habituels', (tester) async {
    final depot = DepotMemoire();
    await lancer(tester, depot);
    await ouvrirMenu(tester, 'courses');
    await toucher(tester, find.byKey(const Key('produits-habituels')));
    await tester.enterText(find.byKey(const Key('champ-habituel')), 'Lait');
    await toucher(tester, find.byKey(const Key('ajouter-habituel')));
    expect(find.text('À racheter'), findsOneWidget);
    await toucher(tester, find.byKey(const Key('habituels-manquants')));
    await toucher(tester, find.text('OK'));
    expect(find.text('Dans la liste de courses'), findsOneWidget);
    expect((await depot.lire(CoursesController.cle)).single['nom'], 'Lait');
  });

  testWidgets('agenda : proposer le menu de la semaine', (tester) async {
    final depot = DepotMemoire();
    await lancer(tester, depot);
    await ouvrirMenu(tester, 'agenda');
    await toucher(tester, find.byKey(const Key('proposer-menu')));
    expect(find.text('Menu de la semaine'), findsOneWidget);
    await toucher(tester, find.byKey(const Key('valider-menu')));
    // Une seule recette de plat (le cocktail est une boisson).
    expect(find.textContaining('1 repas prévu'), findsOneWidget);
    await toucher(tester, find.text('OK'));
    final prevus = await depot.lire(RepasController.cle);
    expect(prevus.single['recetteId'], 'boeuf');
  });
}
