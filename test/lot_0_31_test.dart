import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_tiny_mess/app.dart';
import 'package:my_tiny_mess/data/cles.dart';
import 'package:my_tiny_mess/data/depot.dart';
import 'package:my_tiny_mess/data/recherche_isbn.dart';
import 'package:my_tiny_mess/data/recherche_produit.dart';
import 'package:my_tiny_mess/models/bouteille.dart';
import 'package:my_tiny_mess/models/courses_faites.dart';
import 'package:my_tiny_mess/models/livre.dart';
import 'package:my_tiny_mess/models/pense_bete.dart';
import 'package:my_tiny_mess/models/scan_serie.dart';
import 'package:my_tiny_mess/screens/bibliotheque/liste_livres_screen.dart';
import 'package:my_tiny_mess/state/agenda_controller.dart';
import 'package:my_tiny_mess/state/bazar_controller.dart';
import 'package:my_tiny_mess/state/bibliotheque_controller.dart';
import 'package:my_tiny_mess/state/cave_controller.dart';
import 'package:my_tiny_mess/state/cuisine.dart';
import 'package:my_tiny_mess/state/frigo_controller.dart';
import 'package:my_tiny_mess/state/historique_courses_controller.dart';
import 'package:my_tiny_mess/state/lieux_controller.dart';
import 'package:my_tiny_mess/state/pense_betes_controller.dart';
import 'package:my_tiny_mess/state/recettes_controller.dart';
import 'package:my_tiny_mess/state/types_bouteille_controller.dart';

const _petitPrince = '9780306406157';
const _inconnu = '9782070541270';
const _horsLigne = '9782253004226';

class _Isbn implements RechercheIsbn {
  @override
  Future<InfosLivre?> chercher(String isbn) async => switch (isbn) {
    _petitPrince => const InfosLivre(
      isbn: _petitPrince,
      titre: 'Le Petit Prince',
      auteur: 'Saint-Exupéry',
    ),
    _horsLigne => throw Exception('pas de réseau'),
    _ => null,
  };
}

class _Vins implements RechercheProduit {
  @override
  Future<InfosProduit?> chercher(String code) async => code == '3500610000001'
      ? const InfosProduit(code: '3500610000001', nom: 'Tariquet blanc')
      : null;
}

