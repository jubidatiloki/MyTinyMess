import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_tiny_mess/app.dart';
import 'package:my_tiny_mess/data/depot.dart';
import 'package:my_tiny_mess/data/depot_synchronise.dart';
import 'package:my_tiny_mess/data/distant.dart';
import 'package:my_tiny_mess/data/recherche_produit.dart';
import 'package:my_tiny_mess/models/adresse.dart';
import 'package:my_tiny_mess/models/aliment.dart';
import 'package:my_tiny_mess/models/bouteille.dart';
import 'package:my_tiny_mess/models/recette.dart';
import 'package:my_tiny_mess/screens/modifications_screen.dart';
import 'package:my_tiny_mess/state/agenda_controller.dart';
import 'package:my_tiny_mess/state/annuaire_controller.dart';
import 'package:my_tiny_mess/state/categories_controller.dart';
import 'package:my_tiny_mess/state/cave_controller.dart';
import 'package:my_tiny_mess/state/frigo_controller.dart';
import 'package:my_tiny_mess/widgets/icones_aliments.dart';
import 'package:my_tiny_mess/widgets/page.dart';

const _boeuf = Recette(
  id: 'boeuf',
  nom: 'Bœuf bourguignon',
  ingredients: [
    Ingredient(nom: 'bœuf', quantite: '1 kg'),
    Ingredient(nom: 'champignons', quantite: '250 g'),
  ],
);

const _quiche = Recette(
  id: 'quiche',
  nom: 'Quiche lorraine',
  ingredients: [
    Ingredient(nom: 'lardons', quantite: '200 g'),
    Ingredient(nom: 'œufs', quantite: '3'),
  ],
);

/// Un seul vin connu en ligne.
class _Vins implements RechercheProduit {
  @override
  Future<InfosProduit?> chercher(String code) async => code == '3500610000001'
      ? const InfosProduit(
          code: '3500610000001',
          nom: 'Côtes du Rhône',
          marque: 'Guigal',
        )
      : null;
}

