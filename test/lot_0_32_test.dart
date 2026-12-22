import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_tiny_mess/data/depot.dart';
import 'package:my_tiny_mess/data/recherche_isbn.dart';
import 'package:my_tiny_mess/models/livre.dart';
import 'package:my_tiny_mess/screens/bibliotheque/liste_livres_screen.dart';
import 'package:my_tiny_mess/state/bibliotheque_controller.dart';
import 'package:my_tiny_mess/state/lieux_controller.dart';
import 'package:my_tiny_mess/state/preferences_controller.dart';

class _Isbn implements RechercheIsbn {
  @override
  Future<InfosLivre?> chercher(String isbn) async => switch (isbn) {
    '9782070584628' => InfosLivre(
      isbn: isbn,
      titre: 'Harry Potter à l\'école des sorciers',
      serie: 'Harry Potter',
      tome: 1,
    ),
    '9782253004226' => throw Exception('pas de réseau'),
    _ => null,
  };
}

Livre _l(String titre, {String? id, String? serie, int? tome, String? isbn}) =>
    Livre(id: id ?? titre, titre: titre, serie: serie, tome: tome, isbn: isbn);

void main() {
  test('saga et tome : ceux de la fiche, sinon ceux du titre', () {
    for (final (titre, saga, tome) in [
      ('Naruto, tome 3 : Pour ses rêves', 'Naruto', 3),
      ('We Never Learn Tome 13', 'We Never Learn', 13),
      ('One Piece T12', 'One Piece', 12),
      ('Akira - vol. 2', 'Akira', 2),
      ('Bleach T.04 - Quincy', 'Bleach', 4),
      ('Gunnm (Tome 5)', 'Gunnm', 5),
      ('Dune', null, null),
      ('1984', null, null),
      ('Le Petit 3', null, null),
      ('Fahrenheit 451', null, null),
      ('Terminator T 800', null, null),
      ('Tome 3', null, null),
    ]) {
      expect((_l(titre).saga, _l(titre).numeroTome), (saga, tome));
    }
    final l = _l('Naruto, tome 3', serie: 'Naruto (édition Hokage)', tome: 2);
    expect((l.saga, l.numeroTome), ('Naruto (édition Hokage)', 2));
    // Le reste de la fiche ne change pas.
    const complet = Livre(
      id: 'a',
      titre: 'La Coupe de feu',
      auteur: 'Rowling',
      note: 5,
      lieuId: 'salon',
      statut: StatutLecture.lu,
    );
    final range = complet.avecSaga('Harry Potter', 4);
    expect(range.toJson(), {
      ...complet.toJson(),
      'serie': 'Harry Potter',
      'tome': 4,
    });
    expect(range.avecSaga(null, null).toJson(), complet.toJson());
  });

  test('nom de saga proposé : début commun des titres', () {
    String nom(List<String> t) => nomDeSaga([for (final x in t) _l(x)]);
    expect(
      nom([
        'Harry Potter et la Coupe de feu',
        'Harry Potter et la Chambre des secrets',
        'Harry Potter à l\'école des sorciers',
      ]),
      'Harry Potter',
    );
    expect(nom(['Dune', 'Dune : Le Messie']), 'Dune');
    expect(nom(['Le Hobbit', 'Le Silmarillion']), '');
    expect(nom(['Zadig']), '');
  });

  group('contrôleur', () {
    late BibliothequeController c;
    setUp(() async {
      c = BibliothequeController(DepotMemoire());
      await c.charger();
      for (final l in [
        _l('Zadig'),
        _l('La Coupe de feu', serie: 'Harry Potter', tome: 4),
        _l('Hypérion'),
        _l('Hors-série', serie: 'Harry Potter'),
        _l('L\'Ordre du phénix', serie: 'harry potter', tome: 10),
        _l('À l\'école des sorciers', serie: 'Harry Potter', tome: 1),
        _l('Astérix le Gaulois', serie: 'Astérix', tome: 1),
      ]) {
        await c.enregistrer(l);
      }
    });

    test('tri : la saga à la place de son nom, dans l\'ordre des tomes', () {
      expect(c.rechercher().map((l) => l.titre), [
        'Astérix le Gaulois',
        'À l\'école des sorciers', // 1
        'La Coupe de feu', // 4
        'L\'Ordre du phénix', // 10 (et non entre 1 et 4)
        'Hors-série', // sans numéro
        'Hypérion',
        'Zadig',
      ]);
      expect(c.rechercher(texte: 'potter'), hasLength(4));
    });

    test('groupes à partir de deux livres', () {
      expect(c.grouper(c.rechercher()).map((g) => (g.saga, g.livres.length)), [
        (null, 1),
        ('Harry Potter', 4),
        (null, 1),
        (null, 1),
      ]);
      expect(c.livresDeSaga('HARRY POTTER'), hasLength(4));
      expect(c.tomes('Harry Potter').manquants, [2, 3, 5, 6, 7, 8, 9]);
    });
  });

  group('écran', () {
    late BibliothequeController c;
    late PreferencesController p;
    Future<void> lancer(WidgetTester tester, List<Livre> livres) async {
      tester.view.physicalSize = const Size(400, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final depot = DepotMemoire();
      c = BibliothequeController(depot);
      p = PreferencesController(depot);
      final lieux = LieuxController(depot);
      await c.charger();
      await p.charger();
      await lieux.charger();
      for (final l in livres) {
        await c.enregistrer(l);
      }
      await tester.pumpWidget(
        MaterialApp(
          home: ListeLivresScreen(
            controller: c,
            lieux: lieux,
            preferences: p,
            recherche: _Isbn(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> toucher(WidgetTester tester, Finder f) async {
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    testWidgets('saga repliée, dépliée, puis liste sans regroupement', (
      tester,
    ) async {
      await lancer(tester, [
        _l('Coupe', serie: 'Harry Potter', tome: 4),
        _l('Sorciers', serie: 'Harry Potter', tome: 1),
        _l('Zadig'),
      ]);
      expect(find.text('Harry Potter (2 tomes)'), findsOneWidget);
      expect(find.textContaining('manquants : 2, 3'), findsOneWidget);
      expect(find.text('Coupe'), findsNothing);
      await toucher(tester, find.text('Harry Potter (2 tomes)'));
      expect(
        tester.getTopLeft(find.text('Sorciers')).dy,
        lessThan(tester.getTopLeft(find.text('Coupe')).dy),
      );
      expect(find.textContaining('Tome 4'), findsOneWidget);
      await toucher(tester, find.text('Harry Potter (2 tomes)'));
      expect(find.text('Coupe'), findsNothing);
      // Une recherche montre les livres sans avoir à déplier.
      await tester.enterText(find.byType(TextField), 'coupe');
      await tester.pumpAndSettle();
      expect(find.text('Coupe'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '');
      await tester.pumpAndSettle();

      await toucher(tester, find.byKey(const Key('menu-sagas')));
      await toucher(tester, find.byKey(const Key('regrouper-sagas')));
      expect(p.sagasRegroupees, isFalse);
      expect(find.text('Harry Potter (2 tomes)'), findsNothing);
      expect(find.textContaining('Harry Potter · tome 4'), findsOneWidget);
    });

    testWidgets('mettre des livres dans une saga, puis en retirer un', (
      tester,
    ) async {
      await lancer(tester, [
        _l('Harry Potter et la Coupe de feu', id: 'hp4'),
        _l('Harry Potter et la Chambre des secrets', id: 'hp2'),
        _l('Zadig', id: 'z'),
      ]);
      await tester.longPress(find.text('Harry Potter et la Coupe de feu'));
      await tester.pumpAndSettle();
      await toucher(
        tester,
        find.text('Harry Potter et la Chambre des secrets'),
      );
      await toucher(tester, find.text('Zadig'));
      await toucher(tester, find.byKey(const Key('valider-saga')));
      // Zadig coché : plus de début commun, le nom est à taper.
      await toucher(tester, find.byKey(const Key('bouton-enregistrer')));
      expect(find.text('Le nom est obligatoire'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await toucher(tester, find.text('Zadig'));
      await toucher(tester, find.byKey(const Key('valider-saga')));
      expect(
        find.widgetWithText(TextFormField, 'Harry Potter'),
        findsOneWidget,
      );
      await tester.enterText(find.byKey(const Key('tome-hp4')), '4');
      await tester.enterText(find.byKey(const Key('tome-hp2')), '2');
      await toucher(tester, find.byKey(const Key('bouton-enregistrer')));
      expect(find.text('Harry Potter (2 tomes)'), findsOneWidget);
      expect(find.byKey(const Key('annuler-saga')), findsNothing);
      expect(c.livresDeSaga('Harry Potter').map((l) => l.tome), [2, 4]);
      expect(c.parId('z')!.saga, isNull);

      await toucher(tester, find.byTooltip('Modifier la saga'));
      await toucher(tester, find.byKey(const Key('retirer-hp2')));
      await toucher(tester, find.byKey(const Key('bouton-enregistrer')));
      expect((c.parId('hp2')!.serie, c.parId('hp2')!.tome), (null, null));
      expect(c.parId('hp4')!.serie, 'Harry Potter');
    });

    testWidgets('sagas retrouvées en ligne', (tester) async {
      await lancer(tester, [
        _l('Mon Harry', id: 'a', isbn: '9782070584628'),
        _l('Inconnu', id: 'b', isbn: '9780306406157'),
        _l('Hors ligne', id: 'c', isbn: '9782253004226'),
        _l('Sans ISBN', id: 'd'),
      ]);
      expect(c.sansSagaAvecIsbn, hasLength(3));
      await toucher(tester, find.byKey(const Key('menu-sagas')));
      await toucher(tester, find.byKey(const Key('chercher-sagas')));
      expect(
        find.text('1 livre rangé dans sa saga · recherche impossible pour 1'),
        findsOneWidget,
      );
      final a = c.parId('a')!;
      // Le titre choisi par l'utilisateur reste.
      expect((a.titre, a.serie, a.tome), ('Mon Harry', 'Harry Potter', 1));
      expect(c.parId('b')!.serie, isNull);
    });
  });
}