void main() {
  test('nouvelles listes enregistrées et synchronisées', () {
    for (final cle in [
      HistoriqueCoursesController.cle,
      PenseBetesController.cle,
    ]) {
      expect(clesDonnees, contains(cle));
      expect(clesSynchronisees, contains(cle));
    }
  });

  group('courses', () {
    var maintenant = DateTime(2026, 12, 22, 10);
    late DepotMemoire depot;
    late Cuisine c;

    setUp(() async {
      maintenant = DateTime(2026, 12, 22, 10);
      depot = DepotMemoire();
      await depot.ecrire(LieuxController.cle, [
        {'id': 'garage', 'nom': 'Garage', 'type': 'bazar'},
        {'id': 'frigo', 'nom': 'Frigo', 'type': 'frigo'},
        {'id': 'placard', 'nom': 'Placard', 'type': 'frigo'},
      ]);
      await depot.ecrire(FrigoController.cle, [
        {'id': 'lait', 'nom': 'Lait', 'quantite': 1, 'lieuId': 'frigo'},
      ]);
      await depot.ecrire(BazarController.cle, [
        {'id': 'piles', 'nom': 'Piles', 'quantite': 2, 'pretA': 'Léa'},
      ]);
      final lieux = LieuxController(depot);
      c = Cuisine(
        recettes: RecettesController(depot),
        frigo: FrigoController(depot, lieux: lieux),
        courses: CoursesController(depot),
        repas: RepasController(depot),
        evenements: EvenementsController(depot),
        bazar: BazarController(depot, lieux: lieux),
        historique: HistoriqueCoursesController(
          depot,
          maintenant: () => maintenant,
        ),
      );
      await lieux.charger();
      await c.frigo.charger();
      await c.bazar!.charger();
      await c.courses.charger();
      await c.historique!.charger();
    });

    Future<List<AchatRange>> acheter(
      Map<String, bool> articles, {
      String? quantite,
    }) async {
      for (final MapEntry(key: nom, value: objet) in articles.entries) {
        await c.courses.ajouter(nom, objet: objet, quantite: quantite);
      }
      for (final a in c.courses.elements) {
        await c.courses.basculer(a.id);
      }
      return c.rangerAchats();
    }

    test('objets dans le bazar, aliments dans le frigo', () async {
      final r = await acheter({
        'lait': false,
        'piles': true,
        'Ampoule': true,
      }, quantite: '4');
      expect(c.courses.elements, isEmpty);
      expect(c.frigo.elements.single.quantite, 2);
      final piles = c.bazar!.parId('piles')!;
      expect(piles.quantite, 6);
      expect(piles.pretA, 'Léa'); // le reste de la fiche ne change pas
      final ampoule = c.bazar!.elements.firstWhere((o) => o.nom == 'Ampoule');
      expect(ampoule.quantite, 4);
      expect(ampoule.lieuId, 'garage'); // seul emplacement possible
      expect(r.map((a) => (a.nom, a.objet, a.nouveau, a.lieu)), [
        ('lait', false, false, 'Frigo'),
        ('piles', true, false, null),
        ('Ampoule', true, true, 'Garage'),
      ]);
    });

    test('quantité avec une unité : un objet, précision en note', () async {
      await acheter({'Corde': true}, quantite: '3 m');
      final corde = c.bazar!.elements.last;
      expect(corde.quantite, 1);
      expect(corde.notes, 'Quantité : 3 m');
    });

    test('nom déjà connu du bazar : reconnu comme objet', () {
      expect(c.estObjetConnu('PILES'), isTrue);
      expect(c.estObjetConnu('Lait'), isFalse);
    });

    test('« objet » gardé en changeant la quantité ou en cochant', () async {
      await c.courses.ajouter('Vis', objet: true);
      final id = c.courses.elements.single.id;
      await c.courses.changerQuantite(id, '10');
      await c.courses.basculer(id);
      expect(c.courses.parId(id)!.objet, isTrue);
      await c.courses.changerSorte(id, objet: false);
      await c.courses.charger(); // relu depuis la base
      expect(c.courses.parId(id)!.objet, isFalse);
      expect(c.courses.parId(id)!.quantite, '10');
    });

    test('historique : deux dernières courses, rangements réunis', () async {
      await acheter({'Pain': false});
      maintenant = maintenant.add(const Duration(minutes: 30));
      await acheter({'Colle': true});
      // Mêmes courses, rangées en deux fois.
      expect(c.historique!.dernieres.single.achats.map((a) => a.nom), [
        'Pain',
        'Colle',
      ]);
      maintenant = maintenant.add(const Duration(days: 3));
      await acheter({'Riz': false});
      maintenant = maintenant.add(const Duration(days: 3));
      await acheter({'Sel': false});
      await c.historique!.charger();
      expect(c.historique!.elements, hasLength(2));
      expect(
        [for (final x in c.historique!.dernieres) x.achats.single.nom],
        ['Sel', 'Riz'],
      );
      // Rien de coché : rien à retenir.
      expect(await c.rangerAchats(), isEmpty);
      expect(c.historique!.dernieres.first.achats.single.nom, 'Sel');
    });
  });

  test('un code resté devant l\'appareil photo ne compte qu\'une fois', () {
    var t = DateTime(2026);
    final a = AntiRebond(maintenant: () => t);
    expect(a.nouveau('1'), isTrue);
    for (var i = 0; i < 10; i++) {
      t = t.add(const Duration(milliseconds: 500));
      expect(a.nouveau('1'), isFalse);
    }
    expect(a.nouveau('2'), isTrue);
    t = t.add(const Duration(seconds: 2));
    expect(a.nouveau('1'), isTrue); // retiré, puis présenté à nouveau
  });

  group('cave : bouteilles scannées', () {
    late CaveController cave;
    setUp(() async {
      final depot = DepotMemoire();
      await depot.ecrire(CaveController.cle, [
        const Bouteille(
          id: 'a',
          nom: 'Tariquet',
          codeBarres: '123',
          quantite: 2,
          niveau: 50,
          notes: 'Bon',
          emplacement: Emplacement(lieuId: 'casier', rangee: '1'),
        ).toJson(),
      ]);
      cave = CaveController(depot);
      await cave.charger();
    });

    test('même emplacement ou aucun : une de plus', () async {
      await cave.ajouterScannee('123', 'casier');
      await cave.ajouterScannee('123', null);
      expect(cave.elements.single.quantite, 4);
      expect(cave.elements.single.emplacement.rangee, '1');
      expect(await cave.ajouterScannee('999', null), isNull);
    });

    test(
      'autre emplacement : fiche copiée, l\'ancienne ne bouge pas',
      () async {
        final b = (await cave.ajouterScannee('123', 'armoire'))!;
        expect(cave.elements, hasLength(2));
        expect(cave.parId('a')!.quantite, 2);
        expect(cave.parId('a')!.emplacement.lieuId, 'casier');
        expect(
          (b.quantite, b.emplacement.lieuId, b.notes, b.niveau),
          (1, 'armoire', 'Bon', null),
        );
        await cave.annulerScan(b.id);
        expect(cave.elements.single.id, 'a');
      },
    );

    test('annuler ne compte pas une bouteille bue', () async {
      await cave.ajouterScannee('123', 'casier');
      await cave.annulerScan('a');
      expect(cave.elements.single.quantite, 2);
      expect(cave.vinsBus, isEmpty);
      expect(cave.elements.single.mouvements, isEmpty);
    });

    test('type deviné d\'après le nom', () async {
      final types = TypesBouteilleController(DepotMemoire());
      await types.charger();
      expect(types.deviner('Tariquet BLANC sec'), 'blanc');
      expect(types.deviner('Côtes de Provence rosé'), 'rose');
      expect(types.deviner('Champagne brut'), 'effervescent');
      expect(types.deviner('Madiran'), 'rouge');
    });
  });

  test('icône de livre en couleur, différente pour chaque avancement', () {
    final couleurs = {
      for (final s in StatutLecture.values) styleLecture(s).couleur,
    };
    expect(couleurs, hasLength(StatutLecture.values.length));
  });

  test('pense-bêtes : tri, lignes, relecture', () async {
    var t = DateTime(2026, 12, 1);
    final depot = DepotMemoire();
    final c = PenseBetesController(depot, maintenant: () => t);
    await c.charger();
    final valise = c
        .nouveau(TypePenseBete.aPreparer)
        .avec(titre: 'Valise', epingle: true);
    await c.enregistrer(valise);
    await c.ajouterLigne(valise.id, ' Chargeur ');
    await c.ajouterLigne(valise.id, '  ');
    t = DateTime(2026, 12, 2);
    final note = c.nouveau(TypePenseBete.note).avec(texte: 'Code 1234\nCave');
    await c.enregistrer(note);
    expect([for (final p in c.rechercher()) p.nom], ['Valise', 'Code 1234']);
    expect(c.epingles.single.id, valise.id);
    expect(c.rechercher(texte: 'chargeur').single.id, valise.id);
    expect(note.resume, 'Cave');

    final ligne = c.parId(valise.id)!.lignes.single;
    await c.basculerLigne(valise.id, ligne.id);
    await c.charger();
    expect(c.parId(valise.id)!.resume, '1 sur 1 prêt');
    await c.toutDecocher(valise.id);
    expect(c.parId(valise.id)!.nombreRestants, 1);
    await c.renommerLigne(valise.id, ligne.id, 'Câble');
    expect(c.parId(valise.id)!.lignes.single.texte, 'Câble');
    await c.supprimerLigne(valise.id, ligne.id);
    expect(c.parId(valise.id)!.lignes, isEmpty);
  });

  group('écrans', () {
    late ValueChanged<String> photo;

    Future<void> lancer(WidgetTester tester, DepotMemoire depot) async {
      tester.view.physicalSize = const Size(390, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MyTinyMessApp(
          depot: depot,
          chargerRecettesIntegrees: () async => const [],
          rechercheIsbn: _Isbn(),
          rechercheProduit: _Vins(),
          partager: (_, _) async => true,
          vueScanner: (onCode) {
            photo = onCode;
            return const Placeholder();
          },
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
      await toucher(tester, find.byKey(Key('menu-$section')));
    }

    Future<void> scanner(WidgetTester tester, String code) async {
      photo(code);
      await tester.pumpAndSettle();
    }

    testWidgets('livres à la suite : ajouté, déjà présent, non reconnu', (
      tester,
    ) async {
      final depot = DepotMemoire();
      await depot.ecrire(LieuxController.cle, [
        {'id': 's', 'nom': 'Salon', 'type': 'livres'},
        {'id': 'c', 'nom': 'Chambre', 'type': 'livres'},
      ]);
      await depot.ecrire(BibliothequeController.cle, [
        const Livre(
          id: 'souhait',
          titre: 'Dune',
          isbn: '9782266320481',
          statut: StatutLecture.souhait,
        ).toJson(),
      ]);
      await lancer(tester, depot);
      await ouvrirMenu(tester, 'bibliotheque');
      await toucher(tester, find.byKey(const Key('scanner')));
      await toucher(tester, find.byKey(const Key('scanner-plusieurs')));
      // Emplacement choisi une fois pour tous.
      await toucher(tester, find.byType(DropdownButtonFormField<String?>));
      await toucher(tester, find.text('Salon').last);

      await scanner(tester, _petitPrince);
      expect(find.text('1 livre ajouté'), findsOneWidget);
      expect(find.text('Saint-Exupéry · Salon'), findsOneWidget);
      await scanner(tester, _petitPrince);
      expect(find.textContaining('Déjà présent'), findsOneWidget);
      await scanner(tester, _inconnu);
      expect(find.textContaining('livre introuvable'), findsOneWidget);
      await scanner(tester, '3017620422003');
      expect(find.textContaining('pas un ISBN'), findsOneWidget);
      await scanner(tester, _horsLigne);
      expect(find.text('Réessayer'), findsOneWidget);
      // Le même code non reconnu ne s'empile pas.
      await scanner(tester, _inconnu);
      expect(
        find.text('1 livre ajouté · 1 déjà présent · 3 non reconnus'),
        findsOneWidget,
      );
      // Un souhait arrive : il quitte la liste de souhaits.
      await scanner(tester, '9782266320481');
      expect(find.textContaining('liste de souhaits'), findsOneWidget);

      var livres = [
        for (final l in await depot.lire(BibliothequeController.cle))
          Livre.fromJson(l),
      ];
      expect(livres, hasLength(2));
      expect(livres.every((l) => l.lieuId == 's'), isTrue);
      expect(livres.first.statut, StatutLecture.aLire);

      // Annulé : Dune redevient un souhait.
      await toucher(tester, find.byTooltip('Annuler cet ajout').first);
      livres = [
        for (final l in await depot.lire(BibliothequeController.cle))
          Livre.fromJson(l),
      ];
      expect(livres.first.estSouhait, isTrue);
      expect(livres.first.lieuId, isNull);

      // Non reconnu : complété à la main.
      await toucher(tester, find.text('Compléter à la main').first);
      await tester.enterText(find.byKey(const Key('champ-titre')), 'Rare');
      await toucher(tester, find.byKey(const Key('bouton-enregistrer')));
      expect(find.text('Rare'), findsOneWidget);
      expect(find.textContaining('2 livres ajoutés'), findsOneWidget);
    });

    testWidgets('bouteilles à la suite, codes tapés compris', (tester) async {
      final depot = DepotMemoire();
      await depot.ecrire(LieuxController.cle, [
        {'id': 'casier', 'nom': 'Casier', 'type': 'cave'},
      ]);
      await lancer(tester, depot);
      await ouvrirMenu(tester, 'cave');
      await toucher(tester, find.byKey(const Key('scanner')));
      await toucher(tester, find.byKey(const Key('scanner-plusieurs')));
      await scanner(tester, '3500610000001');
      expect(find.text('Blanc · 1 en stock · Casier'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('saisie-code')),
        '3500610000001',
      );
      await toucher(tester, find.byKey(const Key('valider-code')));
      expect(find.text('2 bouteilles ajoutées'), findsOneWidget);
      await scanner(tester, '3017620422003');
      expect(find.textContaining('bouteille introuvable'), findsOneWidget);
      await toucher(tester, find.byTooltip('Annuler cet ajout').first);
      final b = Bouteille.fromJson(
        (await depot.lire(CaveController.cle)).single,
      );
      expect(
        (b.quantite, b.emplacement.lieuId, b.typeId),
        (1, 'casier', 'blanc'),
      );
    });

    testWidgets('courses : objet ajouté, rangé, retrouvé dans l\'historique', (
      tester,
    ) async {
      final depot = DepotMemoire();
      await lancer(tester, depot);
      await ouvrirMenu(tester, 'courses');
      await tester.enterText(find.byKey(const Key('champ-article')), 'Pain');
      await toucher(tester, find.byTooltip('Ajouter à la liste'));
      await toucher(tester, find.text('Objet'));
      await tester.enterText(find.byKey(const Key('champ-article')), 'Ampoule');
      await toucher(tester, find.byTooltip('Ajouter à la liste'));
      expect(find.byKey(const Key('rayon-objets')), findsOneWidget);
      await toucher(tester, find.text('Pain'));
      await toucher(tester, find.text('Ampoule'));
      await toucher(tester, find.byKey(const Key('ranger-frigo')));
      expect(
        find.text(
          '1 article rangé dans le frigo, 1 objet rangé dans Mon bazar.',
        ),
        findsOneWidget,
      );
      await toucher(tester, find.text('OK'));
      expect((await depot.lire(BazarController.cle)).single['nom'], 'Ampoule');
      expect((await depot.lire(FrigoController.cle)).single['nom'], 'Pain');

      await toucher(tester, find.byKey(const Key('historique-courses')));
      expect(find.textContaining('2 articles'), findsOneWidget);
      expect(find.textContaining('Mon bazar ·'), findsOneWidget);
      await toucher(tester, find.text('Ampoule'));
      expect(find.text('Modifier l\'objet'), findsOneWidget);
    });

    testWidgets('bazar : un objet ajouté aux courses', (tester) async {
      final depot = DepotMemoire();
      await depot.ecrire(BazarController.cle, [
        {'id': 'piles', 'nom': 'Piles', 'quantite': 1},
      ]);
      await lancer(tester, depot);
      await ouvrirMenu(tester, 'bazar');
      await toucher(tester, find.byKey(const Key('courses-objet-piles')));
      final a = (await depot.lire(CoursesController.cle)).single;
      expect((a['nom'], a['objet']), ('Piles', true));
      expect(find.byTooltip('Déjà dans la liste de courses'), findsOneWidget);
    });

    testWidgets('pense-bêtes : liste cochée, épinglée ; note vide ignorée', (
      tester,
    ) async {
      final depot = DepotMemoire();
      await lancer(tester, depot);
      await ouvrirMenu(tester, 'penseBetes');
      // Note ouverte puis fermée sans rien écrire.
      await toucher(tester, find.byTooltip('Nouveau pense-bête'));
      await toucher(tester, find.byKey(const Key('nouveau-note')));
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(await depot.lire(PenseBetesController.cle), isEmpty);

      await toucher(tester, find.byTooltip('Nouveau pense-bête'));
      await toucher(tester, find.byKey(const Key('nouveau-aPreparer')));
      await tester.enterText(find.byKey(const Key('pense-titre')), 'Valise');
      for (final t in ['Passeport', 'Chargeur']) {
        await tester.enterText(
          find.byKey(const Key('pense-nouvelle-ligne')),
          t,
        );
        await toucher(tester, find.byKey(const Key('pense-ajouter-ligne')));
      }
      await toucher(tester, find.text('Passeport'));
      expect(find.text('1 sur 2 prêt'), findsOneWidget);
      await toucher(tester, find.byKey(const Key('epingler')));
      // Titre changé juste avant de quitter : enregistré.
      await tester.enterText(find.byKey(const Key('pense-titre')), 'Ski');
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      final p = PenseBete.fromJson(
        (await depot.lire(PenseBetesController.cle)).single,
      );
      expect((p.titre, p.epingle, p.nombreFaits), ('Ski', true, 1));

      await ouvrirMenu(tester, 'accueil');
      await toucher(tester, find.byKey(Key('epingle-${p.id}')));
      expect(find.text('Chargeur'), findsOneWidget);
      await toucher(tester, find.byTooltip('Supprimer'));
      await toucher(tester, find.text('Confirmer'));
      expect(await depot.lire(PenseBetesController.cle), isEmpty);
      expect(find.byKey(const Key('carte-pense-betes')), findsNothing);
    });
  });
}
