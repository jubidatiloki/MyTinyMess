import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:my_tiny_mess/app.dart';
import 'package:my_tiny_mess/data/cles.dart';
import 'package:my_tiny_mess/data/depot.dart';
import 'package:my_tiny_mess/data/distant.dart';
import 'package:my_tiny_mess/data/photos.dart';
import 'package:my_tiny_mess/models/agenda.dart';
import 'package:my_tiny_mess/models/contrainte.dart';
import 'package:my_tiny_mess/models/recette.dart';
import 'package:my_tiny_mess/screens/agenda/champ_rappels.dart';
import 'package:my_tiny_mess/screens/modifications_screen.dart';
import 'package:my_tiny_mess/state/agenda_controller.dart';
import 'package:my_tiny_mess/state/contraintes_controller.dart';
import 'package:my_tiny_mess/state/cuisine.dart';
import 'package:my_tiny_mess/state/frigo_controller.dart';
import 'package:my_tiny_mess/state/pense_betes_controller.dart';
import 'package:my_tiny_mess/state/rappels.dart';
import 'package:my_tiny_mess/state/recettes_controller.dart';

Uint8List _jpeg(int largeur, int hauteur) =>
    img.encodeJpg(img.Image(width: largeur, height: hauteur));

const _carbonara = Recette(
  id: 'int-carbonara',
  nom: 'Pâtes à la carbonara',
  source: SourceRecette.integree,
  ingredients: [
    Ingredient(nom: 'pâtes'),
    Ingredient(nom: 'lardons'),
    Ingredient(nom: 'œufs'),
  ],
);
const _ratatouille = Recette(
  id: 'int-ratatouille',
  nom: 'Ratatouille',
  source: SourceRecette.integree,
  ingredients: [
    Ingredient(nom: 'courgettes'),
    Ingredient(nom: 'tomates'),
  ],
);

