import 'dart:async';
import 'dart:convert';

/// Données en ligne d'un espace (étape 1 : l'espace personnel d'un compte) :
/// une collection par clé (« livres », « aliments »…), un document par
/// élément, identifié par son `id`. Le champ technique `_ordre` garde l'ordre
/// des listes.
abstract class Distant {
  /// Éléments d'une clé, à chaque changement (les siens compris).
  Stream<List<Map<String, dynamic>>> ecouter(String cle);

  /// Éléments d'une clé, une fois.
  Future<List<Map<String, dynamic>>> lire(String cle);

  /// Écrit (ajoute ou remplace) et supprime des éléments, en une fois.
  Future<void> appliquer(
    String cle, {
    List<Map<String, dynamic>> ecrits = const [],
    List<String> supprimes = const [],
  });

  /// Supprime toutes les données en ligne de l'espace.
  Future<void> toutSupprimer(List<String> cles);

  /// Crée la fiche de l'espace si besoin (avant la première écriture).
  Future<void> preparer();
}

/// Champ technique : position dans la liste.
const champOrdre = '_ordre';

/// Champs techniques : nom de qui a modifié l'élément, et quand (ISO 8601).
const champPar = '_par';
const champLe = '_le';

/// Champ technique : anciennes valeurs des champs modifiés (absent : élément
/// ajouté).
const champAvant = '_avant';

/// Éléments triés selon `_ordre` (le champ est gardé).
List<Map<String, dynamic>> ordonner(Iterable<Map<String, dynamic>> docs) {
  final liste = docs.toList()
    ..sort((a, b) {
      final oa = (a[champOrdre] as num?) ?? 0;
      final ob = (b[champOrdre] as num?) ?? 0;
      return oa != ob ? oa.compareTo(ob) : '${a['id']}'.compareTo('${b['id']}');
    });
  return liste;
}

/// Élément sans les champs techniques (`_ordre`, `_par`, `_le`,
/// `_avant`).
Map<String, dynamic> sansOrdre(Map<String, dynamic> d) => {...d}
  ..remove(champOrdre)
  ..remove(champPar)
  ..remove(champLe)
  ..remove(champAvant);

/// Anciennes valeurs des champs qui diffèrent entre [avant] et [apres]
/// (textes longs, listes et fiches remplacés par « … » pour rester léger).
Map<String, Object?> champsModifies(
  Map<String, dynamic> avant,
  Map<String, dynamic> apres,
) {
  final resultat = <String, Object?>{};
  for (final k in {...avant.keys, ...apres.keys}) {
    if (k == 'id' || k.startsWith('_')) {
      continue;
    }
    if (jsonCanonique(avant[k]) != jsonCanonique(apres[k])) {
      final v = avant[k];
      resultat[k] = switch (v) {
        null || num() || bool() => v,
        final String t when t.length <= 60 => t,
        _ => '…',
      };
    }
  }
  return resultat;
}

/// Écritures en ligne regroupées en lots : au plus [nombre] éléments et
/// [taille] caractères chacun (Firestore refuse un envoi de plus de 10 Mo,
/// vite atteint avec des photos).
List<List<Map<String, dynamic>>> enLots(
  List<Map<String, dynamic>> elements, {
  int nombre = 400,
  int taille = 4000000,
}) {
  final lots = <List<Map<String, dynamic>>>[];
  var poids = 0;
  for (final e in elements) {
    final t = jsonEncode(e).length;
    if (lots.isEmpty || lots.last.length >= nombre || poids + t > taille) {
      lots.add([]);
      poids = 0;
    }
    lots.last.add(e);
    poids += t;
  }
  return lots;
}

/// Texte JSON indépendant de l'ordre des champs (pour comparer).
String jsonCanonique(Object? v) => jsonEncode(_trier(v));

Object? _trier(Object? v) => switch (v) {
  final Map<dynamic, dynamic> m => {
    for (final k in (m.keys.map((k) => '$k').toList()..sort())) k: _trier(m[k]),
  },
  final List<dynamic> l => [for (final e in l) _trier(e)],
  final num n when n == n.roundToDouble() && n.abs() < 1e15 => n.toInt(),
  _ => v,
};

/// Espace en mémoire, pour les tests (comme Firestore : chaque écriture est
/// aussitôt renvoyée aux écoutes).
class DistantMemoire implements Distant {
  final Map<String, Map<String, String>> _donnees = {};
  final Map<String, StreamController<List<Map<String, dynamic>>>> _flux = {};

  /// Nombre de documents écrits et supprimés (coût).
  int ecritures = 0;
  int suppressions = 0;

  List<Map<String, dynamic>> _liste(String cle) => ordonner([
    for (final t in (_donnees[cle] ?? const <String, String>{}).values)
      (jsonDecode(t) as Map).cast<String, dynamic>(),
  ]);

  void _annoncer(String cle) => _flux[cle]?.add(_liste(cle));

  /// Modification faite par un autre appareil.
  void modifierAilleurs(String cle, Map<String, dynamic> element, int ordre) {
    (_donnees[cle] ??= {})['${element['id']}'] = jsonEncode({
      ...element,
      champOrdre: ordre,
    });
    _annoncer(cle);
  }

  void supprimerAilleurs(String cle, String id) {
    _donnees[cle]?.remove(id);
    _annoncer(cle);
  }

  @override
  Stream<List<Map<String, dynamic>>> ecouter(String cle) {
    final c = _flux[cle] ??= StreamController.broadcast();
    scheduleMicrotask(() => c.add(_liste(cle)));
    return c.stream;
  }

  @override
  Future<List<Map<String, dynamic>>> lire(String cle) async => _liste(cle);

  @override
  Future<void> appliquer(
    String cle, {
    List<Map<String, dynamic>> ecrits = const [],
    List<String> supprimes = const [],
  }) async {
    final d = _donnees[cle] ??= {};
    for (final e in ecrits) {
      d['${e['id']}'] = jsonEncode(e);
      ecritures++;
    }
    for (final id in supprimes) {
      d.remove(id);
      suppressions++;
    }
    _annoncer(cle);
  }

  @override
  Future<void> preparer() async {}

  @override
  Future<void> toutSupprimer(List<String> cles) async {
    for (final cle in cles) {
      _donnees.remove(cle);
      _annoncer(cle);
    }
  }
}
