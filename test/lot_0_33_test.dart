import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_tiny_mess/app.dart';
import 'package:my_tiny_mess/data/changelog.dart';
import 'package:my_tiny_mess/data/depot.dart';
import 'package:my_tiny_mess/state/nouveautes_lancement.dart';
import 'package:my_tiny_mess/state/preferences_controller.dart';
import 'package:my_tiny_mess/version.dart';

const _historique = [
  VersionApp('0.40.0', '', []),
  VersionApp('0.33.0', '', []),
  VersionApp('0.32.0', '', []),
  VersionApp('0.31.0', '', []),
  VersionApp('0.9.0', '', []),
];

void main() {
  late DepotMemoire depot;
  setUp(() => depot = DepotMemoire());

  /// Un lancement de l'application : préférences relues du stockage.
  Future<PreferencesController> preferences() async {
    final p = PreferencesController(depot);
    await p.charger();
    return p;
  }

  Future<List<String>> lancement(String version) async => [
    for (final v in await nouveautesAuLancement(
      depot,
      await preferences(),
      version: version,
      historique: _historique,
    ))
      v.version,
  ];

  test('versions comparées nombre par nombre', () {
    expect(comparerVersions('0.9.1', '0.10.0'), isNegative);
    expect(comparerVersions('1.0.0', '0.99.9'), isPositive);
    expect(comparerVersions('0.33', '0.33.0'), 0);
  });

  test('première installation : rien, puis les mises à jour', () async {
    expect(await lancement('0.33.0'), isEmpty);
    expect((await preferences()).versionVue, '0.33.0');
    await depot.ecrire('livres', [
      {'id': 'a', 'titre': 'Dune'},
    ]);
    expect(await lancement('0.33.0'), isEmpty);
    expect(await lancement('0.40.0'), ['0.40.0']);
    // Fenêtre pas encore fermée : montrée de nouveau.
    expect(await lancement('0.40.0'), ['0.40.0']);
    await (await preferences()).retenirVersion('0.40.0');
    expect(await lancement('0.40.0'), isEmpty);
    // Version plus ancienne réinstallée : rien à annoncer.
    expect(await lancement('0.33.0'), isEmpty);
  });

  test('appareil déjà utilisé avant cette fenêtre', () async {
    await depot.ecrire('typesBouteille', [
      {'id': 'rouge', 'nom': 'Rouge'},
    ]);
    expect(await lancement('0.33.0'), ['0.33.0', '0.32.0']);
  });

  test('plusieurs versions sautées : toutes présentées', () async {
    await (await preferences()).retenirVersion('0.31.0');
    expect(await lancement('0.40.0'), ['0.40.0', '0.33.0', '0.32.0']);
  });

  testWidgets('fenêtre au lancement après une mise à jour, une seule fois', (
    tester,
  ) async {
    // Petit téléphone : la liste défile, le bouton reste visible.
    tester.view.physicalSize = const Size(340, 560);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await (await preferences()).retenirVersion('0.20.0');

    Future<void> lancer() async {
      final p = await preferences();
      final n = await nouveautesAuLancement(depot, p);
      await tester.pumpWidget(
        MyTinyMessApp(
          key: UniqueKey(),
          depot: depot,
          preferences: p,
          nouveautes: n,
          chargerRecettesIntegrees: () async => [],
        ),
      );
      await tester.pumpAndSettle();
    }

    await lancer();
    expect(find.text('Application mise à jour'), findsOneWidget);
    expect(find.textContaining('Version $kVersionApp'), findsOneWidget);
    await tester.tap(find.byKey(const Key('fermer-nouveautes')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('fenetre-nouveautes')), findsNothing);
    expect((await preferences()).versionVue, kVersionApp);

    await lancer();
    expect(find.byKey(const Key('fenetre-nouveautes')), findsNothing);
  });
}
