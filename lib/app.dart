import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data/changelog.dart';
import 'data/cles.dart';
import 'data/depot.dart';
import 'data/liens.dart';
import 'data/partage_adresse.dart';
import 'data/photos.dart';
import 'data/recherche_isbn.dart';
import 'data/recherche_produit.dart';
import 'data/contacts.dart';
import 'data/notifications.dart';
import 'state/planificateur_rappels.dart';
import 'data/recherche_recettes.dart';
import 'data/sauvegarde.dart';
import 'models/recette.dart';
import 'screens/annuaire/reception_adresse.dart';
import 'screens/bibliotheque/scanner_isbn_screen.dart';
import 'screens/scan_serie_screen.dart';
import 'screens/nouveautes_dialog.dart';
import 'screens/racine_screen.dart';
import 'state/agenda_controller.dart';
import 'state/annuaire_controller.dart';
import 'state/bibliotheque_controller.dart';
import 'state/categories_controller.dart';
import 'state/cave_controller.dart';
import 'state/contraintes_controller.dart';
import 'state/cuisine.dart';
import 'state/frigo_controller.dart';
import 'state/bazar_controller.dart';
import 'state/historique_courses_controller.dart';
import 'state/lieux_controller.dart';
import 'state/pense_betes_controller.dart';
import 'state/preferences_controller.dart';
import 'state/recettes_controller.dart';
import 'state/seances_controller.dart';
import 'state/synchro_controller.dart';
import 'state/types_bouteille_controller.dart';
import 'theme.dart';
import 'version.dart';

class MyTinyMessApp extends StatefulWidget {
  const MyTinyMessApp({
    super.key,
    required this.depot,
    this.preferences,
    this.nouveautes = const [],
    this.rechercheIsbn,
    this.scannerIsbn,
    this.rechercheProduit,
    this.scannerProduit,
    this.vueScanner,
    this.choisirContact,
    this.notifieur,
    this.mettreAJourWidget,
    this.rechercheRecettes,
    this.chargerRecettesIntegrees,
    this.choisirPhoto = choisirPhotoAppareil,
    this.ouvrirLien = ouvrirLienExterne,
    this.partager = partagerNatif,
    this.liensRecus,
    this.synchro,
    this.fichierEnregistrer = enregistrerFichier,
    this.fichierChoisir = choisirFichier,
  });

  /// Fichiers de sauvegarde (remplaçables dans les tests).
  final EnregistrerFichier fichierEnregistrer;
  final ChoisirFichier fichierChoisir;

  final Depot depot;

  /// Préférences déjà chargées (par main.dart, pour ouvrir directement
  /// le bon thème). Sinon elles sont chargées ici.
  final PreferencesController? preferences;

  /// Versions à présenter à l'ouverture, après une mise à jour (vide : pas
  /// de fenêtre).
  final List<VersionApp> nouveautes;

  /// Recherche par ISBN (par défaut : en ligne) et scanner (par défaut :
  /// appareil photo, si la plateforme en a un). Remplaçables dans les tests.
  final RechercheIsbn? rechercheIsbn;
  final ScannerIsbn? scannerIsbn;

  /// Produits du frigo retrouvés par leur code-barres (Open Food Facts).
  final RechercheProduit? rechercheProduit;
  final ScannerProduit? scannerProduit;

  /// Appareil photo des écrans de scan à la chaîne.
  final VueScanner? vueScanner;

  /// Contacts du téléphone (par défaut : Android seulement).
  final ChoisirContact? choisirContact;

  /// Notifications de rappel et widget d'accueil (par défaut :
  /// Android seulement).
  final Notifieur? notifieur;
  final MettreAJourWidget? mettreAJourWidget;

  /// Recherche de recettes en ligne (par défaut : TheMealDB).
  final RechercheRecettes? rechercheRecettes;

  /// Lecture du carnet intégré (par défaut : fichier de l'appli).
  final Future<List<Recette>> Function()? chargerRecettesIntegrees;

  /// Photo d'une recette (galerie ou appareil photo).
  final ChoisirPhoto choisirPhoto;

  /// Ouverture des liens de l'annuaire (téléphone, e-mail, site, carte).
  final OuvrirLien ouvrirLien;

  /// Menu de partage de l'appareil.
  final Partager partager;

  /// Liens touchés hors de l'application (celui qui l'a ouverte, puis les
  /// suivants).
  final Stream<Uri>? liensRecus;

  /// Compte en ligne et synchronisation (null : tout reste sur l'appareil).
  final SynchroController? synchro;

  @override
  State<MyTinyMessApp> createState() => _MyTinyMessAppState();
}

