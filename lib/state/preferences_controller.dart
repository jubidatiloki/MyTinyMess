import 'package:flutter/material.dart';

import '../data/depot.dart';
import '../models/section.dart';

enum ChoixTheme {
  sombre('Sombre', ThemeMode.dark),
  clair('Clair', ThemeMode.light),
  systeme('Comme l\'appareil', ThemeMode.system);

  const ChoixTheme(this.libelle, this.mode);
  final String libelle;
  final ThemeMode mode;
}

/// Préférences de l'utilisateur, enregistrées sur l'appareil.
class PreferencesController extends ChangeNotifier {
  PreferencesController(this._depot);

  static const cle = 'preferences';

  final Depot _depot;
  ChoixTheme _theme = ChoixTheme.sombre;
  Section _ecranDemarrage = Section.accueil;
  bool _menuFixe = true;
  bool _agendaCalendrier = false;
  bool _epuisesVisibles = true;
  bool _joursFeries = true;
  bool _rappels = false;
  bool _sagasRegroupees = true;
  String? _versionVue;
  int? _objectifLecture;
  Set<String> _replies = {};
  Set<String> _rubriquesCachees = {};

  ChoixTheme get theme => _theme;

  /// Écran d'ouverture (la vue d'ensemble si sa rubrique est cachée).
  Section get ecranDemarrage =>
      estVisible(_ecranDemarrage) ? _ecranDemarrage : Section.accueil;

  /// Rubriques cachées du menu latéral (noms des sections).
  Set<String> get rubriquesCachees => Set.unmodifiable(_rubriquesCachees);

  bool estVisible(Section s) => !_rubriquesCachees.contains(s.name);

  /// Affiche ou cache une rubrique du menu (seulement celles qui peuvent
  /// l'être).
  Future<void> changerVisibilite(Section s, bool visible) async {
    if (!Section.masquables.contains(s)) {
      return;
    }
    if (visible) {
      _rubriquesCachees.remove(s.name);
    } else {
      _rubriquesCachees.add(s.name);
    }
    await _sauver();
  }

  /// Menu latéral toujours visible à gauche (sur les écrans assez larges).
  bool get menuFixe => _menuFixe;

  /// Agenda affiché en calendrier (mois) plutôt qu'en semaine.
  bool get agendaCalendrier => _agendaCalendrier;

  /// Aliments épuisés affichés dans la liste du frigo.
  bool get epuisesVisibles => _epuisesVisibles;

  /// Jours fériés affichés dans l'agenda.
  bool get joursFeries => _joursFeries;

  /// Notifications de rappel (péremption, agenda, anniversaires).
  bool get rappels => _rappels;

  /// Livres d'une même saga réunis sur une ligne dans la bibliothèque.
  bool get sagasRegroupees => _sagasRegroupees;

  /// Dernière version de l'application utilisée sur cet appareil, une fois
  /// ses nouveautés vues.
  String? get versionVue => _versionVue;

  /// Nombre de livres à lire dans l'année (null : pas d'objectif).
  int? get objectifLecture => _objectifLecture;

  /// Groupes d'emplacements repliés sur la vue d'ensemble : nom du type
  /// (« cave ») ou identifiant d'un emplacement.
  Set<String> get replies => Set.unmodifiable(_replies);

  Future<void> charger() async {
    final donnees = await _depot.lire(cle);
    if (donnees.isNotEmpty) {
      final p = donnees.first;
      _theme = ChoixTheme.values.firstWhere(
        (t) => t.name == p['theme'],
        orElse: () => ChoixTheme.sombre,
      );
      _ecranDemarrage = Section.demarrages.firstWhere(
        (s) => s.name == p['ecranDemarrage'],
        orElse: () => Section.accueil,
      );
      _menuFixe = p['menuFixe'] as bool? ?? true;
      _agendaCalendrier = p['agendaCalendrier'] as bool? ?? false;
      _epuisesVisibles = p['epuisesVisibles'] as bool? ?? true;
      _joursFeries = p['joursFeries'] as bool? ?? true;
      _rappels = p['rappels'] as bool? ?? false;
      _sagasRegroupees = p['sagasRegroupees'] as bool? ?? true;
      _versionVue = p['versionVue'] as String?;
      _objectifLecture = (p['objectifLecture'] as num?)?.toInt();
      _rubriquesCachees = {
        ...?(p['rubriquesCachees'] as List?)?.cast<String>(),
      };
      _replies = {...?(p['replies'] as List?)?.cast<String>()};
    }
    notifyListeners();
  }

  Future<void> changerTheme(ChoixTheme t) async {
    _theme = t;
    await _sauver();
  }

  Future<void> changerEcranDemarrage(Section s) async {
    _ecranDemarrage = s;
    await _sauver();
  }

  Future<void> changerMenuFixe(bool fixe) async {
    _menuFixe = fixe;
    await _sauver();
  }

  Future<void> changerAgendaCalendrier(bool calendrier) async {
    _agendaCalendrier = calendrier;
    await _sauver();
  }

  Future<void> changerObjectifLecture(int? objectif) async {
    _objectifLecture = objectif == null || objectif <= 0 ? null : objectif;
    await _sauver();
  }

  Future<void> changerRappels(bool actifs) async {
    _rappels = actifs;
    await _sauver();
  }

  Future<void> changerSagasRegroupees(bool regroupees) async {
    _sagasRegroupees = regroupees;
    await _sauver();
  }

  Future<void> retenirVersion(String version) async {
    _versionVue = version;
    await _sauver();
  }

  Future<void> changerJoursFeries(bool visibles) async {
    _joursFeries = visibles;
    await _sauver();
  }

  Future<void> changerEpuisesVisibles(bool visibles) async {
    _epuisesVisibles = visibles;
    await _sauver();
  }

  Future<void> basculerRepli(String groupe) async {
    if (!_replies.remove(groupe)) {
      _replies.add(groupe);
    }
    await _sauver();
  }

  Future<void> changerReplies(Set<String> groupes) async {
    _replies = {...groupes};
    await _sauver();
  }

  Future<void> _sauver() async {
    notifyListeners();
    await _depot.ecrire(cle, [
      {
        'theme': _theme.name,
        'ecranDemarrage': _ecranDemarrage.name,
        'menuFixe': _menuFixe,
        'agendaCalendrier': _agendaCalendrier,
        'epuisesVisibles': _epuisesVisibles,
        'joursFeries': _joursFeries,
        'rappels': _rappels,
        'sagasRegroupees': _sagasRegroupees,
        'versionVue': ?_versionVue,
        'objectifLecture': ?_objectifLecture,
        'rubriquesCachees': _rubriquesCachees.toList(),
        'replies': _replies.toList(),
      },
    ]);
  }
}
