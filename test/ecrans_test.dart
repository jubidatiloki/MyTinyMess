import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_tiny_mess/app.dart';
import 'package:my_tiny_mess/data/depot.dart';
import 'package:my_tiny_mess/data/recherche_isbn.dart';
import 'package:my_tiny_mess/data/recherche_recettes.dart';
import 'package:my_tiny_mess/models/recette.dart';
import 'package:my_tiny_mess/models/aliment.dart';
import 'package:my_tiny_mess/models/bouteille.dart';
import 'package:my_tiny_mess/models/livre.dart';
import 'package:my_tiny_mess/models/section.dart';
import 'package:my_tiny_mess/models/type_bouteille.dart';
import 'package:my_tiny_mess/state/bibliotheque_controller.dart';
import 'package:my_tiny_mess/state/cave_controller.dart';
import 'package:my_tiny_mess/state/preferences_controller.dart';
import 'package:my_tiny_mess/widgets/icone_app.dart';

/// Recherche par ISBN simulée (pas d'Internet dans les tests).
/// Recherche de recettes en ligne simulée.
class _RecettesEnLigneFausses implements RechercheRecettes {
  @override
  Future<List<Recette>> chercher(String texte) async => [
    const Recette(
      id: 'mealdb-1',
      nom: 'Teriyaki Chicken',
      ingredients: [Ingredient(nom: 'Chicken')],
      etapes: 'Cook.',
      source: SourceRecette.enLigne,
    ),
  ];
}

class _RechercheFausse implements RechercheIsbn {
  @override
  Future<InfosLivre?> chercher(String isbn) async => isbn == _isbnConnu
      ? const InfosLivre(
          isbn: _isbnConnu,
          titre: 'Le Petit Prince',
          auteur: 'Antoine de Saint-Exupéry',
          annee: 1943,
          serie: 'Saint-Ex',
          tome: 3,
        )
      : null;
}

const _isbnConnu = '9780306406157';