void main() {
  Future<void> lancer(WidgetTester tester, DepotMemoire depot) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MyTinyMessApp(
        depot: depot,
        chargerRecettesIntegrees: () async => [_boeuf, _quiche],
        partager: (_, _) async => true,
        rechercheProduit: _Vins(),
        scannerProduit: (_) async => '3500610000001',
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

  test(
    'catégories : Boissons ajoutée une fois aux listes existantes',
    () async {
      final depot = DepotMemoire();
      await depot.ecrire(CategoriesController.cle, [
        {'id': 'f', 'nom': 'Fromages'},
      ]);
      await depot.ecrire(CategoriesController.cleAjouts, [
        {'nom': 'Fromages'},
      ]);
      final c = CategoriesController(depot);
      await c.charger();
      expect(c.parNom('Boissons'), isNotNull);
      // Supprimée ensuite : elle ne revient pas.
      await c.supprimer(c.parNom('Boissons')!.id);
      final relu = CategoriesController(depot);
      await relu.charger();
      expect(relu.parNom('Boissons'), isNull);
    },
  );

  testWidgets('icônes dessinées : fromage et poisson', (tester) async {
    expect(styleCategorie('Fromages').dessin, DessinAliment.fromage);
    expect(styleCategorie('Poissons').dessin, DessinAliment.poisson);
    expect(styleCategorie('Boissons').dessin, isNull);
    await tester.pumpWidget(
      const MaterialApp(
        home: Row(
          children: [
            IconeCategorie('Fromages'),
            IconeCategorie('Poissons'),
            IconeCategorie('Boissons'),
          ],
        ),
      ),
    );
    expect(find.byKey(const Key('dessin-fromage')), findsOneWidget);
    expect(find.byKey(const Key('dessin-poisson')), findsOneWidget);
    expect(find.byIcon(styleCategorie('Boissons').icone), findsOneWidget);
  });

  testWidgets('menu de la semaine : récapitulatif, retrait, courses', (
    tester,
  ) async {
    final depot = DepotMemoire();
    await depot.ecrire(FrigoController.cle, [
      const Aliment(id: 'c', nom: 'Champignons', quantite: 1).toJson(),
    ]);
    await lancer(tester, depot);
    await ouvrirMenu(tester, 'agenda');
    await toucher(tester, find.byKey(const Key('proposer-menu')));
    expect(find.text('Menu de la semaine'), findsOneWidget);
    expect(find.text('Bœuf bourguignon'), findsWidgets);
    expect(find.text('Quiche lorraine'), findsWidgets);
    // Champignons dans le frigo : pas à acheter.
    expect(find.text('1 kg bœuf'), findsOneWidget);
    expect(find.text('250 g champignons'), findsNothing);
    expect(find.text('200 g lardons'), findsOneWidget);
    // On retire la quiche : ses ingrédients disparaissent des achats.
    await toucher(tester, find.byKey(const Key('retirer-repas-quiche')));
    expect(find.text('Quiche lorraine'), findsNothing);
    expect(find.text('200 g lardons'), findsNothing);
    await toucher(tester, find.byKey(const Key('valider-menu')));
    expect(find.textContaining('1 repas prévu'), findsOneWidget);
    expect(find.textContaining('1 article ajouté'), findsOneWidget);
    await toucher(tester, find.text('OK'));
    final prevus = await depot.lire(RepasController.cle);
    expect(prevus.single['recetteId'], 'boeuf');
    final courses = await depot.lire(CoursesController.cle);
    expect(courses.single['nom'], 'bœuf');
  });

  test('qui a modifié quoi : anciennes valeurs envoyées', () async {
    final distant = DistantMemoire();
    final depot = DepotSynchronise(DepotMemoire(), cles: ['aliments']);
    await depot.connecter(distant, reunir: true, auteur: 'Alice');
    await depot.ecrire('aliments', [
      const Aliment(id: 'x', nom: 'Lait', quantite: 2).toJson(),
    ]);
    await depot.ecrire('aliments', [
      const Aliment(id: 'x', nom: 'Lait', quantite: 3).toJson(),
    ]);
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    final enLigne = (await distant.lire('aliments')).single;
    expect(enLigne[champAvant], {'quantite': 2});
    final m = depot.dernieresModifications().single;
    expect(m.ajout, isFalse);
    expect(detailModification(m), 'quantité : 2 → 3');
    depot.deconnecter();
  });

  test('détail des modifications lisible', () {
    expect(
      champsModifies(
        {'id': 'a', 'nom': 'Lait', 'notes': 'x' * 80, 'coche': false},
        {'id': 'a', 'nom': 'Lait entier', 'notes': 'court', 'coche': true},
      ),
      {'nom': 'Lait', 'notes': '…', 'coche': false},
    );
    final m = Modification(
      cle: 'courses',
      element: const {'nom': 'Pain', 'coche': true, 'date': '2026-12-24'},
      par: 'Bob',
      le: DateTime(2026, 12, 8),
      avant: const {'coche': false, 'date': null, 'etiquettes': '…'},
    );
    expect(
      detailModification(m),
      'coché : non → oui · date : — → 24/12/2026 · étiquettes modifié',
    );
    expect(libelleChamp('dateAchat'), 'date achat');
    expect(libelleElement({'libelle': 'Pâtes'}), 'Pâtes');
  });

  testWidgets('cave : bouteille entamée dès l\'ajout', (tester) async {
    final depot = DepotMemoire();
    await lancer(tester, depot);
    await ouvrirMenu(tester, 'cave');
    await toucher(tester, find.byTooltip('Ajouter une bouteille'));
    await tester.enterText(find.byKey(const Key('champ-nom')), 'Chinon');
    final curseur = find.byKey(const Key('curseur-niveau'));
    await tester.ensureVisible(curseur);
    await tester.pumpAndSettle();
    await tester.tap(curseur);
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('texte-niveau'))).data,
      contains('50'),
    );
    await toucher(tester, find.byKey(const Key('bouton-enregistrer')));
    final b = Bouteille.fromJson((await depot.lire(CaveController.cle)).single);
    expect(b.quantite, 1);
    expect(b.niveau, 50);
  });

  testWidgets('cave : scanner une bouteille, puis la rescanner', (
    tester,
  ) async {
    final depot = DepotMemoire();
    await lancer(tester, depot);
    await ouvrirMenu(tester, 'cave');
    await toucher(tester, find.byKey(const Key('scanner')));
    await toucher(tester, find.byKey(const Key('scanner-un')));
    // Fiche pré-remplie avec ce qui a été trouvé en ligne.
    expect(find.text('Côtes du Rhône'), findsOneWidget);
    expect(find.text('Guigal'), findsOneWidget);
    await toucher(tester, find.byKey(const Key('bouton-enregistrer')));
    var b = Bouteille.fromJson((await depot.lire(CaveController.cle)).single);
    expect(b.codeBarres, '3500610000001');
    expect(b.quantite, 1);
    // Deuxième scan : une bouteille de plus, sans formulaire.
    await toucher(tester, find.byKey(const Key('scanner')));
    await toucher(tester, find.byKey(const Key('scanner-un')));
    expect(find.textContaining('2 en stock'), findsOneWidget);
    await toucher(tester, find.text('OK'));
    b = Bouteille.fromJson((await depot.lire(CaveController.cle)).single);
    expect(b.quantite, 2);
  });

  test('annuaire : sous-type d\'une personne', () {
    const a = Adresse(
      id: 'm',
      nom: 'Maman',
      type: TypeAdresse.personne,
      relation: RelationPersonne.famille,
    );
    final relu = Adresse.fromJson(a.toJson());
    expect(relu.relation, RelationPersonne.famille);
    expect(relu.typeComplet, 'Personne · Famille');
    expect(relu.avecFavori(true).relation, RelationPersonne.famille);
    expect(Adresse.fromJson({'id': 'x', 'relation': 'inconnu'}).relation, null);
  });

  testWidgets('annuaire : relation choisie, groupes repliables', (
    tester,
  ) async {
    final depot = DepotMemoire();
    await depot.ecrire(AnnuaireController.cle, [
      const Adresse(
        id: 'p',
        nom: 'Boulangerie',
        type: TypeAdresse.commerce,
      ).toJson(),
    ]);
    await lancer(tester, depot);
    await ouvrirMenu(tester, 'annuaire');
    await toucher(tester, find.byTooltip('Ajouter une adresse'));
    await tester.enterText(find.byKey(const Key('champ-adresse-nom')), 'Léa');
    await toucher(tester, find.byKey(const Key('champ-adresse-relation')));
    await toucher(tester, find.text('Collègue').last);
    await toucher(tester, find.byKey(const Key('bouton-enregistrer')));
    final lea = (await depot.lire(
      AnnuaireController.cle,
    )).firstWhere((e) => e['nom'] == 'Léa');
    expect(lea['relation'], 'collegue');
    expect(find.textContaining('Collègue'), findsOneWidget);

    // Replier les commerçants : la boulangerie disparaît, le titre reste.
    expect(find.byKey(const Key('adresse-p')), findsOneWidget);
    await toucher(tester, find.byKey(const Key('groupe-commerce')));
    expect(find.byKey(const Key('adresse-p')), findsNothing);
    expect(find.text('Commerçants (1)'), findsOneWidget);
    await toucher(tester, find.byKey(const Key('groupe-commerce')));
    expect(find.byKey(const Key('adresse-p')), findsOneWidget);
  });

  testWidgets('cartes compactes', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: CarteLigne(title: Text('Ligne'))),
      ),
    );
    expect(tester.widget<ListTile>(find.byType(ListTile)).dense, isTrue);
  });
}
