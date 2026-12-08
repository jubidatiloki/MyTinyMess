import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_tiny_mess/data/compte.dart';
import 'package:my_tiny_mess/data/depot.dart';
import 'package:my_tiny_mess/data/depot_synchronise.dart';
import 'package:my_tiny_mess/data/distant.dart';
import 'package:my_tiny_mess/data/foyer.dart';
import 'package:my_tiny_mess/models/aliment.dart';
import 'package:my_tiny_mess/screens/compte_screen.dart';
import 'package:my_tiny_mess/screens/modifications_screen.dart';
import 'package:my_tiny_mess/state/synchro_controller.dart';

Map<String, dynamic> _aliment(String id, String nom) =>
    Aliment(id: id, nom: nom).toJson();

const _alice = Utilisateur(uid: 'a', email: 'alice@exemple.org', nom: 'Alice');
const _bob = Utilisateur(uid: 'b', email: 'bob@exemple.org');

/// Un compte connecté sur son appareil, avec un aliment à lui.
Future<(SynchroController, DepotMemoire)> _appareil(
  Utilisateur u,
  String aliment,
  FoyerMemoire foyer,
  Map<String, DistantMemoire> distants,
) async {
  final local = DepotMemoire();
  await local.ecrire('aliments', [_aliment('${u.uid}-1', aliment)]);
  final synchro = SynchroController(
    compte: CompteMemoire(deja: u),
    depot: DepotSynchronise(local, cles: ['aliments']),
    distantPour: (e) => distants.putIfAbsent(e, DistantMemoire.new),
    foyer: foyer,
  )..demarrer();
  await _attendre();
  return (synchro, local);
}

Future<void> _attendre() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<List<String>> _noms(Depot d) async => [
  for (final e in await d.lire('aliments')) '${e['nom']}',
];