void main() {
  Future<DepotMemoire> lancer(WidgetTester tester, [DepotMemoire? d]) async {
    final depot = d ?? DepotMemoire();
    await tester.pumpWidget(
      MyTinyMessApp(
        depot: depot,
        rechercheIsbn: _RechercheFausse(),
        // « Appareil photo » simulé : lit toujours le même code-barres.
        scannerIsbn: (_) async => _isbnConnu,
        rechercheRecettes: _RecettesEnLigneFausses(),
        // Carnet intégré lu tout de suite (le vrai fichier de l'appli).
        chargerRecettesIntegrees: () async => [
          for (final r
              in jsonDecode(
                    File('assets/data/recettes.json').readAsStringSync(),
                  )
                  as List)
            Recette.fromJson(
              (r as Map).cast<String, dynamic>(),
              source: SourceRecette.integree,
            ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    return depot;
  }

  /// Choisit une rubrique dans le menu latéral (en l'ouvrant avec ☰ s'il
  /// n'est pas fixé à gauche).
  Future<void> ouvrir(WidgetTester tester, Section section) async {
    final burger = find.byIcon(Icons.menu);
    if (burger.evaluate().isNotEmpty) {
      await tester.tap(burger);
      await tester.pumpAndSettle();
    }
    // Le menu est long : on fait défiler jusqu'à la rubrique si besoin.
    final rubrique = find.byKey(Key('menu-${section.name}'));
    if (rubrique.evaluate().isEmpty) {
      final liste = find
          .descendant(
            of: find.byType(Drawer),
            matching: find.byType(Scrollable),
          )
          .first;
      // Remonte en haut du menu, puis descend jusqu'à la rubrique.
      await tester.drag(liste, const Offset(0, 1000));
      await tester.pumpAndSettle();
      if (rubrique.evaluate().isEmpty) {
        await tester.scrollUntilVisible(rubrique, 60, scrollable: liste);
      }
    } else {
      await tester.ensureVisible(rubrique);
    }
    await tester.pumpAndSettle();
    await tester.tap(rubrique);
    await tester.pumpAndSettle();
  }

  /// Simule un écran de téléphone (le menu n'est alors jamais fixé).
  void ecranTelephone(WidgetTester tester) {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('au démarrage : vue d\'ensemble avec compteurs à zéro', (
    tester,
  ) async {
    await lancer(tester);
    expect(find.widgetWithText(AppBar, 'Vue d\'ensemble'), findsOneWidget);
    expect(find.text('livre'), findsOneWidget);
    expect(find.text('bouteille'), findsOneWidget);
    expect(find.text('aliment'), findsOneWidget);
    expect(find.text('objet'), findsOneWidget);
    // Logo de l'application (l'étagère) en haut du menu.
    expect(find.byType(IconeApp), findsOneWidget);
    expect(find.text('0'), findsNWidgets(5));
  });

  testWidgets('vue d\'ensemble : compteurs et accès par les tuiles', (
    tester,
  ) async {
    final depot = DepotMemoire();
    final biblio = BibliothequeController(depot);
    await biblio.charger();
    await biblio.enregistrer(const Livre(id: '1', titre: 'Dune'));
    await biblio.enregistrer(const Livre(id: '2', titre: 'Zadig'));
    final cave = CaveController(depot);
    await cave.charger();
    await cave.enregistrer(const Bouteille(id: 'b', nom: 'Chinon').ajouter(5));

    await lancer(tester, depot);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('livres'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('bouteilles'), findsOneWidget);

    await tester.tap(find.byKey(const Key('tuile-bouteilles')));
    await tester.pumpAndSettle();
    expect(find.text('5 bouteilles'), findsOneWidget);
  });

  testWidgets('menu latéral : toutes les rubriques s\'ouvrent', (tester) async {
    await lancer(tester);
    await ouvrir(tester, Section.bibliotheque);
    expect(find.textContaining('Aucun livre'), findsOneWidget);
    await ouvrir(tester, Section.bazar);
    expect(find.textContaining('Rien dans le bazar'), findsOneWidget);
    expect(find.text('Contact'), findsNothing); // rubrique retirée
    await ouvrir(tester, Section.aPropos);
    expect(find.text('My Tiny Mess'), findsWidgets);
    await ouvrir(tester, Section.accueil);
    expect(find.byKey(const Key('tuile-livres')), findsOneWidget);
  });

  testWidgets('menu latéral fixe sur grand écran, désactivable', (
    tester,
  ) async {
    await lancer(tester); // écran de test : 800 px de large
    // Ouvert par défaut : visible sans bouton ☰.
    expect(find.byKey(const Key('menu-cave')), findsOneWidget);
    expect(find.byIcon(Icons.menu), findsNothing);

    await ouvrir(tester, Section.preferences);
    final fixe = find.byKey(const Key('pref-menu-fixe'));
    await tester.scrollUntilVisible(
      fixe,
      80,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(fixe);
    await tester.pumpAndSettle();
    await tester.tap(fixe);
    await tester.pumpAndSettle();
    // Menu replié : il revient derrière le bouton ☰.
    expect(find.byKey(const Key('menu-cave')), findsNothing);
    expect(find.byIcon(Icons.menu), findsOneWidget);
    await ouvrir(tester, Section.cave);
    expect(find.text('0 bouteille'), findsOneWidget);
  });

  testWidgets('sur téléphone, le menu s\'ouvre avec ☰', (tester) async {
    ecranTelephone(tester);
    await lancer(tester);
    expect(find.byKey(const Key('menu-cave')), findsNothing);
    await ouvrir(tester, Section.bibliotheque);
    expect(find.widgetWithText(AppBar, 'Ma bibliothèque'), findsOneWidget);
  });

  testWidgets('bibliothèque : créer des emplacements et y ranger un livre', (
    tester,
  ) async {
    final depot = await lancer(tester);
    await ouvrir(tester, Section.bibliotheque);

    // Écran des emplacements : « Salon », puis « Étagère 1 » dedans.
    await tester.tap(find.byTooltip('Emplacements'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ajouter un emplacement'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('champ-nom-lieu')), 'Salon');
    await tester.tap(find.byKey(const Key('valider-lieu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ajouter dedans'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('champ-nom-lieu')),
      'Étagère 1',
    );
    await tester.tap(find.byKey(const Key('valider-lieu')));
    await tester.pumpAndSettle();
    expect(find.text('Salon'), findsOneWidget);
    expect(find.text('Étagère 1'), findsOneWidget);
    // Le bouton de la bibliothèque a ouvert la rubrique « Emplacements ».
    expect(find.widgetWithText(AppBar, 'Emplacements'), findsOneWidget);
    await ouvrir(tester, Section.bibliotheque);

    // Nouveau livre rangé sur l'étagère.
    await tester.tap(find.byTooltip('Ajouter un livre'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('champ-titre')), 'Dune');
    await tester.scrollUntilVisible(
      find.byKey(const Key('champ-lieu')),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Aucun'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aucun'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Étagère 1').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('bouton-enregistrer')));
    await tester.pumpAndSettle();

    expect(find.text('Salon › Étagère 1'), findsOneWidget);
    final livre = Livre.fromJson((await depot.lire('livres')).single);
    expect(livre.lieuId, isNotNull);

    // Filtre par emplacement : le salon contient l'étagère, donc le livre.
    await tester.tap(find.byKey(const Key('filtre-lieu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salon').last);
    await tester.pumpAndSettle();
    expect(find.text('Dune'), findsOneWidget);

    // Vue d'ensemble : chaque emplacement avec son nombre de livres.
    await ouvrir(tester, Section.accueil);
    final salon = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('resume-lieu-') &&
          !(w.key! as ValueKey<String>).value.startsWith('resume-lieu-aucun'),
    );
    expect(salon, findsNWidgets(2));
    expect(
      find.descendant(of: salon.first, matching: find.text('1')),
      findsOneWidget,
    );
    expect(find.text('Sans emplacement'), findsNothing);
  });

  testWidgets('emplacements : modifier et supprimer depuis le menu', (
    tester,
  ) async {
    await lancer(tester);
    await ouvrir(tester, Section.emplacements);
    expect(find.textContaining('Aucun emplacement'), findsNWidgets(3));

    await tester.tap(find.byTooltip('Ajouter un emplacement'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('champ-nom-lieu')), 'Garage');
    await tester.tap(find.byKey(const Key('valider-lieu')));
    await tester.pumpAndSettle();
    expect(find.text('Vide'), findsOneWidget);

    await tester.tap(find.byTooltip('Modifier'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('champ-nom-lieu')), 'Cellier');
    await tester.tap(find.byKey(const Key('valider-lieu')));
    await tester.pumpAndSettle();
    expect(find.text('Cellier'), findsOneWidget);
    expect(find.text('Garage'), findsNothing);

    await tester.tap(find.byTooltip('Supprimer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmer'));
    await tester.pumpAndSettle();
    expect(find.text('Cellier'), findsNothing);
    expect(find.textContaining('Aucun emplacement'), findsNWidgets(3));

    // Un emplacement pour la cave ne s'affiche que du côté cave.
    await tester.tap(find.byKey(const Key('ajouter-lieu-cave')));
    await tester.pumpAndSettle();
    expect(find.text('Pour les bouteilles'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('champ-nom-lieu')), 'Cellier');
    await tester.tap(find.byKey(const Key('valider-lieu')));
    await tester.pumpAndSettle();
    expect(find.text('Aucun emplacement pour les livres'), findsOneWidget);
    expect(find.text('Cellier'), findsOneWidget);

    await ouvrir(tester, Section.bibliotheque);
    await tester.tap(find.byTooltip('Ajouter un livre'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('champ-lieu')),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Aucun — créez-en un avec +'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await ouvrir(tester, Section.cave);
    await tester.tap(find.byTooltip('Ajouter une bouteille'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('champ-lieu')),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Aucun — créez-en un avec +'), findsNothing);
  });

  testWidgets('liste de souhaits : sans emplacement, à part des livres', (
    tester,
  ) async {
    final depot = await lancer(tester);
    await ouvrir(tester, Section.bibliotheque);
    await tester.tap(find.byTooltip('Ajouter un livre'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('champ-titre')), 'Hypérion');
    expect(find.byKey(const Key('champ-lieu')), findsOneWidget);
    await tester.tap(find.byKey(const Key('champ-lecture')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Liste de souhaits').last);
    await tester.pumpAndSettle();
    // Pas encore chez moi : ni emplacement, ni prêt.
    expect(find.byKey(const Key('champ-lieu')), findsNothing);
    expect(find.byKey(const Key('champ-possession')), findsNothing);
    await tester.tap(find.byKey(const Key('bouton-enregistrer')));
    await tester.pumpAndSettle();

    expect(find.text('Hypérion'), findsNothing); // filtre « Tous »
    expect(find.text('0 livre · 1 en liste de souhaits'), findsOneWidget);
    await tester.ensureVisible(find.text('Liste de souhaits'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Liste de souhaits'));
    await tester.pumpAndSettle();
    expect(find.text('Hypérion'), findsOneWidget);
    final livre = Livre.fromJson((await depot.lire('livres')).single);
    expect(livre.statut, StatutLecture.souhait);
  });

  testWidgets('préférences : thème clair et écran d\'ouverture enregistrés', (
    tester,
  ) async {
    final depot = await lancer(tester);
    ThemeMode modeActuel() =>
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode!;
    expect(modeActuel(), ThemeMode.dark); // sombre par défaut

    await ouvrir(tester, Section.preferences);
    await tester.tap(find.byKey(const Key('theme-clair')));
    await tester.pumpAndSettle();
    expect(modeActuel(), ThemeMode.light);

    await tester.scrollUntilVisible(
      find.byKey(const Key('pref-demarrage')),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(find.byKey(const Key('pref-demarrage')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pref-demarrage')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ma cave').last);
    await tester.pumpAndSettle();

    // Relu par un nouveau contrôleur : c'est bien enregistré.
    final relu = PreferencesController(depot);
    await relu.charger();
    expect(relu.theme, ChoixTheme.clair);
    expect(relu.ecranDemarrage, Section.cave);
  });

  testWidgets('ajouter un livre prêté avec des notes', (tester) async {
    final depot = await lancer(tester);
    await ouvrir(tester, Section.bibliotheque);

    await tester.tap(find.byTooltip('Ajouter un livre'));
    await tester.pumpAndSettle();

    // Le titre est obligatoire.
    await tester.tap(find.byKey(const Key('bouton-enregistrer')));
    await tester.pumpAndSettle();
    expect(find.text('Le titre est obligatoire'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('champ-titre')), 'Dune');
    await tester.enterText(find.byKey(const Key('champ-auteur')), 'Herbert');

    await tester.scrollUntilVisible(
      find.byKey(const Key('champ-possession')),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byKey(const Key('champ-possession')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('champ-possession')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Prêté').last);
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('champ-personne')), 'Julie');
    await tester.scrollUntilVisible(
      find.byKey(const Key('champ-notes')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(find.byKey(const Key('champ-notes')), 'Génial');
    await tester.tap(find.byKey(const Key('bouton-enregistrer')));
    await tester.pumpAndSettle();

    expect(find.text('Dune'), findsOneWidget);
    expect(find.text('Prêté à Julie'), findsOneWidget);

    final enregistre = Livre.fromJson((await depot.lire('livres')).single);
    expect(enregistre.notes, 'Génial');
    expect(enregistre.possession, Possession.prete);
    expect(enregistre.datePret, isNotNull);
  });

  testWidgets('cave : ajouter une bouteille, puis + et -', (tester) async {
    await lancer(tester);
    await ouvrir(tester, Section.cave);
    expect(find.text('0 bouteille'), findsOneWidget);

    await tester.tap(find.byTooltip('Ajouter une bouteille'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('champ-nom')), 'Chinon');
    await tester.enterText(find.byKey(const Key('champ-millesime')), '2020');
    await tester.enterText(find.byKey(const Key('champ-quantite')), '3');
    // Emplacement créé directement depuis le formulaire (bouton à côté).
    await tester.scrollUntilVisible(
      find.byKey(const Key('champ-rangee')),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byTooltip('Nouvel emplacement'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('champ-nom-lieu')), 'Cellier');
    await tester.tap(find.byKey(const Key('valider-lieu')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('champ-rangee')), '2');
    await tester.tap(find.byKey(const Key('bouton-enregistrer')));
    await tester.pumpAndSettle();

    expect(find.text('Chinon 2020'), findsOneWidget);
    expect(find.text('Cellier · rangée 2'), findsOneWidget);
    expect(find.text('3 bouteilles'), findsOneWidget);

    await tester.tap(find.byTooltip('Retirer 1 du stock'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Retirer 1 du stock'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ajouter 1 au stock'));
    await tester.pumpAndSettle();
    expect(find.text('2 bouteilles'), findsOneWidget);

    // L'historique est visible dans la fiche.
    await tester.tap(find.text('Chinon 2020'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Historique (2 en stock)'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Historique (2 en stock)'), findsOneWidget);
  });

  testWidgets('précédent : retour à la vue d\'ensemble', (tester) async {
    await lancer(tester);
    for (final s in [
      Section.cave,
      Section.emplacements,
      Section.bibliotheque,
      Section.frigo,
    ]) {
      await ouvrir(tester, s);
      expect(find.widgetWithText(AppBar, 'Vue d\'ensemble'), findsNothing);
      // Bouton « précédent » du téléphone ou du navigateur.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Vue d\'ensemble'), findsOneWidget);
    }
  });

  testWidgets('types de bouteille : ajouter, utiliser, supprimer', (
    tester,
  ) async {
    await lancer(tester);
    await ouvrir(tester, Section.cave);
    await tester.tap(find.byTooltip('Types de bouteille'));
    await tester.pumpAndSettle();
    expect(find.text('Rouge'), findsOneWidget);

    await tester.tap(find.byTooltip('Ajouter un type'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('champ-nom-type')), 'Bière');
    await tester.tap(find.byKey(Key('couleur-${TypeBouteille.palette[4]}')));
    await tester.tap(find.byKey(const Key('valider-type')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Bière'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Bière'), findsOneWidget);

    // Type inutilisé : supprimable.
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('type-liquoreux')),
        matching: find.byTooltip('Supprimer'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmer'));
    await tester.pumpAndSettle();
    expect(find.text('Liquoreux'), findsNothing);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // Une bouteille de bière.
    await tester.tap(find.byTooltip('Ajouter une bouteille'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('champ-nom')), 'Blonde');
    await tester.tap(find.byKey(const Key('champ-type')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bière').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('bouton-enregistrer')));
    await tester.pumpAndSettle();
    expect(find.text('Blonde'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.widgetWithText(ChoiceChip, 'Bière'),
      200,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
          )
          .last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Bière'));
    await tester.pumpAndSettle();
    expect(find.text('Blonde'), findsOneWidget);

    // Type utilisé : suppression refusée.
    await tester.tap(find.byTooltip('Types de bouteille'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Bière'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    final biere = find.ancestor(
      of: find.text('Bière'),
      matching: find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('type-'),
      ),
    );
    final supprimerBiere = find.descendant(
      of: biere,
      matching: find.byTooltip('Supprimer'),
    );
    // Remonte la ligne en haut : le bouton d'ajout ne la cache plus.
    await tester.ensureVisible(supprimerBiere);
    await tester.pumpAndSettle();
    await tester.tap(supprimerBiere);
    await tester.pumpAndSettle();
    expect(find.textContaining('utilisent encore'), findsOneWidget);
    await tester.tap(find.text('Compris'));
    await tester.pumpAndSettle();
    expect(find.text('Bière'), findsOneWidget);
  });

  testWidgets('frigo : ajouter un aliment, + et -, vue d\'ensemble', (
    tester,
  ) async {
    final depot = await lancer(tester);
    await ouvrir(tester, Section.frigo);
    expect(find.textContaining('Le frigo est vide'), findsOneWidget);

    await tester.tap(find.byTooltip('Ajouter un aliment'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('champ-nom-aliment')),
      'Yaourts',
    );
    await tester.enterText(
      find.byKey(const Key('champ-quantite-aliment')),
      '4',
    );
    await tester.enterText(find.byKey(const Key('champ-contenance')), '125 g');
    await tester.tap(find.byKey(const Key('bouton-enregistrer')));
    await tester.pumpAndSettle();

    expect(find.text('Yaourts (125 g)'), findsOneWidget);
    expect(find.text('Pas de date'), findsOneWidget);
    expect(find.text('4 articles'), findsOneWidget);
    await tester.tap(find.byTooltip('Retirer 1 du stock'));
    await tester.pumpAndSettle();
    expect(find.text('3 articles'), findsOneWidget);
    expect(Aliment.fromJson((await depot.lire('aliments')).single).quantite, 3);

    await ouvrir(tester, Section.accueil);
    expect(find.text('aliments'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('tuile-aliments')),
        matching: find.text('3'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('vue d\'ensemble : alerte des aliments à consommer vite', (
    tester,
  ) async {
    final depot = DepotMemoire();
    await depot.ecrire('aliments', [
      Aliment(
        id: 'a',
        nom: 'Jambon',
        datePeremption: DateTime.now().subtract(const Duration(days: 1)),
      ).toJson(),
    ]);
    await lancer(tester, depot);
    expect(find.text('1 aliment à consommer vite'), findsOneWidget);
    await tester.tap(find.byKey(const Key('alerte-frigo')));
    await tester.pumpAndSettle();
    expect(find.text('Périmé depuis 1 jour'), findsOneWidget);
  });

  testWidgets('scanner un livre : formulaire pré-rempli, puis doublon', (
    tester,
  ) async {
    final depot = await lancer(tester);
    await ouvrir(tester, Section.bibliotheque);

    await tester.tap(find.byKey(const Key('scanner')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('scanner-un')));
    await tester.pumpAndSettle();
    // Titre, auteur et année retrouvés à partir de l'ISBN scanné.
    expect(find.text('Trouvé : « Le Petit Prince »'), findsOneWidget);
    expect(find.text('Antoine de Saint-Exupéry'), findsOneWidget);
    expect(find.text('1943'), findsOneWidget);
    await tester.tap(find.byKey(const Key('bouton-enregistrer')));
    await tester.pumpAndSettle();
    expect(find.text('Le Petit Prince'), findsOneWidget);
    expect(find.textContaining('Saint-Ex · tome 3'), findsOneWidget);
    expect(
      Livre.fromJson((await depot.lire('livres')).single).isbn,
      _isbnConnu,
    );

    // Le même livre scanné une seconde fois : on prévient.
    await tester.tap(find.byKey(const Key('scanner')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('scanner-un')));
    await tester.pumpAndSettle();
    expect(
      find.text('Déjà dans votre bibliothèque : « Le Petit Prince »'),
      findsOneWidget,
    );
  });

  testWidgets('ISBN saisi à la main : recherche, introuvable, invalide', (
    tester,
  ) async {
    await lancer(tester);
    await ouvrir(tester, Section.bibliotheque);
    await tester.tap(find.byTooltip('Ajouter un livre'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('champ-isbn')), '123');
    await tester.tap(find.byTooltip('Rechercher le livre'));
    await tester.pumpAndSettle();
    expect(find.text('ISBN invalide : vérifiez les chiffres.'), findsOneWidget);

    // ISBN valide mais inconnu du service.
    await tester.enterText(
      find.byKey(const Key('champ-isbn')),
      '0-306-40615-2',
    );
    await tester.tap(find.byTooltip('Rechercher le livre'));
    await tester.pumpAndSettle();
    expect(
      find.text('Livre introuvable en ligne : complétez à la main.'),
      findsOneWidget,
    );

    // Le titre déjà tapé n'est pas écrasé par la recherche.
    await tester.enterText(find.byKey(const Key('champ-titre')), 'Mon titre');
    await tester.enterText(
      find.byKey(const Key('champ-isbn')),
      '978-0-306-40615-7',
    );
    await tester.tap(find.byTooltip('Rechercher le livre'));
    await tester.pumpAndSettle();
    expect(find.text('Mon titre'), findsOneWidget);
    expect(find.text('Antoine de Saint-Exupéry'), findsOneWidget);
  });

  testWidgets('frigo → liste de courses → rangé dans le frigo', (tester) async {
    final depot = DepotMemoire();
    await depot.ecrire('aliments', [
      const Aliment(id: 'lait', nom: 'Lait', quantite: 1).toJson(),
    ]);
    await lancer(tester, depot);
    await ouvrir(tester, Section.frigo);
    await tester.tap(find.byTooltip('Ajouter à la liste de courses'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Déjà dans la liste de courses'), findsOneWidget);

    await ouvrir(tester, Section.courses);
    expect(find.text('1 article à acheter'), findsOneWidget);
    expect(find.text('Lait'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('champ-article')), 'Pain');
    await tester.tap(find.byTooltip('Ajouter à la liste'));
    await tester.pumpAndSettle();
    expect(find.text('2 articles à acheter'), findsOneWidget);

    // On coche le lait (acheté) et on le range dans le frigo.
    await tester.tap(find.text('Lait'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ranger-frigo')));
    await tester.pumpAndSettle();
    expect(find.text('1 article rangé dans le frigo.'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Lait'), findsNothing);
    expect(Aliment.fromJson((await depot.lire('aliments')).single).quantite, 2);
  });

  testWidgets('repas : proposition selon le frigo, courses et agenda', (
    tester,
  ) async {
    final depot = DepotMemoire();
    await depot.ecrire('aliments', [
      const Aliment(id: 'o', nom: 'Oeufs', quantite: 6).toJson(),
      const Aliment(id: 'c', nom: 'Ciboulette').toJson(),
    ]);
    await lancer(tester, depot);
    await ouvrir(tester, Section.recettes);
    // L'omelette aux fines herbes est complète avec œufs et ciboulette… sauf
    // le beurre : elle est proposée en tête.
    final omelette = find.byKey(const Key('suggestion-int-omelette'));
    expect(omelette, findsOneWidget);
    await tester.tap(omelette);
    await tester.pumpAndSettle();
    expect(find.text('Manquant'), findsOneWidget); // le beurre

    await tester.scrollUntilVisible(
      find.byKey(const Key('manquants-courses')),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('manquants-courses')));
    await tester.pumpAndSettle();
    expect(
      find.text('1 article ajouté à la liste de courses.'),
      findsOneWidget,
    );
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    final courses = await depot.lire('courses');
    expect(courses.single['nom'], 'beurre');

    await tester.ensureVisible(find.byKey(const Key('prevoir-recette')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('prevoir-recette')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('valider-moment')));
    await tester.pumpAndSettle();
    expect(find.textContaining('prévu'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    final repas = (await depot.lire('repas')).single;
    expect(repas['recetteId'], 'int-omelette');
    expect(repas['moment'], 'soir');
  });

  testWidgets('agenda : événement et repas libre du jour', (tester) async {
    final depot = await lancer(tester);
    await ouvrir(tester, Section.agenda);
    await tester.tap(find.byTooltip('Ajouter à l\'agenda'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('champ-titre-evenement')),
      'Dîner chez Paul',
    );
    await tester.tap(find.byKey(const Key('valider-evenement')));
    await tester.pumpAndSettle();
    final ev = (await depot.lire('evenements')).single;
    expect(ev['titre'], 'Dîner chez Paul');

    // Vue d'ensemble : l'événement du jour apparaît.
    await ouvrir(tester, Section.accueil);
    expect(find.text('Dîner chez Paul'), findsOneWidget);
  });

  testWidgets('recettes en ligne : ajout au carnet', (tester) async {
    await lancer(tester);
    await ouvrir(tester, Section.recettes);
    await tester.tap(find.text('En ligne'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('champ-recherche-en-ligne')),
      'chicken',
    );
    await tester.tap(find.byTooltip('Chercher en ligne'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Teriyaki Chicken'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('bouton-enregistrer')));
    await tester.pumpAndSettle();
    expect(find.textContaining('ajoutée à votre carnet'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Carnet'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'teriyaki');
    await tester.pumpAndSettle();
    expect(find.text('Teriyaki Chicken'), findsOneWidget);
    expect(find.text('Ma recette'), findsOneWidget);
  });
}
