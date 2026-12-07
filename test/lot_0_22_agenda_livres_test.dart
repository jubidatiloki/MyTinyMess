import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_tiny_mess/app.dart';
import 'package:my_tiny_mess/data/depot.dart';
import 'package:my_tiny_mess/models/agenda.dart';
import 'package:my_tiny_mess/models/livre.dart';
import 'package:my_tiny_mess/state/agenda_controller.dart';
import 'package:my_tiny_mess/state/bibliotheque_controller.dart';
import 'package:my_tiny_mess/state/preferences_controller.dart';

void main() {
  test('répétitions : semaine, mois (31 → fin de mois), année', () {
    final hebdo = Evenement(
      id: 'h',
      titre: 'Piscine',
      date: DateTime(2026, 3, 2),
      repetition: Repetition.semaine,
    );
    expect(hebdo.tombeLe(DateTime(2026, 3, 2)), isTrue);
    // Après le changement d'heure (29 mars).
    expect(hebdo.tombeLe(DateTime(2026, 3, 30)), isTrue);
    expect(hebdo.tombeLe(DateTime(2026, 3, 31)), isFalse);
    expect(hebdo.tombeLe(DateTime(2026, 2, 23)), isFalse);
    final mensuel = Evenement(
      id: 'm',
      titre: 'Loyer',
      date: DateTime(2026, 1, 31),
      repetition: Repetition.mois,
    );
    expect(mensuel.tombeLe(DateTime(2026, 2, 28)), isTrue);
    expect(mensuel.tombeLe(DateTime(2026, 4, 30)), isTrue);
    expect(mensuel.tombeLe(DateTime(2026, 5, 31)), isTrue);
    expect(mensuel.tombeLe(DateTime(2026, 5, 30)), isFalse);
    final annuel = Evenement(
      id: 'a',
      titre: 'Fête',
      date: DateTime(2024, 6, 21),
      repetition: Repetition.annee,
    );
    expect(annuel.tombeLe(DateTime(2027, 6, 21)), isTrue);
    expect(annuel.tombeLe(DateTime(2023, 6, 21)), isFalse);
    final relu = Evenement.fromJson(hebdo.toJson());
    expect(relu.repetition, Repetition.semaine);
  });

  test('chose à faire répétée : cochée jour par jour ; sans date', () async {
    final depot = DepotMemoire();
    final c = EvenementsController(depot);
    await c.charger();
    await c.enregistrer(
      Evenement(
        id: 'p',
        titre: 'Arroser',
        date: DateTime(2026, 12, 1),
        type: TypeEvenement.aFaire,
        repetition: Repetition.semaine,
      ),
    );
    await c.enregistrer(
      Evenement(
        id: 's',
        titre: 'Appeler la banque',
        date: DateTime(2026, 12, 1),
        type: TypeEvenement.aFaire,
        sansDate: true,
      ),
    );
    await c.basculerFait('p', DateTime(2026, 12, 8));
    final relu = EvenementsController(depot);
    await relu.charger();
    final p = relu.parId('p')!;
    expect(p.faitLe(DateTime(2026, 12, 8)), isTrue);
    expect(p.faitLe(DateTime(2026, 12, 15)), isFalse);
    expect(relu.du(DateTime(2026, 12, 15)).single.id, 'p');
    expect(relu.du(DateTime(2026, 12, 1)).map((e) => e.id), ['p']);
    expect(relu.sansDate.single.id, 's');
  });

  test('livres : lus dans l\'année, tomes manquants, retard', () async {
    final depot = DepotMemoire();
    final c = BibliothequeController(depot);
    await c.charger();
    final aLire = const Livre(id: 'a', titre: 'A');
    final lu = aLire.avecStatut(StatutLecture.lu, DateTime(2026, 3, 1));
    expect(lu.dateLu, DateTime(2026, 3, 1));
    expect(lu.avecStatut(StatutLecture.lu).dateLu, DateTime(2026, 3, 1));
    expect(lu.avecStatut(StatutLecture.aLire).dateLu, isNull);
    await c.enregistrer(lu);
    for (final t in [1, 2, 5]) {
      await c.enregistrer(
        Livre(id: 't$t', titre: 'Astérix $t', serie: 'Astérix', tome: t),
      );
    }
    expect(c.nombreLusEn(2026), 1);
    expect(c.nombreLusEn(2025), 0);
    expect(c.series, ['Astérix']);
    expect(c.tomes('asterix').presents, [1, 2, 5]);
    expect(c.tomes('asterix').manquants, [3, 4]);

    final prete = const Livre(id: 'p', titre: 'P').preter('Paul');
    final avecRetour = Livre.fromJson({
      ...prete.toJson(),
      'dateRetour': DateTime(2026, 1, 10).toIso8601String(),
    });
    expect(avecRetour.enRetard(DateTime(2026, 1, 11)), isTrue);
    expect(avecRetour.enRetard(DateTime(2026, 1, 10)), isFalse);
    expect(avecRetour.rendre().dateRetour, isNull);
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

  testWidgets('agenda : chose à faire sans date', (tester) async {
    final depot = DepotMemoire();
    await lancer(tester, depot);
    await ouvrirMenu(tester, 'agenda');
    await toucher(tester, find.byTooltip('Ajouter à l\'agenda'));
    await toucher(tester, find.byKey(const Key('type-evenement-aFaire')));
    await tester.enterText(
      find.byKey(const Key('champ-titre-evenement')),
      'Trier les papiers',
    );
    await toucher(tester, find.byKey(const Key('sans-date')));
    expect(find.byKey(const Key('repetition-evenement')), findsNothing);
    await toucher(tester, find.byKey(const Key('valider-evenement')));
    expect(find.byKey(const Key('taches-sans-date')), findsOneWidget);
    expect(find.text('Trier les papiers'), findsOneWidget);
    final e = Evenement.fromJson(
      (await depot.lire(EvenementsController.cle)).single,
    );
    expect(e.sansDate, isTrue);
  });

  testWidgets('bibliothèque : objectif et prêt en retard', (tester) async {
    final depot = DepotMemoire();
    final annee = DateTime.now().year;
    await depot.ecrire(BibliothequeController.cle, [
      Livre(
        id: 'l',
        titre: 'Lu',
        statut: StatutLecture.lu,
        dateLu: DateTime(annee, 1, 2),
      ).toJson(),
      Livre(
        id: 'p',
        titre: 'Prêté',
        possession: Possession.prete,
        personne: 'Paul',
        datePret: DateTime(annee - 1),
        dateRetour: DateTime(annee - 1, 6),
      ).toJson(),
    ]);
    final prefs = PreferencesController(depot);
    await prefs.charger();
    await prefs.changerObjectifLecture(12);
    await lancer(tester, depot);
    await ouvrirMenu(tester, 'bibliotheque');
    expect(find.textContaining('1/12 lu en $annee'), findsOneWidget);
    expect(find.textContaining('En retard'), findsOneWidget);
  });
}
