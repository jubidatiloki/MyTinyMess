/// Dates qui reviennent chaque année : jours fériés (France) et
/// anniversaires des personnes de l'annuaire.
library;

/// Dimanche de Pâques (calendrier grégorien, méthode de Meeus).
DateTime paques(int annee) {
  final a = annee % 19;
  final b = annee ~/ 100;
  final c = annee % 100;
  final d = b ~/ 4;
  final e = b % 4;
  final f = (b + 8) ~/ 25;
  final g = (b - f + 1) ~/ 3;
  final h = (19 * a + b - d - g + 15) % 30;
  final i = c ~/ 4;
  final k = c % 4;
  final l = (32 + 2 * e + 2 * i - h - k) % 7;
  final m = (a + 11 * h + 22 * l) ~/ 451;
  final mois = (h + l - 7 * m + 114) ~/ 31;
  final jour = (h + l - 7 * m + 114) % 31 + 1;
  return DateTime(annee, mois, jour);
}

final _feries = <int, Map<DateTime, String>>{};

/// Les 11 jours fériés de France (métropole) d'une année.
Map<DateTime, String> joursFeries(int annee) => _feries.putIfAbsent(annee, () {
  final p = paques(annee);
  DateTime apresPaques(int jours) => DateTime(p.year, p.month, p.day + jours);
  return {
    DateTime(annee, 1, 1): 'Jour de l\'an',
    apresPaques(1): 'Lundi de Pâques',
    DateTime(annee, 5, 1): 'Fête du Travail',
    DateTime(annee, 5, 8): 'Victoire 1945',
    apresPaques(39): 'Ascension',
    apresPaques(50): 'Lundi de Pentecôte',
    DateTime(annee, 7, 14): 'Fête nationale',
    DateTime(annee, 8, 15): 'Assomption',
    DateTime(annee, 11, 1): 'Toussaint',
    DateTime(annee, 11, 11): 'Armistice 1918',
    DateTime(annee, 12, 25): 'Noël',
  };
});

/// Nom du jour férié de ce jour, ou null.
String? jourFerie(DateTime jour) =>
    joursFeries(jour.year)[DateTime(jour.year, jour.month, jour.day)];

/// Date d'anniversaire : jour et mois, année de naissance facultative.
class Anniversaire {
  const Anniversaire(this.jour, this.mois, [this.annee]);

  final int jour;
  final int mois;
  final int? annee;

  /// « 12/03 » ou « 12/03/1985 » (aussi « 12-3-85 » ou « 12.03 ») ; null
  /// si la date n'existe pas ou n'est pas lisible.
  static Anniversaire? lire(String? texte) {
    final m = RegExp(
      r'^(\d{1,2})[/.\- ](\d{1,2})(?:[/.\- ](\d{2}|\d{4}))?$',
    ).firstMatch((texte ?? '').trim());
    if (m == null) {
      return null;
    }
    final jour = int.parse(m[1]!);
    final mois = int.parse(m[2]!);
    var annee = m[3] == null ? null : int.parse(m[3]!);
    if (annee != null && m[3]!.length == 2) {
      // « 85 » → 1985, « 12 » → 2012 (jamais dans le futur).
      final siecle = DateTime.now().year ~/ 100 * 100;
      annee += annee + siecle > DateTime.now().year ? siecle - 100 : siecle;
    }
    // 29 février accepté sans année (ou une année bissextile).
    final verif = DateTime(annee ?? 2000, mois, jour);
    if (mois < 1 || mois > 12 || verif.month != mois || verif.day != jour) {
      return null;
    }
    if (annee != null && annee > DateTime.now().year) {
      return null;
    }
    return Anniversaire(jour, mois, annee);
  }

  /// Jour de l'anniversaire une année donnée (29 février → 28 février les
  /// années non bissextiles).
  DateTime en(int an) {
    final d = DateTime(an, mois, jour);
    return d.month == mois ? d : DateTime(an, mois + 1, 0);
  }

  /// Âge atteint cette année-là (null sans année de naissance).
  int? ageEn(int an) => annee == null || an <= annee! ? null : an - annee!;

  @override
  String toString() =>
      '${jour.toString().padLeft(2, '0')}/${mois.toString().padLeft(2, '0')}'
      '${annee == null ? '' : '/$annee'}';

  @override
  bool operator ==(Object other) =>
      other is Anniversaire &&
      other.jour == jour &&
      other.mois == mois &&
      other.annee == annee;

  @override
  int get hashCode => Object.hash(jour, mois, annee);
}
