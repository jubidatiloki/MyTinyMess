import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_tiny_mess/app.dart';
import 'package:my_tiny_mess/data/depot.dart';
import 'package:my_tiny_mess/data/notifications.dart';
import 'package:my_tiny_mess/models/adresse.dart';
import 'package:my_tiny_mess/models/agenda.dart';
import 'package:my_tiny_mess/models/aliment.dart';
import 'package:my_tiny_mess/models/dates_annuelles.dart';
import 'package:my_tiny_mess/state/agenda_controller.dart';
import 'package:my_tiny_mess/state/frigo_controller.dart';
import 'package:my_tiny_mess/state/preferences_controller.dart';
import 'package:my_tiny_mess/state/rappels.dart';

/// Notifieur factice : garde la dernière programmation.
class _Notifieur implements Notifieur {
  _Notifieur({this.accepte = true});

  final bool accepte;
  List<Rappel>? derniers;
  int demandes = 0;

  @override
  Future<bool> autoriser() async {
    demandes++;
    return accepte;
  }

  @override
  Future<void> programmer(List<Rappel> rappels) async => derniers = rappels;
}

void main() {
  final lundi = DateTime(2026, 12, 7, 7); // 7 h : le rappel de 8 h compte

  Future<(FrigoController, EvenementsController)> donnees() async {
    final depot = DepotMemoire();
    final frigo = FrigoController(depot);
    final evenements = EvenementsController(depot);
    await Future.wait([frigo.charger(), evenements.charger()]);
    await frigo.enregistrer(
      Aliment(id: 'l', nom: 'Lait', datePeremption: DateTime(2026, 12, 8)),
    );
    await evenements.enregistrer(
      Evenement(
        id: 'd',
        titre: 'Dentiste',
        date: DateTime(2026, 12, 7),
        heure: '14:30',
        type: TypeEvenement.rendezVous,
      ),
    );
    await evenements.enregistrer(
      Evenement(
        id: 'f',
        titre: 'Banque',
        date: DateTime(2026, 12, 7),
        type: TypeEvenement.aFaire,
        fait: true,
      ),
    );
    return (frigo, evenements);
  }

  const camille = Adresse(
    id: 'c',
    nom: 'Camille',
    type: TypeAdresse.personne,
    anniversaire: Anniversaire(9, 12, 1990),
  );

  test('rappels : agenda, anniversaires, aliments, à 8 h', () async {
    final (frigo, evenements) = await donnees();
    final rappels = rappelsAPrevoir(
      maintenant: lundi,
      frigo: frigo,
      evenements: evenements,
      annuaire: const [camille],
      jours: 7,
    );
    final agenda = rappels.firstWhere((r) => r.id == 11);
    expect(agenda.quand, DateTime(2026, 12, 7, heureRappels));
    // La chose à faire déjà cochée n'est pas rappelée.
    expect(agenda.texte, 'Dentiste à 14:30');
    final lait = rappels.firstWhere((r) => r.id == 23);
    expect(lait.quand, DateTime(2026, 12, 8, 8));
    expect(lait.texte, 'Lait');
    final anniversaire = rappels.firstWhere((r) => r.id == 32);
    expect(anniversaire.titre, 'Anniversaire de Camille');
    expect(anniversaire.texte, 'Camille (36 ans)');

    // À 9 h, le rappel du jour est passé.
    final plusTard = rappelsAPrevoir(
      maintenant: DateTime(2026, 12, 7, 9),
      frigo: frigo,
      evenements: evenements,
      annuaire: const [camille],
    );
    expect(plusTard.where((r) => r.id == 11), isEmpty);
  });

  test('résumé du jour pour le widget', () async {
    final (frigo, evenements) = await donnees();
    final courses = CoursesController(DepotMemoire());
    await courses.charger();
    await courses.ajouter('Pain');
    final texte = resumeDuJour(
      maintenant: lundi,
      frigo: frigo,
      evenements: evenements,
      courses: courses,
      annuaire: const [camille],
    );
    expect(texte, contains('14:30 Dentiste'));
    expect(texte, contains('1 article à acheter'));
    expect(texte, isNot(contains('Banque')));
  });

  Future<void> lancer(
    WidgetTester tester,
    DepotMemoire depot,
    _Notifieur notifieur,
    List<String> widget,
  ) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MyTinyMessApp(
        depot: depot,
        chargerRecettesIntegrees: () async => [],
        partager: (_, _) async => true,
        notifieur: notifieur,
        mettreAJourWidget: (t) async => widget.add(t),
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

  Future<void> ouvrirPreferences(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    final rubrique = find.byKey(const Key('menu-preferences'));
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

  testWidgets('préférences : activer les rappels', (tester) async {
    final depot = DepotMemoire();
    await depot.ecrire(CoursesController.cle, [
      const ArticleCourses(id: 'p', nom: 'Pain').toJson(),
    ]);
    final notifieur = _Notifieur();
    final widget = <String>[];
    await lancer(tester, depot, notifieur, widget);
    // Rappels désactivés par défaut : rien de programmé, widget à jour.
    expect(notifieur.derniers, isEmpty);
    expect(widget.last, contains('1 article à acheter'));

    await ouvrirPreferences(tester);
    await tester.scrollUntilVisible(find.byKey(const Key('pref-rappels')), 200);
    await toucher(tester, find.byKey(const Key('pref-rappels')));
    expect(notifieur.demandes, 1);
    final prefs = (await depot.lire(PreferencesController.cle)).single;
    expect(prefs['rappels'], isTrue);
  });

  testWidgets('préférences : notifications refusées', (tester) async {
    final depot = DepotMemoire();
    final notifieur = _Notifieur(accepte: false);
    await lancer(tester, depot, notifieur, []);
    await ouvrirPreferences(tester);
    await tester.scrollUntilVisible(find.byKey(const Key('pref-rappels')), 200);
    await toucher(tester, find.byKey(const Key('pref-rappels')));
    expect(find.textContaining('refusées'), findsOneWidget);
    await toucher(tester, find.text('OK'));
    final p = await depot.lire(PreferencesController.cle);
    expect(p.isEmpty || p.single['rappels'] != true, isTrue);
  });
}