class _MyTinyMessAppState extends State<MyTinyMessApp> {
  late final LieuxController _lieux;
  late final BibliothequeController _bibliotheque;
  late final CaveController _cave;
  late final TypesBouteilleController _types;
  late final CategoriesController _categories;
  late final FrigoController _frigo;
  late final BazarController _bazar;
  late final ContraintesController _contraintes;
  late final RecettesController _recettes;
  late final CoursesController _courses;
  late final RepasController _repas;
  late final HabituelsController _habituels;
  late final EvenementsController _evenements;
  late final SeancesController _seances;
  late final HistoriqueCoursesController _historique;
  late final PenseBetesController _penseBetes;
  late final AnnuaireController _annuaire;
  late final Cuisine _cuisine;
  late final PreferencesController _preferences;
  late final Notifieur? _notifieur;
  late final PlanificateurRappels _rappels;
  final _rechercheIsbn = RechercheIsbnEnLigne();
  final _rechercheProduit = RechercheProduitOpenFoodFacts();
  final _navigateur = GlobalKey<NavigatorState>();
  late final Future<void> _annuairePret;
  StreamSubscription<Uri>? _ecouteLiens;
  StreamSubscription<String>? _ecouteSynchro;

  /// Liens traités l'un après l'autre.
  Future<void> _reception = Future.value();

