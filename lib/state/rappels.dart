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

/// Premier identifiant des rappels propres à un événement (puis + 1).
const _idRendezVous = 1000;

/// Nombre maximal de ces rappels programmés à la fois (Android limite les
/// notifications en attente) : les plus proches d'abord.
const _maxRendezVous = 300;

/// Rappels choisis dans les fiches de l'agenda, entre [maintenant] et
/// [jours] jours plus tard.
List<Rappel> rappelsEvenements({
  required DateTime maintenant,
  required EvenementsController evenements,
  int jours = 14,
}) {
  final debut = jourDe(maintenant);
  final fin = DateTime(debut.year, debut.month, debut.day + jours);
  final trouves = <({DateTime quand, String titre, String texte})>[];
  for (final e in evenements.elements) {
    final delais = e.rappelsEffectifs.toSet();
    if (delais.isEmpty) {
      continue;
    }
    // Un rappel « une semaine avant » concerne un jour après [fin].
    final avance = delais.reduce((a, b) => a > b ? a : b);
    final jusqua = jours + avance ~/ Evenement.minutesParJour + 1;
    for (var n = 0; n <= jusqua; n++) {
      final jour = DateTime(debut.year, debut.month, debut.day + n);
      if (!e.commenceLe(jour) ||
          (e.type == TypeEvenement.aFaire && e.faitLe(jour))) {
        continue;
      }
      final heure = e.debutLe(jour);
      if (e.heure != null && heure == null) {
        continue; // heure illisible
      }
      for (final delai in delais) {
        // Jours retirés au calendrier : même heure malgré un changement
        // d'heure entre-temps.
        final quand = DateTime(
          jour.year,
          jour.month,
          jour.day - delai ~/ Evenement.minutesParJour,
          heure?.hour ?? heureRappels,
          (heure?.minute ?? 0) - delai.remainder(Evenement.minutesParJour),
        );
        if (quand.isBefore(maintenant) || !quand.isBefore(fin)) {
          continue;
        }
        trouves.add((
          quand: quand,
          titre: '${e.type.libelle} ${_quandLisible(quand, jour, e.heure)}',
          texte: e.notes.isEmpty ? e.titre : '${e.titre} · ${e.notes}',
        ));
      }
    }
  }
  trouves.sort((a, b) => a.quand.compareTo(b.quand));
  return [
    for (final (i, r) in trouves.take(_maxRendezVous).indexed)
      Rappel(
        id: _idRendezVous + i,
        quand: r.quand,
        titre: r.titre,
        texte: r.texte,
      ),
  ];
}

/// « à 9:15 », « demain à 9:15 », « le 14/12 à 9:15 », « aujourd'hui », vu de [quand].
String _quandLisible(DateTime quand, DateTime jour, String? heure) {
  final q = jourDe(quand);
  final demain = DateTime(q.year, q.month, q.day + 1);
  return [
    if (jour == demain)
      'demain'
    else if (jour != q)
      'le ${jour.day}/${jour.month}'
    else if (heure == null)
      'aujourd\'hui',
    if (heure != null) 'à $heure',
  ].join(' ');
}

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
      ..sort(
        (a, b) => (a.heureLe(jour) ?? '').compareTo(b.heureLe(jour) ?? ''),
      );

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
/// l'agenda du jour, les anniversaires (une semaine avant, la veille et le
/// jour même) et les aliments à consommer ; et les rappels choisis pour
/// chaque événement ([rappelsEvenements]). Les rappels déjà passés sont
/// ignorés.
List<Rappel> rappelsAPrevoir({
  required DateTime maintenant,
  required FrigoController frigo,
  required EvenementsController evenements,
  required Iterable<Adresse> annuaire,
  int jours = 14,
}) {
  final resultat = rappelsEvenements(
    maintenant: maintenant,
    evenements: evenements,
    jours: jours,
  );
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
              (e) => switch (e.heureLe(jour)) {
                null => e.titreLe(jour),
                final h => '${e.titreLe(jour)} à $h',
              },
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
    // Anniversaires à venir : dans une semaine, et demain.
    for (final (decalage, sorte, quandTexte) in const [
      (7, 4, 'dans une semaine'),
      (1, 5, 'demain'),
    ]) {
      final plusTard = DateTime(jour.year, jour.month, jour.day + decalage);
      final proches = anniversairesLe(annuaire, plusTard);
      if (proches.isEmpty) {
        continue;
      }
      resultat.add(
        Rappel(
          id: base + sorte,
          quand: quand,
          titre: proches.length == 1
              ? 'Anniversaire de ${proches.single.nom} $quandTexte'
              : '${proches.length} anniversaires $quandTexte',
          texte: _liste(
            proches.map((a) {
              final age = a.anniversaire!.ageEn(plusTard.year);
              final date = '${plusTard.day}/${plusTard.month}';
              return age == null
                  ? '${a.nom} (le $date)'
                  : '${a.nom} ($age ans le $date)';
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
      '📅 ${_liste(agenda.map((e) => [?e.heureLe(jour), e.titreLe(jour)].join(' ')))}',
    if (anniversaires.isNotEmpty)
      '🎂 ${_liste(anniversaires.map((a) => a.nom))}',
    if (aSurveiller > 0)
      '⚠️ $aSurveiller aliment${aSurveiller > 1 ? 's' : ''} à consommer vite',
    if (aAcheter > 0)
      '🛒 $aAcheter article${aAcheter > 1 ? 's' : ''} à acheter',
  ];
  return lignes.isEmpty ? 'Rien de prévu aujourd\'hui.' : lignes.join('\n');
}
