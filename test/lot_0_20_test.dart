import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_tiny_mess/app.dart';
import 'package:my_tiny_mess/data/depot.dart';
import 'package:my_tiny_mess/data/depot_synchronise.dart';
import 'package:my_tiny_mess/data/distant.dart';
import 'package:my_tiny_mess/data/compte.dart';
import 'package:my_tiny_mess/models/adresse.dart';
import 'package:my_tiny_mess/models/dates_annuelles.dart';
import 'package:my_tiny_mess/screens/annuaire/formulaire_adresse_screen.dart';
import 'package:my_tiny_mess/screens/compte_screen.dart';
import 'package:my_tiny_mess/state/annuaire_controller.dart';
import 'package:my_tiny_mess/state/preferences_controller.dart';
import 'package:my_tiny_mess/state/synchro_controller.dart';
import 'package:my_tiny_mess/widgets/communs.dart';

void main() {
  test('jours fériés : Pâques et les 11 jours de France', () {
    expect(paques(2024), DateTime(2024, 3, 31));
    expect(paques(2025), DateTime(2025, 4, 20));
    expect(paques(2026), DateTime(2026, 4, 5));
    expect(paques(2027), DateTime(2027, 3, 28));
    expect(joursFeries(2026), hasLength(11));
    expect(jourFerie(DateTime(2026, 4, 6)), 'Lundi de Pâques');
    expect(jourFerie(DateTime(2026, 5, 14)), 'Ascension');
    expect(jourFerie(DateTime(2026, 5, 25)), 'Lundi de Pentecôte');
    expect(jourFerie(DateTime(2026, 7, 14, 15, 30)), 'Fête nationale');
    expect(jourFerie(DateTime(2026, 12, 25)), 'Noël');
    expect(jourFerie(DateTime(2026, 12, 24)), isNull);
  });

  test('anniversaire : lecture, 29 février, âge', () {
    expect(Anniversaire.lire('12/03'), const Anniversaire(12, 3));
    expect(Anniversaire.lire(' 1-5-1990 '), const Anniversaire(1, 5, 1990));
    expect(Anniversaire.lire('29/02'), const Anniversaire(29, 2));
    expect(Anniversaire.lire('29/02/2001'), isNull);
    expect(Anniversaire.lire('31/04'), isNull);
    expect(Anniversaire.lire('12/13'), isNull);
    expect(Anniversaire.lire('demain'), isNull);
    expect(Anniversaire.lire('12/03/3000'), isNull);
    expect(const Anniversaire(29, 2).en(2027), DateTime(2027, 2, 28));
    expect(const Anniversaire(29, 2).en(2028), DateTime(2028, 2, 29));
    expect(const Anniversaire(12, 3, 1985).ageEn(2026), 41);
    expect(const Anniversaire(12, 3, 1985).toString(), '12/03/1985');
    expect(const Anniversaire(5, 9).toString(), '05/09');
    // L'âge affiché est celui atteint au dernier anniversaire.
    expect(
      anniversaireEnLettres(
        const Anniversaire(12, 3, 1985),
        aujourdhui: DateTime(2026, 3, 11),
      ),
      '12 mars 1985 (40 ans)',
    );
    expect(
      anniversaireEnLettres(
        const Anniversaire(1, 3, 1985),
        aujourdhui: DateTime(2026, 3, 1),
      ),
      '1er mars 1985 (41 ans)',
    );
    expect(anniversaireEnLettres(const Anniversaire(12, 3)), '12 mars');

    // Enregistré avec l'adresse ; jamais dans le lien de partage.
    final a = Adresse(
      id: 'p',
      nom: 'Camille',
      type: TypeAdresse.personne,
      anniversaire: Anniversaire.lire('12/03/1985'),
    );
    final relue = Adresse.fromJson(a.toJson());
    expect(relue.anniversaire, const Anniversaire(12, 3, 1985));
    expect(
      Adresse.fromJson(a.avecFavori(true).toJson()).anniversaire,
      isNotNull,
    );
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

  testWidgets('agenda : anniversaire du jour, ouvre la fiche', (tester) async {
    final depot = DepotMemoire();
    final auj = DateTime.now();
    await depot.ecrire(AnnuaireController.cle, [
      Adresse(
        id: 'p',
        nom: 'Camille',
        type: TypeAdresse.personne,
        anniversaire: Anniversaire(auj.day, auj.month, auj.year - 30),
      ).toJson(),
    ]);
    await lancer(tester, depot);
    // Vue d'ensemble : carte « Aujourd'hui ».
    expect(find.byKey(const Key('aujourdhui-anniversaire-p')), findsOneWidget);
    expect(find.text('30 ans aujourd\'hui'), findsOneWidget);
    await ouvrirMenu(tester, 'agenda');
    expect(find.text('Anniversaire de Camille'), findsOneWidget);
    expect(find.text('Anniversaire · 30 ans'), findsOneWidget);
    await toucher(tester, find.byKey(const Key('anniversaire-p')));
    expect(find.textContaining('(30 ans)'), findsOneWidget);
  });

  testWidgets('agenda : jour férié dans le calendrier, masquable', (
    tester,
  ) async {
    final depot = DepotMemoire();
    await lancer(tester, depot);
    await ouvrirMenu(tester, 'agenda');
    await toucher(tester, find.text('Calendrier'));
    // Mois suivant jusqu'à décembre, puis le 25.
    final annee = DateTime.now().year;
    while (find.textContaining('décembre').evaluate().isEmpty) {
      await toucher(tester, find.byTooltip('Mois suivant'));
    }
    await toucher(tester, find.byKey(Key('cal-$annee-12-25')));
    expect(find.byKey(Key('ferie-$annee-12-25')), findsOneWidget);
    expect(find.text('Férié : Noël'), findsOneWidget);

    // Préférence : jours fériés masqués.
    final prefs = PreferencesController(depot);
    await prefs.charger();
    expect(prefs.joursFeries, isTrue);
    await prefs.changerJoursFeries(false);
    final relu = PreferencesController(depot);
    await relu.charger();
    expect(relu.joursFeries, isFalse);
  });

  testWidgets('annuaire : anniversaire saisi pour une personne', (
    tester,
  ) async {
    final annuaire = AnnuaireController(DepotMemoire());
    await tester.pumpWidget(
      MaterialApp(home: FormulaireAdresseScreen(annuaire: annuaire)),
    );
    await tester.enterText(find.byKey(const Key('champ-adresse-nom')), 'Léa');
    final champ = find.byKey(const Key('champ-adresse-anniversaire'));
    await tester.enterText(champ, '31/02');
    await toucher(tester, find.byKey(const Key('bouton-enregistrer')));
    expect(find.textContaining('Date non valable'), findsOneWidget);
    await tester.enterText(champ, '14/07/1990');
    await toucher(tester, find.byKey(const Key('bouton-enregistrer')));
    expect(
      annuaire.elements.single.anniversaire,
      const Anniversaire(14, 7, 1990),
    );
  });

  test('Android : seule l\'adresse des partages ouvre l\'application', () {
    final manifeste = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(manifeste, contains('android:path="/mytinymess/"'));
    expect(manifeste, isNot(contains('pathPrefix="/mytinymess')));
  });

  testWidgets('compte : lien de confidentialité, message si échec', (
    tester,
  ) async {
    final ouverts = <Uri>[];
    final synchro = SynchroController(
      compte: CompteMemoire(),
      depot: DepotSynchronise(DepotMemoire(), cles: const []),
      distantPour: (_) => DistantMemoire(),
    );
    addTearDown(synchro.dispose);
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: CompteScreen(
          synchro: synchro,
          ouvrirLien: (u) async {
            ouverts.add(u);
            return false;
          },
        ),
      ),
    );
    await toucher(tester, find.byKey(const Key('lien-confidentialite')));
    expect(ouverts.single, lienConfidentialite);
    expect(find.textContaining('Impossible d\'ouvrir'), findsOneWidget);
  });
}
