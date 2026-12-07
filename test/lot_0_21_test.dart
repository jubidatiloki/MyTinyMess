import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_tiny_mess/app.dart';
import 'package:my_tiny_mess/data/depot.dart';
import 'package:my_tiny_mess/models/adresse.dart';
import 'package:my_tiny_mess/models/bouteille.dart';
import 'package:my_tiny_mess/state/annuaire_controller.dart';
import 'package:my_tiny_mess/state/cave_controller.dart';

void main() {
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

  testWidgets('cave : un vin à 0 se supprime définitivement', (tester) async {
    final depot = DepotMemoire();
    await depot.ecrire(CaveController.cle, [
      const Bouteille(id: 'v', nom: 'Chinon', quantite: 0).toJson(),
      const Bouteille(id: 'w', nom: 'Morgon', quantite: 2).toJson(),
    ]);
    await lancer(tester, depot);
    await toucher(tester, find.byKey(const Key('tuile-bouteilles')));
    // Une bouteille en stock n'a pas le bouton de suppression.
    expect(find.byKey(const Key('supprimer-w')), findsNothing);
    await toucher(tester, find.byKey(const Key('supprimer-v')));
    expect(find.textContaining('Supprimer définitivement'), findsWidgets);
    await toucher(tester, find.text('Confirmer'));
    final restantes = await depot.lire(CaveController.cle);
    expect(restantes.map((b) => b['id']), ['w']);
    expect(find.text('Chinon'), findsNothing);
  });

  testWidgets('annuaire : le compteur suit le filtre', (tester) async {
    final depot = DepotMemoire();
    await depot.ecrire(
      AnnuaireController.cle,
      [
        const Adresse(id: 'a', nom: 'Camille', type: TypeAdresse.personne),
        const Adresse(id: 'b', nom: 'Au bon pain', type: TypeAdresse.commerce),
        const Adresse(id: 'c', nom: 'Chez Léon', type: TypeAdresse.commerce),
      ].map((a) => a.toJson()).toList(),
    );
    await lancer(tester, depot);
    await toucher(tester, find.byKey(const Key('tuile-adresses')));
    expect(find.text('3 bonnes adresses'), findsOneWidget);
    final commerce = find.byKey(const Key('filtre-type-commerce'));
    await tester.scrollUntilVisible(
      commerce,
      120,
      scrollable: find
          .ancestor(of: find.text('Toutes'), matching: find.byType(Scrollable))
          .first,
    );
    await toucher(tester, commerce);
    expect(find.text('2 bonnes adresses sur 3'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'léon');
    await tester.pumpAndSettle();
    expect(find.text('1 bonne adresse sur 3'), findsOneWidget);
  });
}
