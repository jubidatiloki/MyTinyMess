import 'package:flutter/material.dart';

import '../data/liens.dart';
import '../data/sauvegarde.dart';
import '../data/partage_adresse.dart';
import '../data/recherche_isbn.dart';
import '../data/recherche_produit.dart';
import '../data/contacts.dart';
import '../data/notifications.dart';
import '../models/adresse.dart';
import '../models/aliment.dart';
import '../models/bouteille.dart';
import '../models/livre.dart';
import '../models/recette.dart';
import '../models/section.dart';
import '../state/annuaire_controller.dart';
import '../state/bibliotheque_controller.dart';
import '../state/categories_controller.dart';
import '../state/cave_controller.dart';
import '../state/cuisine.dart';
import '../state/frigo_controller.dart';
import '../state/bazar_controller.dart';
import '../models/objet.dart';
import 'bazar/formulaire_objet_screen.dart';
import 'bazar/liste_objets_screen.dart';
import '../models/pense_bete.dart';
import '../state/lieux_controller.dart';
import '../state/pense_betes_controller.dart';
import '../state/preferences_controller.dart';
import '../state/synchro_controller.dart';
import '../state/types_bouteille_controller.dart';
import '../widgets/menu_lateral.dart';
import 'agenda/agenda_screen.dart';
import 'annuaire/adresse_detail_screen.dart';
import 'annuaire/annuaire_screen.dart';
import 'bibliotheque/formulaire_livre_screen.dart';
import 'bibliotheque/liste_livres_screen.dart';
import 'bibliotheque/scanner_isbn_screen.dart';
import 'cave/formulaire_bouteille_screen.dart';
import 'cave/liste_bouteilles_screen.dart';
import 'courses/courses_screen.dart';
import 'frigo/formulaire_aliment_screen.dart';
import 'frigo/liste_aliments_screen.dart';
import 'lieux_screen.dart';
import 'pages_simples.dart';
import 'nouveautes_screen.dart';
import 'pense_betes/pense_bete_screen.dart';
import 'pense_betes/pense_betes_screen.dart';
import 'preferences_screen.dart';
import 'recherche_screen.dart';
import 'repas/recettes_screen.dart';
import 'scan_serie_screen.dart';
import 'tableau_de_bord_screen.dart';

/// Affiche la rubrique choisie dans le menu latéral.
class RacineScreen extends StatefulWidget {
  const RacineScreen({
    super.key,
    required this.bibliotheque,
    required this.cave,
    required this.types,
    required this.categories,
    required this.frigo,
    required this.bazar,
    required this.lieux,
    required this.preferences,
    required this.cuisine,
    required this.annuaire,
    required this.penseBetes,
    required this.ouvrirLien,
    required this.partager,
    this.synchro,
    this.sauvegarde,
    this.rechercheIsbn,
    this.scannerIsbn,
    this.rechercheProduit,
    this.scannerProduit,
    this.vueScanner,
    this.choisirContact,
    this.notifieur,
  });

  /// Largeur d'écran à partir de laquelle le menu peut rester ouvert.
  static const largeurMenuFixe = 720.0;

  final BibliothequeController bibliotheque;
  final CaveController cave;
  final TypesBouteilleController types;
  final CategoriesController categories;
  final FrigoController frigo;

  /// Mon bazar : les objets de la maison.
  final BazarController bazar;

  /// Emplacements (livres, cave et frigo).
  final LieuxController lieux;
  final PreferencesController preferences;

  /// Recettes, frigo, courses et agenda (rubriques Repas, Courses, Agenda).
  final Cuisine cuisine;

  /// Bonnes adresses, et ouverture de leurs liens.
  final AnnuaireController annuaire;
  final OuvrirLien ouvrirLien;
  final Partager partager;

  /// Sauvegarde et restauration dans un fichier.
  final Sauvegarde? sauvegarde;

  /// Compte en ligne et synchronisation.
  final SynchroController? synchro;

