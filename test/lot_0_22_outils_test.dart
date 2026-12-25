import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_tiny_mess/app.dart';
import 'package:my_tiny_mess/data/depot.dart';
import 'package:my_tiny_mess/data/partage_adresse.dart';
import 'package:my_tiny_mess/data/sauvegarde.dart';
import 'package:my_tiny_mess/main.dart';
import 'package:my_tiny_mess/models/adresse.dart';
import 'package:my_tiny_mess/models/aliment.dart';
import 'package:my_tiny_mess/models/dates_annuelles.dart';
import 'package:my_tiny_mess/models/livre.dart';
import 'package:my_tiny_mess/state/annuaire_controller.dart';
import 'package:my_tiny_mess/state/bibliotheque_controller.dart';
import 'package:my_tiny_mess/state/frigo_controller.dart';

void main() {
  test('sauvegarde : export puis restauration', () async {
    final depot = DepotMemoire();
    await depot.ecrire(FrigoController.cle, [
      const Aliment(id: 'a', nom: 'Lait').toJson(),
    ]);
    final octets = await exporterDonnees(
      depot,
      clesSynchronisees,
      le: DateTime(2026, 12, 7),
    );
    final json = jsonDecode(utf8.decode(octets)) as Map;
    expect(json['application'], 'My Tiny Mess');
    expect((json['donnees'] as Map).keys, [FrigoController.cle]);

    final autre = DepotMemoire();
    await autre.ecrire(BibliothequeController.cle, [
      const Livre(id: 'l', titre: 'Dune').toJson(),
    ]);
    final contenu = lireSauvegarde(octets, clesSynchronisees);
    expect(contenu.date, DateTime(2026, 12, 7));
    expect(contenu.nombreElements, 1);
    await appliquerSauvegarde(autre, contenu, clesSynchronisees);
    expect((await autre.lire(FrigoController.cle)).single['nom'], 'Lait');
    // Le fichier fait foi : ce qui n'y est pas est vidé.
    expect(await autre.lire(BibliothequeController.cle), isEmpty);

    expect(
      () => lireSauvegarde(Uint8List.fromList(utf8.encode('{}')), const []),
      throwsA(isA<SauvegardeInvalide>()),
    );
    expect(
      () => lireSauvegarde(Uint8List.fromList([0xff, 0xfe]), const []),
      throwsA(isA<SauvegardeInvalide>()),
    );
  });

  test('idées de cadeaux : enregistrées, jamais partagées', () {
    const a = Adresse(
      id: 'p',
      nom: 'Camille',
      type: TypeAdresse.personne,
      idees: 'Un livre de cuisine',
    );
    expect(Adresse.fromJson(a.toJson()).idees, 'Un livre de cuisine');
    expect(lienPartage(a).toString(), isNot(contains('idees')));
    expect(a.enTexte, isNot(contains('cuisine')));
  });

  Future<void> lancer(
    WidgetTester tester,
    DepotMemoire depot, {
    EnregistrerFichier? enregistrer,
    ChoisirFichier? choisir,
  }) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MyTinyMessApp(
        depot: depot,
        chargerRecettesIntegrees: () async => [],
        partager: (_, _) async => true,
        fichierEnregistrer: enregistrer ?? (_, _) async => true,
        fichierChoisir: choisir ?? () async => null,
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

  testWidgets('préférences : exporter puis restaurer', (tester) async {
    final depot = DepotMemoire();
    await depot.ecrire(FrigoController.cle, [
      const Aliment(id: 'a', nom: 'Lait').toJson(),
    ]);
    Uint8List? fichier;
    String? nomFichier;
    await lancer(
      tester,
      depot,
      enregistrer: (nom, octets) async {
        nomFichier = nom;
        fichier = octets;
        return true;
      },
      choisir: () async => fichier,
    );
    await ouvrirMenu(tester, 'preferences');
    await tester.scrollUntilVisible(
      find.byKey(const Key('exporter-donnees')),
      200,
    );
    await toucher(tester, find.byKey(const Key('exporter-donnees')));
    expect(nomFichier, startsWith('my_tiny_mess_'));
    await toucher(tester, find.text('OK'));

    // On vide le frigo, puis on restaure.
    await depot.ecrire(FrigoController.cle, const []);
    await toucher(tester, find.byKey(const Key('restaurer-donnees')));
    expect(find.textContaining('éléments)'), findsOneWidget);
    await toucher(tester, find.text('Confirmer'));
    expect(find.text('Sauvegarde restaurée.'), findsOneWidget);
    await toucher(tester, find.text('OK'));
    expect((await depot.lire(FrigoController.cle)).single['nom'], 'Lait');
  });

  testWidgets('vue d\'ensemble : recherche partout, anniversaire proche', (
    tester,
  ) async {
    final depot = DepotMemoire();
    final dans3 = DateTime.now().add(const Duration(days: 3));
    await depot.ecrire(AnnuaireController.cle, [
      Adresse(
        id: 'p',
        nom: 'Camille',
        type: TypeAdresse.personne,
        anniversaire: Anniversaire(dans3.day, dans3.month),
        idees: 'Un livre',
      ).toJson(),
    ]);
    await depot.ecrire(BibliothequeController.cle, [
      const Livre(id: 'l', titre: 'Le Camion').toJson(),
    ]);
    await lancer(tester, depot);
    expect(find.byKey(const Key('bientot-anniversaire-p')), findsOneWidget);
    expect(find.text('Idées : Un livre'), findsOneWidget);

    await toucher(tester, find.byKey(const Key('recherche-globale')));
    await tester.enterText(
      find.byKey(const Key('champ-recherche-globale')),
      'cam',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('resultat-p')), findsOneWidget);
    expect(find.byKey(const Key('resultat-l')), findsOneWidget);
    await toucher(tester, find.byKey(const Key('resultat-l')));
    expect(find.text('Modifier le livre'), findsOneWidget);
  });
}
