import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:my_tiny_mess/app.dart';
import 'package:my_tiny_mess/data/contacts.dart';
import 'package:my_tiny_mess/data/depot.dart';
import 'package:my_tiny_mess/data/recherche_produit.dart';
import 'package:my_tiny_mess/models/aliment.dart';
import 'package:my_tiny_mess/models/dates_annuelles.dart';
import 'package:my_tiny_mess/state/annuaire_controller.dart';
import 'package:my_tiny_mess/state/frigo_controller.dart';

/// Recherche de produit factice : un seul produit connu.
class _Produits implements RechercheProduit {
  @override
  Future<InfosProduit?> chercher(String code) async => code == '3254560000001'
      ? const InfosProduit(
          code: '3254560000001',
          nom: 'Lait demi-écrémé',
          marque: 'Lactel',
          contenance: '1 L',
        )
      : null;
}

void main() {
  test('Open Food Facts : lecture de la réponse', () async {
    expect(estCodeProduit('3254560000001'), isTrue);
    expect(estCodeProduit('12345'), isFalse);
    final p = lireProduitOpenFoodFacts('1', {
      'status': 1,
      'product': {
        'product_name': 'Milk',
        'product_name_fr': 'Lait',
        'brands': 'Lactel, Lactalis',
        'quantity': '1 L',
      },
    })!;
    expect(p.nom, 'Lait');
    expect(p.marque, 'Lactel');
    expect(p.contenance, '1 L');
    expect(lireProduitOpenFoodFacts('1', {'status': 0}), isNull);

    Uri? demande;
    final recherche = RechercheProduitOpenFoodFacts(
      client: MockClient((r) async {
        demande = r.url;
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'status': 1,
              'product': {'product_name': 'Comté'},
            }),
          ),
          200,
        );
      }),
    );
    expect((await recherche.chercher('3254560000001'))!.nom, 'Comté');
    expect(demande!.path, '/api/v2/product/3254560000001.json');
    expect(await recherche.chercher('abc'), isNull);
  });

  test('aliment : code-barres enregistré et retrouvé', () async {
    final frigo = FrigoController(DepotMemoire());
    await frigo.charger();
    await frigo.enregistrer(
      const Aliment(id: 'l', nom: 'Lait', codeBarres: '3254560000001'),
    );
    expect(frigo.parCodeBarres('3254560000001')!.id, 'l');
    expect(frigo.parCodeBarres('000'), isNull);
    final a = Aliment.fromJson(frigo.parId('l')!.toJson());
    expect(a.codeBarres, '3254560000001');
    expect(a.avecQuantite(3).codeBarres, '3254560000001');
  });

  Future<void> lancer(
    WidgetTester tester,
    DepotMemoire depot, {
    ChoisirContact? contact,
  }) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MyTinyMessApp(
        depot: depot,
        chargerRecettesIntegrees: () async => [],
        partager: (_, _) async => true,
        rechercheProduit: _Produits(),
        scannerProduit: (_) async => '3254560000001',
        choisirContact: contact,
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

  testWidgets('frigo : scanner un produit, puis le rescanner', (tester) async {
    final depot = DepotMemoire();
    await lancer(tester, depot);
    await ouvrirMenu(tester, 'frigo');
    await toucher(tester, find.byKey(const Key('scanner-produit')));
    // Fiche pré-remplie par Open Food Facts.
    expect(find.text('Lait demi-écrémé'), findsOneWidget);
    expect(find.text('Lactel'), findsOneWidget);
    await toucher(tester, find.byKey(const Key('bouton-enregistrer')));
    final enregistre = (await depot.lire(FrigoController.cle)).single;
    expect(enregistre['codeBarres'], '3254560000001');
    expect(enregistre['contenance'], '1 L');

    // Rescanné : reconnu, +1 sans repasser par la fiche.
    await toucher(tester, find.byKey(const Key('scanner-produit')));
    expect(find.textContaining('2 en stock'), findsOneWidget);
    await toucher(tester, find.text('OK'));
    expect((await depot.lire(FrigoController.cle)).single['quantite'], 2);
  });

  testWidgets('annuaire : importer une personne des contacts', (tester) async {
    final depot = DepotMemoire();
    await lancer(
      tester,
      depot,
      contact: () async => const ContactChoisi(
        nom: 'Camille Martin',
        telephone: '06 12 34 56 78',
        email: 'camille@example.com',
        anniversaire: Anniversaire(12, 3, 1985),
      ),
    );
    await ouvrirMenu(tester, 'annuaire');
    await toucher(tester, find.text('Ajouter une adresse'));
    await toucher(tester, find.byKey(const Key('importer-contact')));
    expect(find.text('Camille Martin'), findsOneWidget);
    expect(find.text('12/03/1985'), findsOneWidget);
    await toucher(tester, find.byKey(const Key('bouton-enregistrer')));
    final a = (await depot.lire(AnnuaireController.cle)).single;
    expect(a['telephone'], '06 12 34 56 78');
    expect(a['type'], 'personne');
  });

  testWidgets('annuaire : accès aux contacts refusé', (tester) async {
    await lancer(
      tester,
      DepotMemoire(),
      contact: () async => throw const AccesContactsRefuse(),
    );
    await ouvrirMenu(tester, 'annuaire');
    await toucher(tester, find.text('Ajouter une adresse'));
    await toucher(tester, find.byKey(const Key('importer-contact')));
    expect(find.textContaining('refusé'), findsOneWidget);
    await toucher(tester, find.text('OK'));
  });
}