  @override
  void initState() {
    super.initState();
    final depot = widget.depot;
    // Emplacements (livres, cave, frigo).
    _lieux = LieuxController(depot);
    _bibliotheque = BibliothequeController(depot, lieux: _lieux)..charger();
    _cave = CaveController(depot, lieux: _lieux);
    _types = TypesBouteilleController(depot)..charger();
    _categories = CategoriesController(depot);
    _frigo = FrigoController(depot, lieux: _lieux, categories: _categories);
    _bazar = BazarController(depot, lieux: _lieux)..charger();
    // Les catégories saisies librement avant rejoignent la liste.
    Future.wait([
      _categories.charger(),
      _frigo.charger(),
    ]).then((_) => _frigo.reprendreCategories());
    _contraintes = ContraintesController(depot)..charger();
    _recettes = RecettesController(
      depot,
      contraintes: _contraintes,
      chargerIntegrees: widget.chargerRecettesIntegrees,
    )..charger();
    _courses = CoursesController(depot)..charger();
    _repas = RepasController(depot)..charger();
    _habituels = HabituelsController(depot)..charger();
    _evenements = EvenementsController(depot)..charger();
    _seances = SeancesController(depot)..charger();
    _historique = HistoriqueCoursesController(depot)..charger();
    _penseBetes = PenseBetesController(depot)..charger();
    _annuaire = AnnuaireController(depot);
    _annuairePret = _annuaire.charger();
    _cuisine = Cuisine(
      recettes: _recettes,
      frigo: _frigo,
      courses: _courses,
      repas: _repas,
      evenements: _evenements,
      enLigne: widget.rechercheRecettes ?? RechercheRecettesEnLigne(),
      cave: _cave,
      habituels: _habituels,
      seances: _seances,
      bazar: _bazar,
      historique: _historique,
      choisirPhoto: widget.choisirPhoto,
    );
    // Les anciennes zones de la cave deviennent des lieux une fois tout lu.
    Future.wait([
      _lieux.charger(),
      _cave.charger(),
    ]).then((_) => _cave.migrerZones());
    _preferences =
        widget.preferences ?? (PreferencesController(depot)..charger());
    // Rappels et widget de l'écran d'accueil (Android).
    _notifieur =
        widget.notifieur ?? (telephoneAndroid ? NotifieurAndroid() : null);
    _rappels = PlanificateurRappels(
      frigo: _frigo,
      evenements: _evenements,
      courses: _courses,
      annuaire: _annuaire,
      preferences: _preferences,
      notifieur: _notifieur,
      mettreAJourWidget:
          widget.mettreAJourWidget ??
          (telephoneAndroid ? mettreAJourWidgetAndroid : null),
    )..demarrer();
    // Liste modifiée sur un autre appareil : on la relit.
    _ecouteSynchro = widget.synchro?.depot.changements.listen((cle) {
      final c = <String, Future<void> Function()>{
        BibliothequeController.cle: _bibliotheque.charger,
        CaveController.cle: _cave.charger,
        TypesBouteilleController.cle: _types.charger,
        FrigoController.cle: _frigo.charger,
        BazarController.cle: _bazar.charger,
        CategoriesController.cle: _categories.charger,
        RecettesController.cle: _recettes.charger,
        RecettesController.cleSuivi: _recettes.charger,
        RecettesController.clePhotos: _recettes.chargerPhotos,
        ContraintesController.cle: _contraintes.charger,
        CoursesController.cle: _courses.charger,
        RepasController.cle: _repas.charger,
        HabituelsController.cle: _habituels.charger,
        EvenementsController.cle: _evenements.charger,
        AnnuaireController.cle: _annuaire.charger,
        LieuxController.cle: _lieux.charger,
        SeancesController.cle: _seances.charger,
        HistoriqueCoursesController.cle: _historique.charger,
        PenseBetesController.cle: _penseBetes.charger,
      }[cle];
      c?.call();
    });
    if (widget.nouveautes.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _montrerNouveautes());
    }
    _ecouteLiens = widget.liensRecus?.listen(
      (lien) => _reception = _reception.then((_) => _recevoir(lien)),
      onError: (_) {},
    );
  }

  /// Fenêtre des nouveautés ; la version n'est retenue qu'une fois fermée.
  Future<void> _montrerNouveautes() async {
    final contexte = _navigateur.currentContext;
    if (!mounted || contexte == null) {
      return;
    }
    await showDialog<void>(
      context: contexte,
      builder: (_) => NouveautesDialog(versions: widget.nouveautes),
    );
    if (mounted) {
      await _preferences.retenirVersion(kVersionApp);
    }
  }

  Future<void> _recevoir(Uri lien) async {
    // Annuaire lu et premier écran affiché (lien qui ouvre l'application).
    await _annuairePret;
    if (_navigateur.currentState == null) {
      await WidgetsBinding.instance.endOfFrame;
    }
    final navigateur = _navigateur.currentState;
    if (!mounted || navigateur == null) {
      return;
    }
    await recevoirAdresse(
      navigateur,
      lien: lien,
      annuaire: _annuaire,
      ouvrirLien: widget.ouvrirLien,
      partager: widget.partager,
    );
  }

  /// Relit toutes les listes (après la restauration d'une sauvegarde).
  Future<void> _rechargerTout() async {
    await _lieux.charger();
    await Future.wait([
      _bibliotheque.charger(),
      _cave.charger(),
      _types.charger(),
      _categories.charger(),
      _frigo.charger(),
      _bazar.charger(),
      _contraintes.charger(),
      _recettes.charger(),
      _courses.charger(),
      _repas.charger(),
      _habituels.charger(),
      _evenements.charger(),
      _seances.charger(),
      _historique.charger(),
      _penseBetes.charger(),
      _annuaire.charger(),
    ]);
  }

  @override
  void dispose() {
    _ecouteLiens?.cancel();
    _ecouteSynchro?.cancel();
    _rappels.arreter();
    for (final c in [
      _lieux,
      _bibliotheque,
      _cave,
      _types,
      _categories,
      _frigo,
      _bazar,
      _recettes,
      _contraintes,
      _courses,
      _repas,
      _habituels,
      _evenements,
      _seances,
      _historique,
      _penseBetes,
      _annuaire,
    ]) {
      c.dispose();
    }
    if (widget.preferences == null) {
      _preferences.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _preferences,
      builder: (context, _) => MaterialApp(
        navigatorKey: _navigateur,
        title: 'My Tiny Mess',
        debugShowCheckedModeBanner: false,
        theme: construireTheme(Brightness.light),
        darkTheme: construireTheme(Brightness.dark),
        themeMode: _preferences.theme.mode,
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: RacineScreen(
          bibliotheque: _bibliotheque,
          lieux: _lieux,
          cave: _cave,
          types: _types,
          categories: _categories,
          frigo: _frigo,
          bazar: _bazar,
          preferences: _preferences,
          cuisine: _cuisine,
          annuaire: _annuaire,
          penseBetes: _penseBetes,
          ouvrirLien: widget.ouvrirLien,
          partager: widget.partager,
          synchro: widget.synchro,
          sauvegarde: Sauvegarde(
            depot: widget.depot,
            cles: clesSynchronisees,
            recharger: _rechargerTout,
            enregistrer: widget.fichierEnregistrer,
            choisir: widget.fichierChoisir,
          ),
          rechercheIsbn: widget.rechercheIsbn ?? _rechercheIsbn,
          scannerIsbn:
              widget.scannerIsbn ??
              (scannerDisponible ? scannerIsbnCamera : null),
          rechercheProduit: widget.rechercheProduit ?? _rechercheProduit,
          scannerProduit:
              widget.scannerProduit ??
              (scannerDisponible ? scannerProduitCamera : null),
          vueScanner:
              widget.vueScanner ??
              (scannerDisponible ? vueScannerCamera : null),
          choisirContact:
              widget.choisirContact ??
              (contactsDisponibles ? choisirContactTelephone : null),
          notifieur: _notifieur,
        ),
      ),
    );
  }
}
