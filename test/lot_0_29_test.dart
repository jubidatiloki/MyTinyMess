import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_tiny_mess/app.dart';
import 'package:my_tiny_mess/data/depot.dart';
import 'package:my_tiny_mess/models/adresse.dart';
import 'package:my_tiny_mess/models/agenda.dart';
import 'package:my_tiny_mess/models/dates_annuelles.dart';
import 'package:my_tiny_mess/screens/courses/courses_screen.dart';
import 'package:my_tiny_mess/state/agenda_controller.dart';
import 'package:my_tiny_mess/state/frigo_controller.dart';
import 'package:my_tiny_mess/state/rappels.dart';
import 'package:my_tiny_mess/widgets/page.dart';

void main() {
  Future<void> lancer(
    WidgetTester tester,
    DepotMemoire depot, {
    Size taille = const Size(390, 1400),
  }) async {
    tester.view.physicalSize = taille;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MyTinyMessApp(
        depot: depot,
        chargerRecettesIntegrees: () async => const [],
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

  test('courses : + et − sur le nombre en tête de la quantité', () {
    expect(quantitePlusMoins('2', 1), '3');
    expect(quantitePlusMoins('500 g', -1), '499 g');
    expect(quantitePlusMoins('1', -1), '1');
    expect(quantitePlusMoins(null, 1), '2');
    expect(quantitePlusMoins('', -1), '1');
    expect(quantitePlusMoins('un paquet', 1), 'un paquet');
  });

  testWidgets('courses : appui long pour changer la quantité', (tester) async {
    final depot = DepotMemoire();
    await depot.ecrire(CoursesController.cle, [
      {'id': 'p', 'nom': 'Pommes', 'quantite': '2'},
    ]);
    await lancer(tester, depot);
    await ouvrirMenu(tester, 'courses');
    await tester.longPress(find.text('Pommes'));
    await tester.pumpAndSettle();
    await toucher(tester, find.byKey(const Key('quantite-plus')));
    await toucher(tester, find.byKey(const Key('quantite-plus')));
    expect(find.text('4'), findsOneWidget);
    await toucher(tester, find.byKey(const Key('valider-quantite')));
    expect((await depot.lire(CoursesController.cle)).single['quantite'], '4');
    // L'article n'a pas été coché par l'appui long.
    expect((await depot.lire(CoursesController.cle)).single['coche'], isFalse);

    // Quantité vidée : l'article n'en a plus.
    await tester.longPress(find.text('Pommes'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('champ-quantite-article')),
      '  ',
    );
    await toucher(tester, find.byKey(const Key('valider-quantite')));
    expect(
      (await depot.lire(CoursesController.cle)).single.containsKey('quantite'),
      isFalse,
    );
  });

  test('menu : zone de glissement d\'un quart de l\'écran', () {
    expect(largeurGlissementMenu(400), 100);
    expect(largeurGlissementMenu(100), 40);
    expect(largeurGlissementMenu(2000), 160);
  });

  testWidgets('menu : s\'ouvre en glissant vers la droite, se ferme vers la '
      'gauche', (tester) async {
    await lancer(tester, DepotMemoire());
    expect(find.byType(Drawer), findsNothing);
    // Loin du bord (le bord est pris par le geste « retour » d'Android).
    await tester.dragFrom(const Offset(70, 700), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(find.byType(Drawer), findsOneWidget);
    await tester.dragFrom(const Offset(250, 700), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.byType(Drawer), findsNothing);
  });

  group('rappels', () {
    final depot = DepotMemoire();
    final frigo = FrigoController(depot);
    final evenements = EvenementsController(depot);
    const camille = Adresse(
      id: 'c',
      nom: 'Camille',
      type: TypeAdresse.personne,
      anniversaire: Anniversaire(19, 12, 1990),
    );

    setUpAll(() async {
      await Future.wait([frigo.charger(), evenements.charger()]);
      await evenements.enregistrer(
        Evenement(
          id: 'd',
          titre: 'Dentiste',
          date: DateTime(2026, 12, 14),
          heure: '9:15',
          notes: 'Dr Martin',
          type: TypeEvenement.rendezVous,
        ),
      );
      await evenements.enregistrer(
        Evenement(
          id: 'p',
          titre: 'Piscine',
          date: DateTime(2026, 12, 12),
          type: TypeEvenement.activite,
        ),
      );
    });

    List<Rappel> rappels(DateTime maintenant) => rappelsAPrevoir(
      maintenant: maintenant,
      frigo: frigo,
      evenements: evenements,
      annuaire: const [camille],
    );

    test('anniversaire une semaine avant, la veille et le jour même', () {
      final r = rappels(DateTime(2026, 12, 10, 7));
      final semaine = r.singleWhere((x) => x.titre.contains('une semaine'));
      expect(semaine.quand, DateTime(2026, 12, 12, heureRappels));
      expect(semaine.titre, 'Anniversaire de Camille dans une semaine');
      expect(semaine.texte, 'Camille (36 ans le 19/12)');
      final veille = r.singleWhere((x) => x.titre.contains('demain'));
      expect(veille.quand, DateTime(2026, 12, 18, heureRappels));
      final jour = r.singleWhere((x) => x.titre == 'Anniversaire de Camille');
      expect(jour.quand, DateTime(2026, 12, 19, heureRappels));
      // Identifiants tous différents.
      expect(r.map((x) => x.id).toSet().length, r.length);
    });

    test('rendez-vous avec une heure : rappel 30 min avant', () {
      final r = rappels(DateTime(2026, 12, 10, 7));
      final dentiste = r.singleWhere((x) => x.id >= 1000);
      expect(dentiste.quand, DateTime(2026, 12, 14, 8, 45));
      expect(dentiste.titre, 'Rendez-vous à 9:15');
      expect(dentiste.texte, 'Dentiste · Dr Martin');
      // La piscine n'a pas d'heure : seulement dans le rappel du matin.
      expect(
        r.where((x) => x.texte.contains('Piscine') && x.id >= 1000),
        isEmpty,
      );

      // À 8 h 50 le jour même, le rappel est passé.
      expect(
        rappels(DateTime(2026, 12, 14, 8, 50)).where((x) => x.id >= 1000),
        isEmpty,
      );
    });

    test('heure lisible d\'un événement', () {
      final e = Evenement(
        id: 'x',
        titre: 'x',
        date: DateTime(2026),
        heure: '14:30',
      );
      expect(e.debutLe(DateTime(2026, 3, 2)), DateTime(2026, 3, 2, 14, 30));
      expect(
        Evenement(
          id: 'y',
          titre: 'y',
          date: DateTime(2026),
        ).debutLe(DateTime(2026)),
        isNull,
      );
    });
  });

  testWidgets('agenda : fenêtre lisible sur un petit téléphone', (
    tester,
  ) async {
    final depot = DepotMemoire();
    // Petit écran et grande police, comme sur le téléphone.
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await lancer(tester, depot, taille: const Size(360, 760));
    await ouvrirMenu(tester, 'agenda');
    await toucher(tester, find.byTooltip('Ajouter à l\'agenda'));
    // Les 4 sortes sur 2 lignes de même largeur.
    final rdv = tester.getRect(
      find.byKey(const Key('type-evenement-rendezVous')),
    );
    final activite = tester.getRect(
      find.byKey(const Key('type-evenement-activite')),
    );
    final aFaire = tester.getRect(
      find.byKey(const Key('type-evenement-aFaire')),
    );
    expect(rdv.top, activite.top);
    expect(rdv.width, activite.width);
    expect(aFaire.top, greaterThan(rdv.bottom));
    // Date en toutes lettres et heure sur une ligne chacune.
    expect(find.textContaining('décembre'), findsWidgets);
    expect(find.text('Toute la journée'), findsOneWidget);
    await toucher(tester, find.byKey(const Key('type-evenement-activite')));
    await tester.enterText(
      find.byKey(const Key('champ-titre-evenement')),
      'Piscine',
    );
    await toucher(tester, find.byKey(const Key('valider-evenement')));
    final e = Evenement.fromJson(
      (await depot.lire(EvenementsController.cle)).single,
    );
    expect(e.type, TypeEvenement.activite);
    expect(tester.takeException(), isNull);
  });
}
