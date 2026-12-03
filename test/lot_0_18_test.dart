import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_tiny_mess/app.dart';
import 'package:my_tiny_mess/data/depot.dart';
import 'package:my_tiny_mess/data/partage_adresse.dart';
import 'package:my_tiny_mess/data/recherche_isbn.dart';
import 'package:my_tiny_mess/models/adresse.dart';
import 'package:my_tiny_mess/models/agenda.dart';
import 'package:my_tiny_mess/models/genre.dart';
import 'package:my_tiny_mess/models/livre.dart';
import 'package:my_tiny_mess/models/section.dart';
import 'package:my_tiny_mess/state/agenda_controller.dart';
import 'package:my_tiny_mess/state/annuaire_controller.dart';
import 'package:my_tiny_mess/state/bibliotheque_controller.dart';
import 'package:my_tiny_mess/state/preferences_controller.dart';
import 'package:my_tiny_mess/widgets/icones_aliments.dart';

class _Recherche implements RechercheIsbn {
  @override
  Future<InfosLivre?> chercher(String isbn) async => InfosLivre(
    isbn: isbn,
    titre: 'Le Petit Prince',
    auteur: 'Saint-Exupéry',
    genre: 'Juvenile Fiction',
  );
}

const _boulanger = Adresse(
  id: 'b',
  nom: 'Au bon pain',
  type: TypeAdresse.commerce,
  recommandePar: 'Camille',
);

