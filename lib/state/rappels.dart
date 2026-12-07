import '../models/adresse.dart';
import '../models/agenda.dart';
import '../models/aliment.dart';
import 'agenda_controller.dart';
import 'frigo_controller.dart';

/// Une notification à programmer.
class Rappel {
  const Rappel({
    required this.id,
    required this.quand,
    required this.titre,
    required this.texte,
  });

  /// Identifiant stable (jour × 10 + sorte) : reprogrammer le remplace.
  final int id;
  final DateTime quand;
  final String titre;
  final String texte;

  @override
  String toString() => '$quand $titre : $texte';
}

/// Heure des rappels du matin.
const heureRappels = 8;

/// Événements de la journée qui méritent un rappel : tout sauf les choses
/// à faire déjà cochées. Triés par heure.
List<Evenement> evenementsARappeler(
  EvenementsController evenements,
  DateTime jour,
) =>
    evenements
        .du(jour)
        .where((e) => !(e.type == TypeEvenement.aFaire && e.faitLe(jour)))
        .toList()
      ..sort((a, b) => (a.heure ?? '').compareTo(b.heure ?? ''));

/// Personnes de l'annuaire dont c'est l'anniversaire ce jour-là.
List<Adresse> anniversairesLe(Iterable<Adresse> annuaire, DateTime jour) => [
  for (final a in annuaire)
    if (a.anniversaire != null && a.anniversaire!.en(jour.year) == jourDe(jour))
      a,
];

/// Aliments en stock à consommer ce jour-là au plus tard.
List<Aliment> alimentsAConsommerLe(FrigoController frigo, DateTime jour) => [
  for (final a in frigo.elements)
    if (a.enStock && a.joursRestants(jour) == 0) a,
];

String _liste(Iterable<String> noms) {
  final l = noms.toList();
  return l.length <= 3
      ? l.join(', ')
      : '${l.take(3).join(', ')} et ${l.length - 3} autre(s)';
}

/// Rappels des [jours] prochains jours, à [heureRappels] h chaque matin :
/// l'agenda du jour, les anniversaires et les aliments à consommer. Les
/// rappels déjà passés sont ignorés.
List<Rappel> rappelsAPrevoir({
  required DateTime maintenant,
  required FrigoController frigo,
  required EvenementsController evenements,
  required Iterable<Adresse> annuaire,
  int jours = 14,
}) {
  final resultat = <Rappel>[];
  final debut = jourDe(maintenant);
  for (var n = 0; n < jours; n++) {
    final jour = DateTime(debut.year, debut.month, debut.day + n);
    final quand = DateTime(jour.year, jour.month, jour.day, heureRappels);
    if (quand.isBefore(maintenant)) {
      continue;
    }
    final base = (n + 1) * 10;
    final agenda = evenementsARappeler(evenements, jour);
    if (agenda.isNotEmpty) {
      resultat.add(
        Rappel(
          id: base + 1,
          quand: quand,
          titre: 'Aujourd\'hui dans l\'agenda',
          texte: _liste(
            agenda.map(
              (e) => e.heure == null ? e.titre : '${e.titre} à ${e.heure}',
            ),
          ),
        ),
      );
    }
    final anniversaires = anniversairesLe(annuaire, jour);
    if (anniversaires.isNotEmpty) {
      resultat.add(
        Rappel(
          id: base + 2,
          quand: quand,
          titre: anniversaires.length == 1
              ? 'Anniversaire de ${anniversaires.single.nom}'
              : '${anniversaires.length} anniversaires aujourd\'hui',
          texte: _liste(
            anniversaires.map((a) {
              final age = a.anniversaire!.ageEn(jour.year);
              return age == null ? a.nom : '${a.nom} ($age ans)';
            }),
          ),
        ),
      );
    }
    final aliments = alimentsAConsommerLe(frigo, jour);
    if (aliments.isNotEmpty) {
      resultat.add(
        Rappel(
          id: base + 3,
          quand: quand,
          titre: 'À consommer aujourd\'hui',
          texte: _liste(aliments.map((a) => a.nomComplet)),
        ),
      );
    }
  }
  return resultat;
}

/// Résumé du jour pour le widget de l'écran d'accueil.
String resumeDuJour({
  required DateTime maintenant,
  required FrigoController frigo,
  required EvenementsController evenements,
  required CoursesController courses,
  required Iterable<Adresse> annuaire,
}) {
  final jour = jourDe(maintenant);
  final agenda = evenementsARappeler(evenements, jour);
  final anniversaires = anniversairesLe(annuaire, jour);
  final aSurveiller = frigo.nombreASurveiller;
  final aAcheter = courses.nombreAAcheter;
  final lignes = [
    if (agenda.isNotEmpty)
      '📅 ${_liste(agenda.map((e) => e.heure == null ? e.titre : '${e.heure} ${e.titre}'))}',
    if (anniversaires.isNotEmpty)
      '🎂 ${_liste(anniversaires.map((a) => a.nom))}',
    if (aSurveiller > 0)
      '⚠️ $aSurveiller aliment${aSurveiller > 1 ? 's' : ''} à consommer vite',
    if (aAcheter > 0)
      '🛒 $aAcheter article${aAcheter > 1 ? 's' : ''} à acheter',
  ];
  return lignes.isEmpty ? 'Rien de prévu aujourd\'hui.' : lignes.join('\n');
}
