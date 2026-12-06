import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_tiny_mess/app.dart';
import 'package:my_tiny_mess/data/compte.dart';
import 'package:my_tiny_mess/data/depot.dart';
import 'package:my_tiny_mess/data/depot_synchronise.dart';
import 'package:my_tiny_mess/data/distant.dart';
import 'package:my_tiny_mess/main.dart';
import 'package:my_tiny_mess/models/aliment.dart';
import 'package:my_tiny_mess/screens/compte_screen.dart';
import 'package:my_tiny_mess/state/frigo_controller.dart';
import 'package:my_tiny_mess/state/preferences_controller.dart';
import 'package:my_tiny_mess/state/synchro_controller.dart';

Map<String, dynamic> _aliment(String id, String nom, [int quantite = 1]) =>
    Aliment(id: id, nom: nom, quantite: quantite).toJson();

void main() {
  test('clés synchronisées : pas les préférences ni les marqueurs', () {
    expect(clesSynchronisees, isNot(contains(PreferencesController.cle)));
    expect(clesSynchronisees, contains(FrigoController.cle));
    for (final c in clesSynchronisees) {
      expect(clesDonnees, contains(c));
    }
  });

  test('JSON canonique : l\'ordre des champs ne compte pas', () {
    expect(
      jsonCanonique({
        'b': 1,
        'a': [
          {'y': 2.0, 'x': 'z'},
        ],
      }),
      jsonCanonique({
        'a': [
          {'x': 'z', 'y': 2},
        ],
        'b': 1,
      }),
    );
  });

  test('première connexion : appareil et espace en ligne réunis', () async {
    final distant = DistantMemoire()
      ..modifierAilleurs('aliments', _aliment('a', 'Lait'), 1);
    distant.modifierAilleurs('categoriesAliment', {
      'id': 'c-en-ligne',
      'nom': 'Boissons',
    }, 1);
    final local = DepotMemoire();
    await local.ecrire('aliments', [_aliment('b', 'Beurre')]);
    await local.ecrire('categoriesAliment', [
      {'id': 'c-local', 'nom': 'boissons'},
      {'id': 'c2', 'nom': 'Fromages'},
    ]);
    final depot = DepotSynchronise(
      local,
      cles: ['aliments', 'categoriesAliment'],
    );
    await depot.connecter(distant, reunir: true);
    expect((await depot.lire('aliments')).map((e) => e['id']), ['a', 'b']);
    expect((await distant.lire('aliments')).map((e) => e['id']), ['a', 'b']);
    // Catégories réunies par nom (chaque appareil avait les siennes).
    expect((await depot.lire('categoriesAliment')).map((e) => e['id']), [
      'c-en-ligne',
      'c2',
    ]);
  });

  test('envoi : seulement ce qui change', () async {
    final distant = DistantMemoire();
    final depot = DepotSynchronise(DepotMemoire(), cles: ['aliments']);
    await depot.connecter(distant, reunir: true);
    await depot.ecrire('aliments', [
      _aliment('a', 'Lait'),
      _aliment('b', 'Œufs'),
    ]);
    expect(distant.ecritures, 2);
    // Même contenu, champs dans un autre ordre : rien n'est renvoyé.
    final relu = await depot.lire('aliments');
    await depot.ecrire('aliments', [
      for (final e in relu) Map.fromEntries(e.entries.toList().reversed),
    ]);
    expect(distant.ecritures, 2);
    await depot.ecrire('aliments', [_aliment('a', 'Lait', 3)]);
    expect(distant.ecritures, 3);
    expect(distant.suppressions, 1);
    final enLigne = await distant.lire('aliments');
    expect(enLigne.single['quantite'], 3);
    // L'ordre est gardé quand un élément est modifié.
    await depot.ecrire('aliments', [
      _aliment('a', 'Lait', 3),
      _aliment('c', 'Pain'),
    ]);
    await depot.ecrire('aliments', [
      _aliment('a', 'Lait', 2),
      _aliment('c', 'Pain'),
    ]);
    expect((await distant.lire('aliments')).map((e) => e['id']), ['a', 'c']);
  });

  test('réception : un autre appareil modifie, l\'appareil suit', () async {
    final distant = DistantMemoire();
    final depot = DepotSynchronise(DepotMemoire(), cles: ['aliments']);
    final changes = <String>[];
    depot.changements.listen(changes.add);
    await depot.connecter(distant, reunir: true);
    distant.modifierAilleurs('aliments', _aliment('x', 'Fromage'), 5);
    await pumpEventQueue();
    expect((await depot.lire('aliments')).single['nom'], 'Fromage');
    expect(changes, contains('aliments'));
    distant.supprimerAilleurs('aliments', 'x');
    await pumpEventQueue();
    expect(await depot.lire('aliments'), isEmpty);

    // Déconnecté : plus rien n'est reçu ni envoyé.
    depot.deconnecter();
    distant.modifierAilleurs('aliments', _aliment('y', 'Yaourt'), 6);
    await depot.ecrire('aliments', [_aliment('z', 'Pain')]);
    await pumpEventQueue();
    expect((await depot.lire('aliments')).single['id'], 'z');
    expect((await distant.lire('aliments')).single['id'], 'y');
  });

  test('connexions suivantes : l\'espace en ligne fait foi, sauf s\'il est '
      'vide', () async {
    final distant = DistantMemoire();
    final local = DepotMemoire();
    await local.ecrire('aliments', [_aliment('a', 'Lait')]);
    final depot = DepotSynchronise(local, cles: ['aliments']);
    // Espace vide : les données de l'appareil sont gardées et envoyées.
    await depot.connecter(distant, reunir: false);
    expect((await distant.lire('aliments')).single['id'], 'a');
    depot.deconnecter();
    distant.modifierAilleurs('aliments', _aliment('b', 'Beurre'), 9);
    distant.supprimerAilleurs('aliments', 'a');
    await depot.connecter(distant, reunir: false);
    expect((await depot.lire('aliments')).single['id'], 'b');
  });

  test('compte : connexion, réunion une seule fois, suppression', () async {
    final distant = DistantMemoire();
    final local = DepotMemoire();
    await local.ecrire('aliments', [_aliment('a', 'Lait')]);
    final compte = CompteMemoire();
    final s = SynchroController(
      compte: compte,
      depot: DepotSynchronise(local, cles: ['aliments']),
      distantPour: (_) => distant,
    )..demarrer();
    expect(s.etat, EtatSynchro.horsLigne);
    expect(await s.connexionGoogle(), isNull);
    await pumpEventQueue();
    expect(s.etat, EtatSynchro.synchronise);
    expect((await distant.lire('aliments')).single['id'], 'a');
    expect(
      (await local.lire(SynchroController.cleMarqueur)).single['uid'],
      'uid-test',
    );
    expect(await s.connexionEmail('a@b.fr', '123'), isNotNull);

    expect(await s.supprimerCompte(), isNull);
    await pumpEventQueue();
    expect(s.etat, EtatSynchro.horsLigne);
    expect(await distant.lire('aliments'), isEmpty);
    // Les données de l'appareil sont gardées.
    expect((await local.lire('aliments')).single['id'], 'a');
    s.dispose();
  });

  testWidgets('écran Compte : connexion, puis liste reçue d\'ailleurs', (
    tester,
  ) async {
    final distant = DistantMemoire();
    final depotLocal = DepotMemoire();
    final depot = DepotSynchronise(depotLocal, cles: clesSynchronisees);
    final synchro = SynchroController(
      compte: CompteMemoire(),
      depot: depot,
      distantPour: (_) => distant,
    )..demarrer();
    addTearDown(synchro.dispose);
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MyTinyMessApp(
        depot: depot,
        synchro: synchro,
        chargerRecettesIntegrees: () async => [],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    final pref = find.byKey(const Key('menu-preferences'));
    await tester.ensureVisible(pref);
    await tester.tap(pref);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pref-compte')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('connexion-google')));
    await tester.pumpAndSettle();
    expect(find.text('Synchronisé'), findsOneWidget);
    expect(find.byKey(const Key('deconnexion')), findsOneWidget);

    // Un aliment ajouté sur un autre appareil apparaît dans le frigo.
    distant.modifierAilleurs('aliments', _aliment('x', 'Comté'), 1);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('menu-frigo')));
    await tester.pumpAndSettle();
    expect(find.text('Comté'), findsOneWidget);

    // Déconnexion : les données restent sur l'appareil.
    await synchro.deconnexion();
    await tester.pumpAndSettle();
    expect(synchro.etat, EtatSynchro.horsLigne);
    expect(find.text('Comté'), findsOneWidget);
  });

  testWidgets('écran Compte : mot de passe trop court refusé', (tester) async {
    final synchro = SynchroController(
      compte: CompteMemoire(),
      depot: DepotSynchronise(DepotMemoire(), cles: const []),
      distantPour: (_) => DistantMemoire(),
    );
    addTearDown(synchro.dispose);
    await tester.pumpWidget(MaterialApp(home: CompteScreen(synchro: synchro)));
    await tester.enterText(find.byKey(const Key('champ-email')), 'a@b.fr');
    await tester.enterText(find.byKey(const Key('champ-mot-de-passe')), '12');
    await tester.ensureVisible(find.byKey(const Key('connexion-email')));
    await tester.tap(find.byKey(const Key('connexion-email')));
    await tester.pumpAndSettle();
    expect(find.textContaining('trop court'), findsOneWidget);
  });
}