void main() {
  test('genres : catégories trouvées en ligne → genre de la liste', () {
    expect(genresLivre.last, genreAutre);
    // Ordre alphabétique (accents ignorés), « Autre » en dernier.
    String simple(String g) =>
        g.toLowerCase().replaceAll(RegExp('[éèê]'), 'e').replaceAll('ô', 'o');
    final sansAutre = genresLivre.sublist(0, genresLivre.length - 1);
    expect(
      sansAutre,
      [...sansAutre]..sort((a, b) => simple(a).compareTo(simple(b))),
    );
    expect(genreDepuis('Juvenile Fiction'), 'Jeunesse');
    expect(genreDepuis('Fiction'), 'Roman');
    expect(genreDepuis('Comics & Graphic Novels'), 'Bande dessinée');
    expect(genreDepuis('Detective and mystery stories'), 'Policier, thriller');
    expect(genreDepuis('Science Fiction'), 'Science-fiction');
    expect(genreDepuis('Science'), 'Sciences');
    expect(genreDepuis('Biography & Autobiography'), 'Biographie');
    expect(genreDepuis('Cooking'), 'Cuisine');
    expect(genreDepuis('Party planning'), genreAutre);
    expect(genreDepuis('Fantasy'), 'Fantasy');
    expect(genreDepuis('roman'), 'Roman');
    expect(genreDepuis(''), isNull);
    expect(genreDepuis(null), isNull);
  });

  test('agenda : types, choses à faire et filtres', () async {
    final c = EvenementsController(DepotMemoire());
    final jour = DateTime(2026, 12, 3);
    await c.enregistrer(
      Evenement(
        id: 'a',
        titre: 'Banque',
        date: jour,
        type: TypeEvenement.aFaire,
      ),
    );
    await c.enregistrer(
      Evenement(
        id: 'p',
        titre: 'Piscine',
        date: jour,
        heure: '18:00',
        type: TypeEvenement.activite,
      ),
    );
    await c.basculerFait('a');
    expect(c.parId('a')!.fait, isTrue);
    final relu = Evenement.fromJson(c.parId('a')!.toJson());
    expect(relu.type, TypeEvenement.aFaire);
    expect(relu.fait, isTrue);
    // Événements des versions précédentes.
    expect(
      Evenement.fromJson({
        'id': 'x',
        'titre': 'Anniversaire',
        'date': '2026-12-03T00:00:00.000',
      }).type,
      TypeEvenement.evenement,
    );
    final du = c.du(jour);
    expect(du.where(FiltreAgenda.tout.garde), hasLength(2));
    expect(du.where(FiltreAgenda.activites.garde).single.id, 'p');
    expect(du.where(FiltreAgenda.repas.garde), isEmpty);
    expect(FiltreAgenda.repas.montreRepas, isTrue);
    expect(FiltreAgenda.aFaire.montreRepas, isFalse);
  });

  test('couleurs des catégories d\'aliments', () {
    expect(
      styleCategorie('Fruits et légumes').couleur,
      isNot(styleCategorie('Surgelés').couleur),
    );
    expect(styleCategorie(null).icone, Icons.kitchen_outlined);
  });

  test('préférences : rubriques cachées', () async {
    final depot = DepotMemoire();
    final p = PreferencesController(depot);
    await p.changerEcranDemarrage(Section.cave);
    await p.changerVisibilite(Section.cave, false);
    await p.changerVisibilite(Section.preferences, false); // jamais cachée
    final relu = PreferencesController(depot);
    await relu.charger();
    expect(relu.estVisible(Section.cave), isFalse);
    expect(relu.estVisible(Section.preferences), isTrue);
    expect(relu.ecranDemarrage, Section.accueil);
    await relu.changerVisibilite(Section.cave, true);
    expect(relu.ecranDemarrage, Section.cave);
  });

  Future<void> lancer(
    WidgetTester tester,
    DepotMemoire depot, {
    Partager? partager,
  }) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MyTinyMessApp(
        depot: depot,
        chargerRecettesIntegrees: () async => [],
        rechercheIsbn: _Recherche(),
        partager: partager ?? (_, _) async => true,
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

  /// Fait défiler la liste (horizontale ou verticale) jusqu'à [f].
  Future<void> amener(WidgetTester tester, Finder f, AxisDirection sens) =>
      tester.scrollUntilVisible(
        f,
        120,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == sens,
            )
            .last,
      );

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

  testWidgets('agenda : chose à faire cochée, filtre', (tester) async {
    final depot = DepotMemoire();
    await lancer(tester, depot);
    await ouvrirMenu(tester, 'agenda');
    await toucher(tester, find.byTooltip('Ajouter à l\'agenda'));
    await toucher(tester, find.byKey(const Key('type-evenement-aFaire')));
    await tester.enterText(
      find.byKey(const Key('champ-titre-evenement')),
      'Appeler la banque',
    );
    await toucher(tester, find.byKey(const Key('valider-evenement')));
    final e = Evenement.fromJson(
      (await depot.lire(EvenementsController.cle)).single,
    );
    expect(e.type, TypeEvenement.aFaire);

    await toucher(tester, find.byKey(Key('fait-${e.id}')));
    expect((await depot.lire(EvenementsController.cle)).single['fait'], isTrue);

    // Filtre « Repas » : la chose à faire disparaît, les repas restent.
    // Les filtres sont en haut de la page : on y remonte.
    final repas = find.byKey(const Key('filtre-agenda-repas'));
    await tester.scrollUntilVisible(
      repas,
      -200,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first,
    );
    await toucher(tester, repas);
    expect(find.byKey(Key('evenement-${e.id}')), findsNothing);
    expect(find.textContaining('prévoir'), findsWidgets);
    final aFaire = find.byKey(const Key('filtre-agenda-aFaire'));
    await amener(tester, aFaire, AxisDirection.right);
    await toucher(tester, aFaire);
    expect(find.byKey(Key('evenement-${e.id}')), findsOneWidget);
    expect(find.textContaining('prévoir'), findsNothing);
  });

  testWidgets('livre : genre de la liste rempli au scan', (tester) async {
    final depot = DepotMemoire();
    await lancer(tester, depot);
    await toucher(tester, find.byKey(const Key('tuile-livres')));
    await toucher(tester, find.byTooltip('Ajouter un livre'));
    await tester.enterText(
      find.byKey(const Key('champ-isbn')),
      '9782070612758',
    );
    await toucher(tester, find.byTooltip('Rechercher le livre'));
    expect(find.text('Jeunesse'), findsOneWidget);
    await toucher(tester, find.byKey(const Key('bouton-enregistrer')));
    final l = Livre.fromJson(
      (await depot.lire(BibliothequeController.cle)).single,
    );
    expect(l.genre, 'Jeunesse');
  });

  testWidgets('annuaire : partager depuis la liste, en texte seul', (
    tester,
  ) async {
    final depot = DepotMemoire();
    await AnnuaireController(depot).enregistrer(_boulanger);
    final partages = <String>[];
    await lancer(
      tester,
      depot,
      partager: (texte, _) async {
        partages.add(texte);
        return true;
      },
    );
    await toucher(tester, find.byKey(const Key('tuile-adresses')));
    await toucher(tester, find.byKey(const Key('partager-b')));
    await toucher(tester, find.byKey(const Key('partage-texte')));
    expect(partages, [_boulanger.enTexte]);
    expect(partages.single, isNot(contains('http')));
    await toucher(tester, find.byKey(const Key('partager-b')));
    await toucher(tester, find.byKey(const Key('partage-lien')));
    expect(partages.last, textePartage(_boulanger));
  });

  testWidgets('préférences : cacher une rubrique du menu', (tester) async {
    final depot = DepotMemoire();
    await lancer(tester, depot);
    expect(find.byKey(const Key('tuile-bouteilles')), findsOneWidget);
    await ouvrirMenu(tester, 'preferences');
    final cave = find.byKey(const Key('pref-rubrique-cave'));
    await amener(tester, cave, AxisDirection.down);
    await toucher(tester, cave);
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('menu-cave')), findsNothing);
    expect(find.byKey(const Key('menu-frigo')), findsOneWidget);
    await toucher(tester, find.byKey(const Key('menu-accueil')));
    expect(find.byKey(const Key('tuile-bouteilles')), findsNothing);
  });
}
