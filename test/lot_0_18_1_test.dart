import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_tiny_mess/app.dart';
import 'package:my_tiny_mess/data/depot.dart';
import 'package:my_tiny_mess/data/presse_papier.dart';
import 'package:my_tiny_mess/models/adresse.dart';
import 'package:my_tiny_mess/state/annuaire_controller.dart';
import 'package:my_tiny_mess/state/categories_controller.dart';
import 'package:my_tiny_mess/widgets/icones_aliments.dart';

void main() {
  testWidgets('presse-papiers : texte copié, refus signalé', (tester) async {
    String? copie;
    var refuser = false;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (appel) async {
        if (appel.method == 'Clipboard.setData') {
          if (refuser) {
            throw PlatformException(code: 'copy_fail');
          }
          copie = (appel.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    expect(await copierDansPressePapier('Bonjour'), isTrue);
    expect(copie, 'Bonjour');
    refuser = true;
    expect(await copierDansPressePapier('Raté'), isFalse);
  });

  testWidgets('annuaire : copie en texte seul, message de réussite', (
    tester,
  ) async {
    final depot = DepotMemoire();
    await AnnuaireController(depot).enregistrer(
      const Adresse(id: 'b', nom: 'Au bon pain', type: TypeAdresse.commerce),
    );
    String? copie;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (appel) async {
        if (appel.method == 'Clipboard.setData') {
          copie = (appel.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MyTinyMessApp(depot: depot, chargerRecettesIntegrees: () async => []),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tuile-adresses')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Au bon pain'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('copier-fiche')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('partage-texte')));
    await tester.pumpAndSettle();
    expect(copie, startsWith('Au bon pain'));
    expect(copie, isNot(contains('http')));
    expect(find.textContaining('Fiche copiée'), findsOneWidget);
  });

  testWidgets('frigo : icônes des catégories dans la liste déroulante', (
    tester,
  ) async {
    final depot = DepotMemoire();
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MyTinyMessApp(depot: depot, chargerRecettesIntegrees: () async => []),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tuile-aliments')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ajouter un aliment'));
    await tester.pumpAndSettle();
    final champ = find.byKey(const Key('champ-categorie'));
    await tester.ensureVisible(champ);
    await tester.pumpAndSettle();
    await tester.tap(champ);
    await tester.pumpAndSettle();
    // Chaque catégorie a son icône dans la liste qui s'ouvre.
    expect(find.byIcon(styleCategorie('Surgelés').icone), findsWidgets);
    expect(find.byIcon(styleCategorie('Fromages').icone), findsWidgets);
    expect(CategorieAliment.parDefaut, contains('Fromages'));
  });
}
