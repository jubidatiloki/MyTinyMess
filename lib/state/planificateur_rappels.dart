import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/notifications.dart';
import 'agenda_controller.dart';
import 'annuaire_controller.dart';
import 'frigo_controller.dart';
import 'preferences_controller.dart';
import 'rappels.dart';

/// Reprogramme les rappels et met à jour le widget dès que le frigo,
/// l'agenda, les courses, l'annuaire ou les préférences changent.
class PlanificateurRappels {
  PlanificateurRappels({
    required this.frigo,
    required this.evenements,
    required this.courses,
    required this.annuaire,
    required this.preferences,
    this.notifieur,
    this.mettreAJourWidget,
    DateTime Function()? maintenant,
  }) : _maintenant = maintenant ?? DateTime.now;

  final FrigoController frigo;
  final EvenementsController evenements;
  final CoursesController courses;
  final AnnuaireController annuaire;
  final PreferencesController preferences;
  final Notifieur? notifieur;
  final MettreAJourWidget? mettreAJourWidget;
  final DateTime Function() _maintenant;

  late final Listenable _sources = Listenable.merge([
    frigo,
    evenements,
    courses,
    annuaire,
    preferences,
  ]);
  bool _prevu = false;

  /// Rien à faire sans notifications ni widget (navigateur, tests…).
  bool get _utile => notifieur != null || mettreAJourWidget != null;

  void demarrer() {
    if (!_utile) {
      return;
    }
    _sources.addListener(_planifier);
    _planifier();
  }

  void arreter() {
    if (_utile) {
      _sources.removeListener(_planifier);
    }
  }

  /// Plusieurs changements d'affilée : une seule mise à jour.
  void _planifier() {
    if (_prevu) {
      return;
    }
    _prevu = true;
    scheduleMicrotask(() async {
      _prevu = false;
      try {
        await actualiser();
      } catch (e) {
        debugPrint('Rappels : $e');
      }
    });
  }

  Future<void> actualiser() async {
    final maintenant = _maintenant();
    await mettreAJourWidget?.call(
      resumeDuJour(
        maintenant: maintenant,
        frigo: frigo,
        evenements: evenements,
        courses: courses,
        annuaire: annuaire.elements,
      ),
    );
    await notifieur?.programmer(
      preferences.rappels
          ? rappelsAPrevoir(
              maintenant: maintenant,
              frigo: frigo,
              evenements: evenements,
              annuaire: annuaire.elements,
            )
          : const [],
    );
  }
}
