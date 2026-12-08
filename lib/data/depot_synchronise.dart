import 'dart:async';
import 'dart:convert';

import '../state/collection_controller.dart';
import 'depot.dart';
import 'distant.dart';

/// Dépôt local recopié en ligne quand un compte est connecté.
///
/// - L'application lit et écrit toujours sur l'appareil (rapide, et marche
///   sans réseau) ;
/// - chaque écriture envoie en ligne seulement les éléments ajoutés, modifiés
///   ou supprimés ;
/// - les changements venus d'un autre appareil sont recopiés sur l'appareil
///   et annoncés par [changements] (l'application recharge alors la liste).
///
/// Deux modifications du même élément : la dernière arrivée l'emporte.
class DepotSynchronise implements Depot {
  DepotSynchronise(this._local, {required List<String> cles})
    : cles = Set.unmodifiable(cles);

  final Depot _local;

  /// Clés recopiées en ligne (les préférences restent propres à l'appareil).
  final Set<String> cles;

  Distant? _distant;
  final _ecoutes = <StreamSubscription<void>>[];
  final _changements = StreamController<String>.broadcast();

  /// Ce qui est en ligne, par clé : id → élément (JSON canonique).
  final Map<String, Map<String, String>> _connus = {};

  /// Position de chaque élément en ligne (champ `_ordre`), par clé.
  final Map<String, Map<String, num>> _ordres = {};
  int _prochainOrdre = DateTime.now().microsecondsSinceEpoch;

  /// Nom écrit avec chaque élément envoyé (« modifié par … »).
  String? _auteur;

  /// Dernière modification connue de chaque élément en ligne, par clé.
  final Map<String, Map<String, Modification>> _modifications = {};

  /// Horloge (remplacée dans les tests).
  DateTime Function() maintenant = DateTime.now;

  /// Clé dont les données ont changé depuis un autre appareil.
  Stream<String> get changements => _changements.stream;

  bool get connecte => _distant != null;

  /// Accès direct au stockage de l'appareil (marqueurs techniques).
  Depot get local => _local;

  @override
  Future<List<Map<String, dynamic>>> lire(String cle) => _local.lire(cle);

  @override
  Future<void> ecrire(String cle, List<Map<String, dynamic>> elements) async {
    await _local.ecrire(cle, elements);
    final distant = _distant;
    if (distant != null && cles.contains(cle)) {
      await _envoyer(distant, cle, elements);
    }
  }

  static String? _id(Map<String, dynamic> e) {
    final id = e['id'];
    // Identifiant utilisable comme nom de document Firestore.
    return id is String && id.isNotEmpty && !id.contains('/') ? id : null;
  }

  /// Envoie la différence entre [elements] et ce qui est en ligne.
  Future<void> _envoyer(
    Distant distant,
    String cle,
    List<Map<String, dynamic>> elements,
  ) async {
    final connus = _connus[cle] ??= {};
    final ordres = _ordres[cle] ??= {};
    final ecrits = <Map<String, dynamic>>[];
    final presents = <String>{};
    for (final e in elements) {
      final id = _id(e);
      if (id == null) {
        continue;
      }
      presents.add(id);
      final texte = jsonCanonique(e);
      final ancien = connus[id];
      if (ancien != texte) {
        connus[id] = texte;
        final ordre = ordres[id] ??= _prochainOrdre++;
        ecrits.add({
          ...e,
          champOrdre: ordre,
          if (_auteur != null) champPar: _auteur,
          if (_auteur != null) champLe: maintenant().toIso8601String(),
          if (_auteur != null && ancien != null)
            champAvant: champsModifies(
              (jsonDecode(ancien) as Map).cast<String, dynamic>(),
              e,
            ),
        });
      }
    }
    final supprimes = [
      for (final id in connus.keys)
        if (!presents.contains(id)) id,
    ];
    for (final id in supprimes) {
      connus.remove(id);
      ordres.remove(id);
    }
    if (ecrits.isNotEmpty || supprimes.isNotEmpty) {
      await distant.appliquer(cle, ecrits: ecrits, supprimes: supprimes);
    }
  }