  /// Recherche des livres par ISBN et scanner de code-barres.
  final RechercheIsbn? rechercheIsbn;
  final ScannerIsbn? scannerIsbn;

  /// Produits du frigo retrouvés par leur code-barres.
  final RechercheProduit? rechercheProduit;
  final ScannerProduit? scannerProduit;

  /// Appareil photo des écrans de scan à la chaîne.
  final VueScanner? vueScanner;

  /// Notes et listes à cocher.
  final PenseBetesController penseBetes;

  /// Contacts du téléphone (annuaire).
  final ChoisirContact? choisirContact;

  /// Notifications de rappel (Android).
  final Notifieur? notifieur;

  @override
  State<RacineScreen> createState() => _RacineScreenState();
}

class _RacineScreenState extends State<RacineScreen> {
  late Section _section = widget.preferences.ecranDemarrage;

  void _ouvrir(Section s) => setState(() => _section = s);

  void _gererLieux() => _ouvrir(Section.emplacements);

  /// Recherche dans toute l'application.
  void _rechercher() => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => RechercheScreen(
        bibliotheque: widget.bibliotheque,
        cave: widget.cave,
        bazar: widget.bazar,
        cuisine: widget.cuisine,
        annuaire: widget.annuaire,
        penseBetes: widget.penseBetes,
        ouvrir: _ouvrirElement,
      ),
    ),
  );

  /// Fiche d'un élément trouvé par la recherche.
  void _ouvrirElement(BuildContext context, Object element) {
    if (element is Recette) {
      ouvrirRecette(context, widget.cuisine, element);
      return;
    }
    final Widget ecran = switch (element) {
      Livre l => FormulaireLivreScreen(
        controller: widget.bibliotheque,
        lieux: widget.lieux,
        livre: l,
        recherche: widget.rechercheIsbn,
        scanner: widget.scannerIsbn,
      ),
      Bouteille b => FormulaireBouteilleScreen(
        controller: widget.cave,
        lieux: widget.lieux,
        types: widget.types,
        bouteille: b,
        annuaire: widget.annuaire,
        ouvrirLien: widget.ouvrirLien,
        partager: widget.partager,
      ),
      Aliment a => FormulaireAlimentScreen(
        controller: widget.frigo,
        lieux: widget.lieux,
        aliment: a,
      ),
      Objet o => FormulaireObjetScreen(
        controller: widget.bazar,
        lieux: widget.lieux,
        objet: o,
      ),
      PenseBete p => PenseBeteScreen(
        controller: widget.penseBetes,
        penseBete: p,
      ),
      Adresse a => AdresseDetailScreen(
        annuaire: widget.annuaire,
        id: a.id,
        ouvrirLien: widget.ouvrirLien,
        partager: widget.partager,
      ),
      _ => const SizedBox.shrink(),
    };
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ecran));
  }

  /// Rubrique affichée : la vue d'ensemble si celle choisie a été cachée.
  Section get _affichee =>
      widget.preferences.estVisible(_section) ? _section : Section.accueil;

  Widget _ecran(Widget? menu) => switch (_affichee) {
    Section.accueil => TableauDeBordScreen(
      preferences: widget.preferences,
      cuisine: widget.cuisine,
      annuaire: widget.annuaire,
      bibliotheque: widget.bibliotheque,
      cave: widget.cave,
      frigo: widget.frigo,
      bazar: widget.bazar,
      penseBetes: widget.penseBetes,
      lieux: widget.lieux,
      onOuvrir: _ouvrir,
      onRechercher: _rechercher,
      menu: menu,
    ),
    Section.bibliotheque => ListeLivresScreen(
      controller: widget.bibliotheque,
      lieux: widget.lieux,
      menu: menu,
      onGererLieux: _gererLieux,
      recherche: widget.rechercheIsbn,
      scanner: widget.scannerIsbn,
      vueScanner: widget.vueScanner,
      preferences: widget.preferences,
    ),
    Section.cave => ListeBouteillesScreen(
      controller: widget.cave,
      lieux: widget.lieux,
      types: widget.types,
      menu: menu,
      onGererLieux: _gererLieux,
      annuaire: widget.annuaire,
      ouvrirLien: widget.ouvrirLien,
      partager: widget.partager,
      vueScanner: widget.vueScanner,
      scanner: widget.scannerProduit,
      recherche: widget.rechercheProduit,
    ),
    Section.frigo => ListeAlimentsScreen(
      preferences: widget.preferences,
      controller: widget.frigo,
      lieux: widget.lieux,
      menu: menu,
      onGererLieux: _gererLieux,
      courses: widget.cuisine.courses,
      scanner: widget.scannerProduit,
      recherche: widget.rechercheProduit,
    ),
    Section.recettes => RecettesScreen(cuisine: widget.cuisine, menu: menu),
    Section.courses => CoursesScreen(cuisine: widget.cuisine, menu: menu),
    Section.agenda => AgendaScreen(
      cuisine: widget.cuisine,
      preferences: widget.preferences,
      annuaire: widget.annuaire,
      ouvrirAdresse: (context, a) => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => AdresseDetailScreen(
            annuaire: widget.annuaire,
            id: a.id,
            ouvrirLien: widget.ouvrirLien,
            partager: widget.partager,
          ),
        ),
      ),
      menu: menu,
    ),
    Section.penseBetes => PenseBetesScreen(
      controller: widget.penseBetes,
      menu: menu,
    ),
    Section.annuaire => AnnuaireScreen(
      annuaire: widget.annuaire,
      choisirContact: widget.choisirContact,
      ouvrirLien: widget.ouvrirLien,
      partager: widget.partager,
      menu: menu,
    ),
    Section.emplacements => LieuxScreen(
      lieux: widget.lieux,
      bibliotheque: widget.bibliotheque,
      cave: widget.cave,
      frigo: widget.frigo,
      bazar: widget.bazar,
      menu: menu,
    ),
    Section.bazar => ListeObjetsScreen(
      controller: widget.bazar,
      courses: widget.cuisine.courses,
      lieux: widget.lieux,
      menu: menu,
      onGererLieux: _gererLieux,
    ),
    Section.preferences => PreferencesScreen(
      controller: widget.preferences,
      types: widget.types,
      cave: widget.cave,
      categories: widget.categories,
      frigo: widget.frigo,
      recettes: widget.cuisine.recettes,
      synchro: widget.synchro,
      ouvrirLien: widget.ouvrirLien,
      sauvegarde: widget.sauvegarde,
      notifieur: widget.notifieur,
      menu: menu,
    ),
    Section.nouveautes => NouveautesScreen(menu: menu),
    Section.aPropos => AProposScreen(menu: menu),
  };

  @override
  Widget build(BuildContext context) {
    // Bouton « précédent » (téléphone, navigateur) : depuis une rubrique, on
    // revient à la vue d'ensemble au lieu de quitter l'application.
    return PopScope(
      canPop: _affichee == Section.accueil,
      onPopInvokedWithResult: (aQuitte, _) {
        if (!aQuitte) {
          _ouvrir(Section.accueil);
        }
      },
      child: ListenableBuilder(
        listenable: widget.preferences,
        builder: (context, _) => LayoutBuilder(
          builder: (context, contraintes) {
            final fixe =
                widget.preferences.menuFixe &&
                contraintes.maxWidth >= RacineScreen.largeurMenuFixe;
            final menu = MenuLateral(
              courante: _affichee,
              onChoisir: _ouvrir,
              fixe: fixe,
              visible: widget.preferences.estVisible,
            );
            if (!fixe) {
              return _ecran(menu);
            }
            // Menu toujours visible à gauche, écran à droite (sans ☰).
            return Row(
              children: [
                SizedBox(width: MenuLateral.largeurFixe, child: menu),
                Expanded(child: _ecran(null)),
              ],
            );
          },
        ),
      ),
    );
  }
}