void main() {
  Future<void> lancer(
    WidgetTester tester,
    DepotMemoire depot, {
    ChoisirPhoto? choisirPhoto,
  }) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MyTinyMessApp(
        depot: depot,
        chargerRecettesIntegrees: () async => const [_carbonara, _ratatouille],
        choisirPhoto: choisirPhoto ?? (_) async => null,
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

  group('événement sur plusieurs jours', () {
    final ski = Evenement(
      id: 's',
      titre: 'Week-end au ski',
      date: DateTime(2027, 1, 30),
      dateFin: DateTime(2027, 2, 1),
      heure: '18:00',
      type: TypeEvenement.activite,
    );

    test('présent chaque jour, avec l\'heure du début le premier jour', () {
      expect(ski.nombreJours, 3);
      expect(ski.tombeLe(DateTime(2027, 1, 29)), isFalse);
      for (final d in [
        DateTime(2027, 1, 30),
        DateTime(2027, 1, 31),
        DateTime(2027, 2, 1),
      ]) {
        expect(ski.tombeLe(d), isTrue);
      }
      expect(ski.tombeLe(DateTime(2027, 2, 2)), isFalse);
      expect(ski.heureLe(DateTime(2027, 1, 30)), '18:00');
      expect(ski.heureLe(DateTime(2027, 1, 31)), isNull);
      expect(ski.titreLe(DateTime(2027, 2, 1)), 'Week-end au ski (jour 3/3)');
    });

    test('répétition, changement d\'heure et enregistrement', () {
      // Du 27 au 29 mars 2027 : passage à l'heure d'été le 28.
      final e = Evenement.fromJson(
        jsonDecode(
              jsonEncode(
                Evenement(
                  id: 'e',
                  titre: 'Mer',
                  date: DateTime(2027, 3, 27),
                  dateFin: DateTime(2027, 3, 29),
                  repetition: Repetition.annee,
                  rappels: const [60, 1440],
                ).toJson(),
              ),
            )
            as Map<String, dynamic>,
      );
      expect(e.nombreJours, 3);
      expect(e.rappels, [60, 1440]);
      expect(e.rangLe(DateTime(2027, 3, 29)), 3);
      expect(e.rangLe(DateTime(2028, 3, 28)), 2);
      expect(e.tombeLe(DateTime(2028, 3, 30)), isFalse);
      // Cocher ne perd rien.
      expect(e.avecFait(true).dateFin, DateTime(2027, 3, 29));
      expect(e.avecFait(true).rappels, [60, 1440]);
    });

    test('ancien événement : un jour, rappel habituel', () {
      final e = Evenement.fromJson({
        'id': 'a',
        'titre': 'Dentiste',
        'date': '2026-12-14T00:00:00.000',
        'heure': '9:15',
      });
      expect(e.nombreJours, 1);
      expect(e.titreLe(e.date), 'Dentiste');
      expect(e.rappelsEffectifs, [30]);
    });
  });

  group('rappels d\'un événement', () {
    Future<List<Rappel>> rappels(Evenement e, DateTime maintenant) async {
      final evenements = EvenementsController(DepotMemoire());
      await evenements.enregistrer(e);
      return rappelsEvenements(maintenant: maintenant, evenements: evenements);
    }

    test('plusieurs rappels, même au-delà de deux semaines', () async {
      final e = Evenement(
        id: 'd',
        titre: 'Dentiste',
        date: DateTime(2026, 12, 21),
        heure: '9:15',
        type: TypeEvenement.rendezVous,
        rappels: const [0, 60, 1440, 10080],
      );
      // Le 5 : le rendez-vous est dans 16 jours, le rappel dans 9 jours.
      final tot = await rappels(e, DateTime(2026, 12, 5, 7));
      expect(tot.map((r) => r.quand), [DateTime(2026, 12, 14, 9, 15)]);
      expect(tot.single.titre, 'Rendez-vous le 21/12 à 9:15');
      final r = await rappels(e, DateTime(2026, 12, 15));
      expect(r.map((x) => x.quand), [
        DateTime(2026, 12, 20, 9, 15),
        DateTime(2026, 12, 21, 8, 15),
        DateTime(2026, 12, 21, 9, 15),
      ]);
      expect(r.first.titre, 'Rendez-vous demain à 9:15');
      expect(r.last.titre, 'Rendez-vous à 9:15');
      expect(r.map((x) => x.id).toSet(), hasLength(3));
    });

    test('sans heure : le jour et l\'heure choisis ; premier jour '
        'seulement', () async {
      final e = Evenement(
        id: 's',
        titre: 'Ski',
        date: DateTime(2026, 12, 21),
        dateFin: DateTime(2026, 12, 23),
        type: TypeEvenement.activite,
        rappels: const [-75, 810, 1440],
      );
      final r = await rappels(e, DateTime(2026, 12, 15));
      expect(r.map((x) => x.quand), [
        DateTime(2026, 12, 20, heureRappels),
        DateTime(2026, 12, 20, 18, 30),
        DateTime(2026, 12, 21, 9, 15),
      ]);
      expect(r.map((x) => x.titre), [
        'Activité demain',
        'Activité demain',
        'Activité aujourd\'hui',
      ]);
      final sansRappel = Evenement(
        id: 'x',
        titre: 'Ski',
        date: DateTime(2026, 12, 21),
      );
      expect(sansRappel.rappelsEffectifs, isEmpty);
    });

    test('heures et minutes : 1 h 30 avant', () async {
      final e = Evenement(
        id: 'r',
        titre: 'Dentiste',
        date: DateTime(2026, 12, 21),
        heure: '09:15',
        rappels: const [90, 1530],
      );
      final r = await rappels(e, DateTime(2026, 12, 15));
      expect(r.map((x) => x.quand), [
        DateTime(2026, 12, 20, 7, 45),
        DateTime(2026, 12, 21, 7, 45),
      ]);
    });

    test('libellés', () {
      expect([0, 30, 60, 1440, 2880, 10080, 20160].map(libelleRappel), [
        'À l\'heure du début',
        '30 min avant',
        '1 h avant',
        'La veille',
        '2 jours avant',
        '1 semaine avant',
        '2 semaines avant',
      ]);
      expect([65, 90, 1530, 1450].map(libelleRappel), [
        '1 h 05 avant',
        '1 h 30 avant',
        '1 jour 1 h 30 avant',
        '1 jour 10 min avant',
      ]);
      expect([-75, 0, 810, 1440, 2880, 10080].map(libelleRappelJour), [
        'Le jour même à 09:15',
        'Le jour même à 08:00',
        'La veille à 18:30',
        'La veille à 08:00',
        '2 jours avant à 08:00',
        '1 semaine avant à 08:00',
      ]);
    });
  });

  testWidgets('agenda : activité sur deux jours avec deux rappels', (
    tester,
  ) async {
    final depot = DepotMemoire();
    await lancer(tester, depot);
    await ouvrirMenu(tester, 'agenda');
    await toucher(tester, find.byTooltip('Ajouter à l\'agenda'));
    await toucher(tester, find.byKey(const Key('type-evenement-activite')));
    await tester.enterText(
      find.byKey(const Key('champ-titre-evenement')),
      'Ski',
    );
    await toucher(tester, find.byKey(const Key('plusieurs-jours')));
    expect(find.byKey(const Key('date-fin-evenement')), findsOneWidget);
    expect(find.text('Aucun rappel'), findsOneWidget);
    await toucher(tester, find.byKey(const Key('ajouter-rappel')));
    // Sans heure, pas de délai de moins d'un jour.
    expect(find.byKey(const Key('rappel-60')), findsNothing);
    await toucher(tester, find.byKey(const Key('rappel-1440')));
    await toucher(tester, find.byKey(const Key('ajouter-rappel')));
    await toucher(tester, find.byKey(const Key('rappel-autre')));
    await tester.enterText(find.byKey(const Key('delai-jours')), '3');
    await toucher(tester, find.byKey(const Key('valider-delai')));
    expect(find.text('2 rappels'), findsOneWidget);
    expect(find.text('3 jours avant à 08:00'), findsOneWidget);
    await toucher(tester, find.byKey(const Key('valider-evenement')));
    final e = Evenement.fromJson(
      (await depot.lire(EvenementsController.cle)).single,
    );
    expect(e.nombreJours, 2);
    expect(e.rappels, [1440, 3 * 1440]);
    expect(find.text('Ski (jour 1/2)'), findsOneWidget);

    // Un rappel retiré, un seul jour.
    await toucher(tester, find.text('Ski (jour 1/2)'));
    await toucher(
      tester,
      find.descendant(
        of: find.byKey(const Key('rappel-choisi-1440')),
        matching: find.byTooltip('Retirer ce rappel'),
      ),
    );
    await toucher(tester, find.byKey(const Key('plusieurs-jours')));
    await toucher(tester, find.byKey(const Key('valider-evenement')));
    final apres = Evenement.fromJson(
      (await depot.lire(EvenementsController.cle)).single,
    );
    expect(apres.nombreJours, 1);
    expect(apres.rappels, [3 * 1440]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('agenda : rappel en heures et minutes, puis modifié', (
    tester,
  ) async {
    final depot = DepotMemoire();
    await depot.ecrire(EvenementsController.cle, [
      Evenement(
        id: 'd',
        titre: 'Dentiste',
        date: jourDe(DateTime.now()),
        heure: '09:15',
        type: TypeEvenement.rendezVous,
      ).toJson(),
    ]);
    await lancer(tester, depot);
    await ouvrirMenu(tester, 'agenda');
    await tester.scrollUntilVisible(
      find.text('Dentiste'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await toucher(tester, find.text('Dentiste'));
    await toucher(tester, find.byKey(const Key('ajouter-rappel')));
    await toucher(tester, find.byKey(const Key('rappel-autre')));
    await toucher(tester, find.byKey(const Key('valider-delai')));
    expect(find.text('Indiquez un délai'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('delai-heures')), '1');
    await tester.enterText(find.byKey(const Key('delai-minutes')), '30');
    await toucher(tester, find.byKey(const Key('valider-delai')));
    expect(find.text('1 h 30 avant'), findsOneWidget);

    // Toucher un rappel le modifie.
    await toucher(tester, find.text('1 h 30 avant'));
    await tester.enterText(find.byKey(const Key('delai-minutes')), '45');
    await toucher(tester, find.byKey(const Key('valider-delai')));
    expect(find.text('1 h 30 avant'), findsNothing);
    expect(find.text('1 h 45 avant'), findsOneWidget);
    await toucher(tester, find.byKey(const Key('valider-evenement')));
    final e = Evenement.fromJson(
      (await depot.lire(EvenementsController.cle)).single,
    );
    expect(e.rappels, [30, 105]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('vue d\'ensemble : pense-bêtes épinglés tout en haut', (
    tester,
  ) async {
    final depot = DepotMemoire();
    await depot.ecrire(PenseBetesController.cle, [
      {'id': 'p', 'titre': 'Code du portail', 'epingle': true},
    ]);
    await lancer(tester, depot);
    final carte = tester.getRect(find.byKey(const Key('carte-pense-betes')));
    final tuile = tester.getRect(find.byKey(const Key('tuile-livres')));
    expect(carte.bottom, lessThan(tuile.top));
  });

  group('contraintes alimentaires', () {
    bool exclu(String ingredient, String aliment) =>
        contientAliment(ingredient, aliment);

    test('aliments exclus : familles, pluriels, faux amis', () {
      expect(exclu('champignons de Paris', 'Champignon'), isTrue);
      expect(exclu('saumon fumé', 'poisson'), isTrue);
      expect(exclu('pommes de terre', 'pomme'), isFalse);
      expect(exclu('compote de pommes', 'pomme'), isTrue);
      expect(exclu('pommes de terre', 'pommes de terre'), isTrue);
      expect(exclu('pommes', 'pommes de terre'), isFalse);
      expect(exclu('muscade', 'noix'), isFalse);
      expect(exclu('noix de coco', 'noix'), isFalse);
      expect(exclu('Mushrooms', 'champignons'), isTrue);
    });

    test('régimes : vrais et faux positifs', () {
      expect(Regime.sansLait.interdit('lait de coco'), isFalse);
      expect(Regime.sansLait.interdit('crème fraîche'), isTrue);
      expect(Regime.sansGluten.interdit('galettes de sarrasin'), isFalse);
      expect(Regime.sansGluten.interdit('pâte brisée'), isTrue);
      expect(Regime.sansGluten.interdit('sauce soja'), isTrue);
      expect(Regime.sansPorc.interdit('lardons de volaille'), isFalse);
      expect(Regime.vegetarien.interdit('lardons de volaille'), isTrue);
      expect(Regime.vegetarien.interdit('steak de soja'), isFalse);
      expect(Regime.sansAlcool.interdit('vinaigre de vin'), isFalse);
      expect(Regime.sansAlcool.interdit('vin blanc'), isTrue);
      expect(Regime.vegan.interdit('miel'), isTrue);
      expect(Regime.sansFruitsACoque.interdit('noix de muscade'), isFalse);
      expect(Regime.sansFruitsACoque.interdit('amandes'), isTrue);
    });

    test('carnet intégré : le régime végétarien suit les styles', () {
      final carnet = [
        for (final r
            in jsonDecode(File(RecettesController.fichier).readAsStringSync())
                as List)
          Recette.fromJson((r as Map).cast<String, dynamic>()),
      ];
      final c = Contrainte.regime(Regime.vegetarien);
      final sansViande = [
        for (final r in carnet)
          if (c.interditsDans(r).isEmpty) r,
      ];
      for (final r in carnet) {
        if (r.styles.contains(StyleRecette.vegetarien)) {
          expect(c.interditsDans(r), isEmpty, reason: r.nom);
        }
      }
      // Aucun plat de viande ou de poisson oublié.
      expect(
        sansViande
            .where((r) => !r.styles.contains(StyleRecette.vegetarien))
            .map((r) => r.nom),
        ['Soupe à l\'oignon gratinée'],
      );
    });

    test('recettes écartées des propositions et du menu', () async {
      final depot = DepotMemoire();
      final contraintes = ContraintesController(depot);
      final frigo = FrigoController(depot);
      await depot.ecrire(FrigoController.cle, [
        {'id': 't', 'nom': 'Tomates', 'quantite': 1},
        {'id': 'o', 'nom': 'Œufs', 'quantite': 6},
      ]);
      final recettes = RecettesController(
        depot,
        contraintes: contraintes,
        chargerIntegrees: () async => const [_carbonara, _ratatouille],
      );
      await frigo.charger();
      await recettes.charger();
      final cuisine = Cuisine(
        recettes: recettes,
        frigo: frigo,
        courses: CoursesController(depot),
        repas: RepasController(depot),
        evenements: EvenementsController(depot),
      );
      expect(recettes.suggestions(frigo.elements), hasLength(2));
      var annonces = 0;
      recettes.addListener(() => annonces++);
      await contraintes.changerRegime(Regime.vegetarien, true);
      expect(annonces, 1);
      expect(recettes.suggestions(frigo.elements).map((s) => s.recette.id), [
        'int-ratatouille',
      ]);
      expect(
        recettes.suggestions(frigo.elements, sansContraintes: true),
        hasLength(2),
      );
      final menu = cuisine.candidatsMenu(DateTime(2026, 12, 21));
      expect(menu.map((r) => r.id), ['int-ratatouille']);
      expect(recettes.conflits(_carbonara).single.ingredients, ['lardons']);

      // Un même aliment une seule fois ; un nom vide est refusé.
      expect(await contraintes.exclure('Tomates'), isTrue);
      expect(await contraintes.exclure('tomate'), isTrue);
      expect(await contraintes.exclure('  '), isFalse);
      expect(contraintes.exclus, hasLength(1));
      expect(contraintes.resume, 'Végétarien, sans tomate');
      expect(recettes.convient(_ratatouille), isFalse);
    });

    test('contrainte d\'une version plus récente : gardée, sans effet', () {
      final json = {'id': 'regime-futur', 'nom': 'Futur', 'regime': 'futur'};
      final c = Contrainte.fromJson(json);
      expect(c.interditsDans(_carbonara), isEmpty);
      expect(c.toJson(), json);
    });
  });

  testWidgets('recettes : contraintes modifiables, recettes masquées', (
    tester,
  ) async {
    final depot = DepotMemoire();
    await lancer(tester, depot);
    await ouvrirMenu(tester, 'recettes');
    await toucher(tester, find.text('Carnet'));
    expect(find.text('Pâtes à la carbonara'), findsOneWidget);
    await toucher(tester, find.byKey(const Key('contraintes-recettes')));
    await tester.enterText(find.byKey(const Key('champ-exclure')), 'Lardons');
    await toucher(tester, find.byKey(const Key('valider-exclure')));
    await tester.drag(find.byType(ListView).last, const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(find.text('1 recette masquée sur 2'), findsOneWidget);
    expect(
      (await depot.lire(ContraintesController.cle)).single['aliment'],
      'Lardons',
    );
    await toucher(tester, find.byType(BackButton));
    expect(find.text('Sans lardons'), findsOneWidget);
    expect(find.text('Pâtes à la carbonara'), findsNothing);
    expect(find.text('Ratatouille'), findsOneWidget);

    // « Tout voir » : la recette revient, avec l'ingrédient en cause.
    await toucher(tester, find.byKey(const Key('montrer-masquees')));
    expect(find.textContaining('Contient : lardons'), findsOneWidget);
    await toucher(tester, find.text('Pâtes à la carbonara'));
    expect(find.byKey(const Key('recette-interdite')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('préférences : contraintes alimentaires', (tester) async {
    final depot = DepotMemoire();
    await lancer(tester, depot);
    await ouvrirMenu(tester, 'preferences');
    await tester.scrollUntilVisible(
      find.byKey(const Key('pref-contraintes')),
      200,
    );
    await toucher(tester, find.byKey(const Key('pref-contraintes')));
    await toucher(tester, find.byKey(const Key('regime-sansPorc')));
    await toucher(tester, find.byType(BackButton));
    expect(find.text('Sans porc'), findsOneWidget);
  });

  group('photos', () {
    test('réduite, à l\'endroit et sans le lieu de la prise de vue', () {
      final brute = img.Image(width: 3000, height: 2000);
      brute.exif.imageIfd.orientation = 6; // photo tournée
      brute.exif.gpsIfd['GPSLatitudeRef'] = img.IfdValueAscii('N');
      final entree = img.encodeJpg(brute);
      expect(img.decodeJpg(entree)!.exif.gpsIfd.isEmpty, isFalse);
      final sortie = reduirePhoto(entree);
      final lue = img.decodeJpg(sortie)!;
      expect((lue.width, lue.height), (800, 1200));
      expect(lue.exif.gpsIfd.isEmpty, isTrue);
      expect(sortie.length, lessThanOrEqualTo(poidsMaxPhoto));
    });

    test('petite image gardée à sa taille ; fichier illisible refusé', () {
      final lue = img.decodeJpg(reduirePhoto(_jpeg(300, 200)))!;
      expect((lue.width, lue.height), (300, 200));
      expect(
        () => reduirePhoto(Uint8List.fromList(utf8.encode('pas une image'))),
        throwsA(isA<PhotoIllisible>()),
      );
    });

    test('enregistrée à part, retirée avec la recette', () async {
      final depot = DepotMemoire();
      Future<RecettesController> ouvrir() async {
        final c = RecettesController(
          depot,
          chargerIntegrees: () async => const [_carbonara],
        );
        await c.charger();
        return c;
      }

      final c = await ouvrir();
      const perso = Recette(id: 'p', nom: 'Ma soupe');
      await c.enregistrer(perso);
      final photo = _jpeg(20, 10);
      await c.definirPhoto(perso, photo);
      await c.definirPhoto(_carbonara, photo);
      final relu = await ouvrir();
      expect(relu.photo('p'), photo);
      expect(relu.photo('int-carbonara'), photo);
      await relu.supprimer('p');
      expect(relu.photo('p'), isNull);
      expect(await depot.lire(RecettesController.clePhotos), hasLength(1));
    });

    test('synchronisées, par lots limités en taille', () {
      for (final cle in [
        RecettesController.clePhotos,
        ContraintesController.cle,
      ]) {
        expect(clesDonnees, contains(cle));
        expect(clesSynchronisees, contains(cle));
        expect(nomsListes, contains(cle));
      }
      final elements = [
        for (var i = 0; i < 10; i++) {'id': '$i', 'image': 'x' * 400},
      ];
      final lots = enLots(elements, taille: 1000);
      expect(lots.map((l) => l.length), everyElement(2));
      expect(lots.expand((l) => l), elements);
      expect(enLots(elements, nombre: 4).map((l) => l.length), [4, 4, 2]);
      expect(enLots(const []), isEmpty);
      // Un élément trop gros part seul.
      expect(enLots(elements, taille: 10), hasLength(10));
    });
  });

  testWidgets('recette : photo de l\'appareil, puis retirée', (tester) async {
    final depot = DepotMemoire();
    final demandes = <SourcePhoto>[];
    final photo = _jpeg(20, 10);
    await lancer(
      tester,
      depot,
      choisirPhoto: (s) async {
        demandes.add(s);
        return photo;
      },
    );
    await ouvrirMenu(tester, 'recettes');
    await toucher(tester, find.text('Carnet'));
    await toucher(tester, find.text('Ratatouille'));
    expect(find.text('Ajouter une photo'), findsOneWidget);
    await toucher(tester, find.byKey(const Key('photo-recette')));
    expect(find.byKey(const Key('photo-retirer')), findsNothing);
    await toucher(tester, find.byKey(const Key('photo-appareil')));
    expect(demandes, [SourcePhoto.appareil]);
    expect(find.byKey(const Key('photo-int-ratatouille')), findsOneWidget);
    expect(
      (await depot.lire(RecettesController.clePhotos)).single['image'],
      base64Encode(photo),
    );
    await toucher(tester, find.byKey(const Key('photo-recette')));
    await toucher(tester, find.byKey(const Key('photo-retirer')));
    expect(await depot.lire(RecettesController.clePhotos), isEmpty);
  });

  testWidgets('nouvelle recette : photo de la galerie, image illisible '
      'signalée', (tester) async {
    final depot = DepotMemoire();
    var illisible = true;
    await lancer(
      tester,
      depot,
      choisirPhoto: (s) async =>
          illisible ? throw const PhotoIllisible() : _jpeg(20, 10),
    );
    await ouvrirMenu(tester, 'recettes');
    await toucher(tester, find.byTooltip('Ajouter une recette'));
    await tester.enterText(
      find.byKey(const Key('champ-nom-recette')),
      'Ma soupe',
    );
    await toucher(tester, find.byKey(const Key('photo-recette')));
    await toucher(tester, find.byKey(const Key('photo-galerie')));
    expect(find.textContaining('ne peut pas être lue'), findsOneWidget);
    await toucher(tester, find.text('OK'));
    illisible = false;
    await toucher(tester, find.byKey(const Key('photo-recette')));
    await toucher(tester, find.byKey(const Key('photo-galerie')));
    expect(find.text('Changer la photo'), findsOneWidget);
    // Rien n'est écrit avant l'enregistrement de la recette.
    expect(await depot.lire(RecettesController.clePhotos), isEmpty);
    await toucher(tester, find.byKey(const Key('bouton-enregistrer')));
    final recette = (await depot.lire(RecettesController.cle)).single;
    final enregistree = (await depot.lire(RecettesController.clePhotos)).single;
    expect(enregistree['id'], recette['id']);
  });
}