  /// Retient ce qui est en ligne pour une clé ; renvoie les éléments sans
  /// les champs techniques.
  List<Map<String, dynamic>> _retenir(
    String cle,
    List<Map<String, dynamic>> enLigne,
  ) {
    final connus = _connus[cle] = {};
    final ordres = _ordres[cle] = {};
    final modifications = _modifications[cle] = {};
    final elements = <Map<String, dynamic>>[];
    for (final d in enLigne) {
      final e = sansOrdre(d);
      elements.add(e);
      final id = _id(e);
      if (id != null) {
        connus[id] = jsonCanonique(e);
        final o = d[champOrdre];
        if (o is num) {
          ordres[id] = o;
        }
        final le = DateTime.tryParse('${d[champLe] ?? ''}');
        if (le != null) {
          final avant = d[champAvant];
          modifications[id] = Modification(
            cle: cle,
            element: e,
            par: '${d[champPar] ?? '?'}',
            le: le,
            avant: avant is Map ? avant.cast<String, Object?>() : null,
          );
        }
      }
    }
    return elements;
  }

  /// Branche l'espace en ligne. [reunir] (première connexion sur cet
  /// appareil) : les données de l'appareil et celles en ligne sont réunies,
  /// sans rien perdre. Sinon, ce qui est en ligne fait foi.
  Future<void> connecter(
    Distant distant, {
    required bool reunir,
    String? auteur,
  }) async {
    deconnecter();
    _auteur = auteur;
    await distant.preparer();
    final enLignes = {for (final cle in cles) cle: await distant.lire(cle)};
    // Espace en ligne entièrement vide (supprimé, ou jamais rempli) : les
    // données de l'appareil sont renvoyées au lieu d'être effacées.
    final vide = enLignes.values.every((l) => l.isEmpty);
    for (final cle in cles) {
      final enLigne = _retenir(cle, enLignes[cle]!);
      final local = await _local.lire(cle);
      final liste = reunir || vide
          ? reunirListes(cle, enLigne, local)
          : enLigne;
      if (jsonCanonique(liste) != jsonCanonique(local)) {
        await _local.ecrire(cle, liste);
        _changements.add(cle);
      }
      await _envoyer(distant, cle, liste);
    }
    _distant = distant;
    for (final cle in cles) {
      _ecoutes.add(
        distant
            .ecouter(cle)
            .listen((enLigne) => _recevoir(cle, enLigne), onError: (_) {}),
      );
    }
  }

  Future<void> _recevoir(String cle, List<Map<String, dynamic>> enLigne) async {
    if (_distant == null) {
      return;
    }
    final elements = _retenir(cle, enLigne);
    final local = await _local.lire(cle);
    if (jsonCanonique(elements) != jsonCanonique(local)) {
      await _local.ecrire(cle, elements);
      _changements.add(cle);
    }
  }

  /// Arrête la synchronisation ; les données restent sur l'appareil.
  void deconnecter() {
    for (final e in _ecoutes) {
      e.cancel();
    }
    _ecoutes.clear();
    _distant = null;
    _connus.clear();
    _ordres.clear();
    _modifications.clear();
    _auteur = null;
  }

  /// Dernières modifications en ligne (la plus récente en premier).
  List<Modification> dernieresModifications({int nombre = 50}) {
    final toutes = [for (final m in _modifications.values) ...m.values]
      ..sort((a, b) => b.le.compareTo(a.le));
    return toutes.take(nombre).toList();
  }

  /// Réunit deux listes par `id` (l'élément en ligne l'emporte). Les
  /// catégories d'aliments sont aussi réunies par nom : chaque appareil a
  /// créé les siennes au premier lancement.
  static List<Map<String, dynamic>> reunirListes(
    String cle,
    List<Map<String, dynamic>> enLigne,
    List<Map<String, dynamic>> local,
  ) {
    final ids = {for (final e in enLigne) e['id']};
    final noms = {
      if (cle == 'categoriesAliment')
        for (final e in enLigne) normaliser('${e['nom']}'),
    };
    return [
      ...enLigne,
      for (final e in local)
        if (!ids.contains(e['id']) &&
            !(cle == 'categoriesAliment' &&
                noms.contains(normaliser('${e['nom']}'))))
          e,
    ];
  }
}

/// Dernière modification d'un élément en ligne : qui, quand.
class Modification {
  const Modification({
    required this.cle,
    required this.element,
    required this.par,
    required this.le,
    this.avant,
  });

  /// Clé de la liste (« livres », « aliments »…).
  final String cle;
  final Map<String, dynamic> element;
  final String par;
  final DateTime le;

  /// Anciennes valeurs des champs modifiés ; null : élément ajouté.
  final Map<String, Object?>? avant;

  bool get ajout => avant == null;
}
