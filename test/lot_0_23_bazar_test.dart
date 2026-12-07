import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_tiny_mess/app.dart';
import 'package:my_tiny_mess/data/depot.dart';
import 'package:my_tiny_mess/main.dart';
import 'package:my_tiny_mess/models/lieu.dart';
import 'package:my_tiny_mess/models/objet.dart';
import 'package:my_tiny_mess/state/bazar_controller.dart';
import 'package:my_tiny_mess/state/lieux_controller.dart';

void main() {
  test('objet : JSON, garantie et prêt', () {
    final o = Objet(
      id: 'o',
      nom: 'Perceuse',
      categorie: CategorieObjet.outils,
      quantite: 2,
      dateAchat: DateTime(2025, 1, 10),
      finGarantie: DateTime(2027, 1, 10),
      notes: 'Bosch',
    );
    final relu = Objet.fromJson(o.toJson());
    expect(relu.categorie, CategorieObjet.outils);
    expect(relu.quantite, 2);
    expect(relu.finGarantie, DateTime(2027, 1, 10));
    expect(
      Objet.fromJson({'id': 'x', 'categorie': '???'}).categorie,
      CategorieObjet.autre,
    );

    expect(o.sousGarantie(DateTime(2027, 1, 10)), isTrue);
    expect(o.sousGarantie(DateTime(2027, 1, 11)), isFalse);
    expect(o.garantieBientotFinie(DateTime(2026, 12, 20)), isTrue);
    expect(o.garantieBientotFinie(DateTime(2026, 6, 1)), isFalse);

    final prete = o.preter('Camille', le: DateTime(2026, 12, 1));
    expect(prete.estPrete, isTrue);
    expect(Objet.fromJson(prete.toJson()).pretA, 'Camille');
    expect(prete.rendre().estPrete, isFalse);
  });

  test('bazar : recherche, emplacements et garanties', () async {
    final depot = DepotMemoire();
    final lieux = LieuxController(depot);
    await lieux.charger();
    final garage = await lieux.creer('Garage', type: TypeLieu.bazar);
    final etabli = await lieux.creer(
      'Établi',
      type: TypeLieu.bazar,
      parentId: garage.id,
    );
    final bazar = BazarController(depot, lieux: lieux);
    await bazar.charger();
    final fin = DateTime.now().add(const Duration(days: 10));
    await bazar.enregistrer(
      Objet(
        id: 'p',
        nom: 'Perceuse',
        categorie: CategorieObjet.outils,
        lieuId: etabli.id,
        finGarantie: DateTime(fin.year, fin.month, fin.day),
      ),
    );
    await bazar.enregistrer(
      const Objet(id: 'm', nom: 'Monopoly', categorie: CategorieObjet.jeux),
    );
    expect(bazar.nombreDans(garage.id), 1);
    expect(bazar.emplacementDe(bazar.parId('p')!), 'Garage › Établi');
    expect(bazar.rechercher(texte: 'garage').single.id, 'p');
    expect(bazar.rechercher(categorie: CategorieObjet.jeux).single.id, 'm');
    expect(bazar.garantiesBientotFinies().single.id, 'p');

    await bazar.preter('m', 'Léa');
    expect(bazar.rechercher(seulementPretes: true).single.id, 'm');
    expect(bazar.rechercher(texte: 'lea').single.id, 'm');
    await bazar.rendre('m');
    expect(bazar.pretes, isEmpty);
    expect(clesSynchronisees, contains(BazarController.cle));
  });

  Future<void> lancer(WidgetTester tester, DepotMemoire depot) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MyTinyMessApp(
        depot: depot,
        chargerRecettesIntegrees: () async => [],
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

  testWidgets('mon bazar : ajouter un objet prêté, le retrouver', (
    tester,
  ) async {
    final depot = DepotMemoire();
    await lancer(tester, depot);
    expect(find.byKey(const Key('tuile-objets')), findsOneWidget);
    await toucher(tester, find.byKey(const Key('tuile-objets')));
    expect(find.textContaining('Rien dans le bazar'), findsOneWidget);

    await toucher(tester, find.text('Ajouter un objet'));
    await tester.enterText(
      find.byKey(const Key('champ-objet-nom')),
      'Raclette',
    );
    await tester.enterText(find.byKey(const Key('champ-objet-pret')), 'Léa');
    await toucher(tester, find.byKey(const Key('bouton-enregistrer')));

    expect(find.text('Raclette'), findsOneWidget);
    expect(find.text('Prêté à Léa'), findsOneWidget);
    expect(find.text('1 objet'), findsOneWidget);
    final enregistre = await depot.lire(BazarController.cle);
    expect(enregistre.single['pretA'], 'Léa');
    expect(enregistre.single['datePret'], isNotNull);

    // On le rend : plus de ligne « Prêté à ».
    await toucher(tester, find.text('Raclette'));
    await tester.enterText(find.byKey(const Key('champ-objet-pret')), '');
    await toucher(tester, find.byKey(const Key('bouton-enregistrer')));
    expect(find.text('Prêté à Léa'), findsNothing);
  });

  testWidgets('vue d\'ensemble : alerte de fin de garantie', (tester) async {
    final depot = DepotMemoire();
    final fin = DateTime.now().add(const Duration(days: 5));
    await depot.ecrire(BazarController.cle, [
      Objet(
        id: 'l',
        nom: 'Lave-linge',
        categorie: CategorieObjet.electromenager,
        finGarantie: DateTime(fin.year, fin.month, fin.day),
      ).toJson(),
    ]);
    await lancer(tester, depot);
    expect(find.byKey(const Key('alerte-garanties')), findsOneWidget);
    expect(find.text('1 garantie bientôt finie'), findsOneWidget);
    await toucher(tester, find.byKey(const Key('alerte-garanties')));
    expect(find.byKey(const Key('garantie-l')), findsOneWidget);
  });
}