void main() {
  test('codes d\'invitation : 6 caractères faciles à recopier', () {
    final code = nouveauCode(Random(1));
    expect(code, hasLength(6));
    expect(code, isNot(matches(RegExp('[01OIL]'))));
    expect(nettoyerCode(' ab-c 12 '), 'ABC12');
  });

  test('foyer : inviter, rejoindre (données réunies), quitter', () async {
    final foyer = FoyerMemoire();
    final distants = <String, DistantMemoire>{};
    final (alice, _) = await _appareil(_alice, 'Lait', foyer, distants);
    final (bob, localBob) = await _appareil(_bob, 'Beurre', foyer, distants);
    addTearDown(alice.dispose);
    addTearDown(bob.dispose);
    expect(bob.espace, 'b');
    expect(bob.dansUnFoyer, isFalse);
    expect(SynchroController.nomDe(_bob), 'bob');

    // Mauvais code : refusé.
    expect(await bob.rejoindre('ZZZZZZ'), 'Code inconnu ou expiré.');

    final invitation = await alice.inviter();
    expect(await alice.rejoindre(invitation.code), contains('propre foyer'));
    expect(
      await bob.rejoindre(invitation.code.toLowerCase()),
      isNull,
      reason: 'le code est accepté en minuscules',
    );
    expect(bob.espace, 'a');
    expect(bob.dansUnFoyer, isTrue);
    expect(bob.membres.map((m) => m.nom), ['Alice', 'bob']);
    // Les données de Bob sont ajoutées à celles du foyer.
    expect(await _noms(localBob), ['Lait', 'Beurre']);
    expect((await distants['a']!.lire('aliments')).length, 2);
    // Alice voit les membres après actualisation.
    await alice.actualiserMembres();
    expect(alice.membres, hasLength(2));

    // Au redémarrage, Bob retrouve le foyer.
    expect(await foyer.espaceDe('b'), 'a');

    expect(await bob.quitter(), isNull);
    expect(bob.espace, 'b');
    expect(bob.membres, isEmpty);
    // Retour aux données personnelles d'avant.
    expect(await _noms(localBob), ['Beurre']);
    expect(await foyer.espaceDe('b'), 'b');
  });

  test(
    'foyer : code expiré refusé ; retiré du foyer = espace personnel',
    () async {
      var maintenant = DateTime(2026, 12, 7, 10);
      final foyer = FoyerMemoire(maintenant: () => maintenant);
      final invitation = await foyer.inviter(
        uid: 'a',
        nom: 'Alice',
        espace: 'a',
      );
      maintenant = maintenant.add(const Duration(hours: 49));
      await expectLater(
        foyer.rejoindre(uid: 'b', nom: 'Bob', code: invitation.code),
        throwsA(isA<ErreurFoyer>()),
      );
      final autre = await foyer.inviter(uid: 'a', nom: 'Alice', espace: 'a');
      expect(
        await foyer.rejoindre(uid: 'b', nom: 'Bob', code: autre.code),
        'a',
      );
      foyer.invites['a']!.remove('b');
      expect(await foyer.espaceDe('b'), 'b');
    },
  );

  test(
    'qui a modifié quoi : nom et date envoyés, pas gardés sur l\'appareil',
    () async {
      final distant = DistantMemoire();
      final local = DepotMemoire();
      final depot = DepotSynchronise(local, cles: ['aliments'])
        ..maintenant = () => DateTime(2026, 12, 7, 9);
      await depot.connecter(distant, reunir: true, auteur: 'Alice');
      await depot.ecrire('aliments', [_aliment('x', 'Lait')]);
      await _attendre();
      final enLigne = (await distant.lire('aliments')).single;
      expect(enLigne[champPar], 'Alice');
      expect(enLigne[champLe], startsWith('2026-12-07T09:00'));
      expect(
        (await local.lire('aliments')).single.containsKey(champPar),
        isFalse,
      );
      // Modification d'un autre membre, reçue.
      distant.modifierAilleurs('aliments', {
        ..._aliment('y', 'Beurre'),
        champPar: 'Bob',
        champLe: DateTime(2026, 12, 7, 11).toIso8601String(),
      }, 2);
      await _attendre();
      final modifs = depot.dernieresModifications();
      expect(modifs.map((m) => m.par), ['Bob', 'Alice']);
      expect(libelleElement(modifs.first.element), 'Beurre');
      expect(
        (await local.lire('aliments')).map((e) => e.containsKey(champPar)),
        [false, false],
      );
      depot.deconnecter();
      expect(depot.dernieresModifications(), isEmpty);
    },
  );

  test('libellés des modifications', () {
    final now = DateTime(2026, 12, 7, 12);
    expect(quandModifie(now, now), 'à l\'instant');
    expect(quandModifie(DateTime(2026, 12, 7, 11, 55), now), 'il y a 5 min');
    expect(quandModifie(DateTime(2026, 12, 7, 9), now), 'il y a 3 h');
    expect(quandModifie(DateTime(2026, 12, 3, 14, 5), now), 'le 03/12 à 14:05');
    expect(libelleElement({'titre': 'Dune'}), 'Dune');
    expect(libelleElement({'date': '2026-12-24T00:00:00'}), 'Élément du 24/12');
    expect(nomsListes, contains('aliments'));
  });

  testWidgets('écran Compte : inviter, rejoindre, dernières modifications', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final foyer = FoyerMemoire();
    final distants = <String, DistantMemoire>{};
    late SynchroController alice;
    late SynchroController bob;
    await tester.runAsync(() async {
      (alice, _) = await _appareil(_alice, 'Lait', foyer, distants);
      (bob, _) = await _appareil(_bob, 'Beurre', foyer, distants);
    });
    addTearDown(alice.dispose);
    addTearDown(bob.dispose);

    await tester.pumpWidget(MaterialApp(home: CompteScreen(synchro: alice)));
    expect(find.text('Foyer partagé'), findsOneWidget);
    expect(find.byKey(const Key('quitter-foyer')), findsNothing);
    await tester.tap(find.byKey(const Key('inviter-foyer')));
    await tester.runAsync(_attendre);
    await tester.pumpAndSettle();
    final code = tester
        .widget<SelectableText>(find.byKey(const Key('code-invitation')))
        .data!;
    expect(code, hasLength(6));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    // Bob rejoint avec le code.
    await tester.pumpWidget(MaterialApp(home: CompteScreen(synchro: bob)));
    await tester.tap(find.byKey(const Key('rejoindre-foyer')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('champ-code')), code);
    await tester.tap(find.byKey(const Key('valider-code')));
    await tester.runAsync(_attendre);
    await tester.pumpAndSettle();
    expect(find.textContaining('Bienvenue dans le foyer'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Vous partagez le foyer de Alice'), findsOneWidget);
    expect(find.byKey(const Key('quitter-foyer')), findsOneWidget);

    await tester.tap(find.byKey(const Key('dernieres-modifications')));
    await tester.pumpAndSettle();
    expect(find.text('Dernières modifications'), findsOneWidget);
    expect(find.text('Lait'), findsOneWidget);
    expect(find.textContaining('Frigo · ajouté par Alice'), findsOneWidget);
    expect(find.textContaining('Frigo · ajouté par bob'), findsOneWidget);
  });

  test('règles Firestore : foyer partagé prévu', () {
    final regles = File('firestore.rules').readAsStringSync();
    expect(regles, contains('match /codes/{code}'));
    expect(regles, contains('match /utilisateurs/{uid}'));
    expect(regles, contains('seulementSoi()'));
    expect(regles, contains('codeValable(espace)'));
  });
}
