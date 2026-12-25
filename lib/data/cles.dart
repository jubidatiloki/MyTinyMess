import '../state/agenda_controller.dart';
import '../state/annuaire_controller.dart';
import '../state/bazar_controller.dart';
import '../state/bibliotheque_controller.dart';
import '../state/categories_controller.dart';
import '../state/cave_controller.dart';
import '../state/contraintes_controller.dart';
import '../state/frigo_controller.dart';
import '../state/historique_courses_controller.dart';
import '../state/lieux_controller.dart';
import '../state/pense_betes_controller.dart';
import '../state/preferences_controller.dart';
import '../state/recettes_controller.dart';
import '../state/seances_controller.dart';
import '../state/types_bouteille_controller.dart';

/// Tout ce qui est enregistré par l'application.
const clesDonnees = [
  BibliothequeController.cle,
  CaveController.cle,
  TypesBouteilleController.cle,
  FrigoController.cle,
  BazarController.cle,
  CategoriesController.cle,
  CategoriesController.cleAjouts,
  RecettesController.cle,
  RecettesController.cleSuivi,
  RecettesController.clePhotos,
  ContraintesController.cle,
  CoursesController.cle,
  RepasController.cle,
  HabituelsController.cle,
  EvenementsController.cle,
  AnnuaireController.cle,
  LieuxController.cle,
  SeancesController.cle,
  HistoriqueCoursesController.cle,
  PenseBetesController.cle,
  // Anciennes clés (versions 0.3 à 0.5), fusionnées ensuite dans « lieux ».
  LieuxController.ancienneCleLivres,
  LieuxController.ancienneCleCave,
  PreferencesController.cle,
];

/// Données recopiées en ligne quand un compte est connecté (les préférences
/// et les marqueurs techniques restent propres à l'appareil).
const clesSynchronisees = [
  BibliothequeController.cle,
  CaveController.cle,
  TypesBouteilleController.cle,
  FrigoController.cle,
  BazarController.cle,
  CategoriesController.cle,
  RecettesController.cle,
  RecettesController.cleSuivi,
  RecettesController.clePhotos,
  ContraintesController.cle,
  CoursesController.cle,
  RepasController.cle,
  HabituelsController.cle,
  EvenementsController.cle,
  AnnuaireController.cle,
  LieuxController.cle,
  SeancesController.cle,
  HistoriqueCoursesController.cle,
  PenseBetesController.cle,
];
