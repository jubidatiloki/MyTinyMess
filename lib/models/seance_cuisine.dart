import 'agenda.dart';
import 'recette.dart';
import 'unite.dart';

/// Une recette d'une séance de batch cooking, faite [fois] fois (quantités
/// multipliées d'autant) : chaque fois donne une boîte, soit un repas.
class PlatSeance {
  const PlatSeance({required this.recetteId, this.fois = 1});

  final String recetteId;
  final int fois;

  PlatSeance avecFois(int n) =>
      PlatSeance(recetteId: recetteId, fois: n < 1 ? 1 : n);

  Map<String, dynamic> toJson() => {'recetteId': recetteId, 'fois': fois};

  factory PlatSeance.fromJson(Map<String, dynamic> json) => PlatSeance(
    recetteId: json['recetteId'] as String? ?? '',
    fois: (json['fois'] as num?)?.toInt() ?? 1,
  );
}

/// Séance de batch cooking : plusieurs recettes cuisinées le même jour
/// (n'importe lequel), puis rangées en plats préparés.
class SeanceCuisine {
  const SeanceCuisine({
    required this.id,
    required this.date,
    this.plats = const [],
  });

  /// Catégorie d'aliments des plats rangés à la fin de la séance.
  static const categoriePlats = 'Plats préparés';

  /// Unité des plats rangés : une boîte = un repas.
  static const unitePlats = 'boîte';

  /// Conservation d'un plat maison au frigo et au congélateur.
  static const joursFrigo = 3;
  static const joursCongelateur = 90;

  final String id;
  final DateTime date;
  final List<PlatSeance> plats;

  /// Identifiant de l'événement de l'agenda qui rappelle la séance.
  String get idEvenement => 'seance-$id';

  int get nombreRepas => plats.fold(0, (s, p) => s + p.fois);

  bool contient(String recetteId) => plats.any((p) => p.recetteId == recetteId);

  SeanceCuisine copie({DateTime? date, List<PlatSeance>? plats}) =>
      SeanceCuisine(
        id: id,
        date: jourDe(date ?? this.date),
        plats: plats ?? this.plats,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': jourDe(date).toIso8601String(),
    'plats': [for (final p in plats) p.toJson()],
  };

  factory SeanceCuisine.fromJson(Map<String, dynamic> json) => SeanceCuisine(
    id: json['id'] as String,
    date: jourDe(
      DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
    ),
    plats: [
      for (final p in (json['plats'] as List?) ?? const [])
        PlatSeance.fromJson((p as Map).cast<String, dynamic>()),
    ],
  );
}

/// Ingrédient de plusieurs recettes réuni en une ligne : « 5 oignons »
/// pour le curry et la bolognaise.
class IngredientCommun {
  const IngredientCommun({
    required this.nom,
    this.quantite,
    this.recettes = const [],
  });

  final String nom;
  final String? quantite;

  /// Noms des recettes qui l'utilisent.
  final List<String> recettes;

  String get libelle => quantite == null ? nom : '$quantite $nom';
}

/// Additionne des quantités : « 200 g » + « 300 g » → « 500 g »,
/// « 2 » + « 3 » → « 5 », « 1 boîte » + « 1 boîte » → « 2 boîtes ». Si les unités diffèrent : « 2 + 200 g ». Null si
/// aucune quantité n'est connue.
String? additionnerQuantites(Iterable<String?> quantites) {
  final connues = [
    for (final q in quantites)
      if (q != null && q.trim().isNotEmpty) q.trim(),
  ];
  if (connues.isEmpty) {
    return null;
  }
  final nombre = RegExp(r'^(\d+(?:[.,]\d+)?)\s*(.*)$');
  double total = 0;
  String? unite;
  for (final q in connues) {
    final m = nombre.firstMatch(q);
    // Unité au singulier, pour additionner « 1 boîte » et « 2 boîtes ».
    final u = singulierUnite(m?[2]?.toLowerCase() ?? '');
    if (m == null || (unite != null && u != unite)) {
      return connues.join(' + ');
    }
    unite = u;
    total += double.parse(m[1]!.replaceAll(',', '.'));
  }
  final arrondi = (total * 10).round() / 10;
  final texte = arrondi == arrondi.roundToDouble()
      ? arrondi.round().toString()
      : arrondi.toStringAsFixed(1).replaceAll('.', ',');
  return unite!.isEmpty
      ? texte
      : '$texte ${accorderUnite(unite, total.ceil())}';
}

/// Réunit les ingrédients (déjà multipliés) de plusieurs recettes : un même
/// ingrédient (accents, majuscules et pluriel ignorés : « oignon » et
/// « oignons ») n'apparaît qu'une fois, sous son nom le plus long.
List<IngredientCommun> reunirIngredients(
  Iterable<({Recette recette, Ingredient ingredient})> liste,
  String Function(String) normaliser,
) {
  final groupes = <String, List<({Recette recette, Ingredient ingredient})>>{};
  for (final e in liste) {
    final cle = [
      for (final mot in normaliser(e.ingredient.nom.trim()).split(' '))
        mot.length > 3 ? mot.replaceFirst(RegExp(r'[sx]$'), '') : mot,
    ].join(' ');
    groupes.putIfAbsent(cle, () => []).add(e);
  }
  return [
    for (final g in groupes.values)
      if (additionnerQuantites(g.map((e) => e.ingredient.quantite))
          case final quantite)
        IngredientCommun(
          nom: nomAccorde(
            g
                .map((e) => e.ingredient.nom.trim())
                .reduce((a, b) => b.length > a.length ? b : a),
            quantite,
          ),
          quantite: quantite,
          recettes: [
            for (final n in {for (final e in g) e.recette.nom}) n,
          ],
        ),
  ];
}

/// « boîtes » → « boîte » (premier mot seulement ; mesures inchangées).
String singulierUnite(String unite) {
  final i = unite.indexOf(' ');
  final mot = i < 0 ? unite : unite.substring(0, i);
  final suite = i < 0 ? '' : unite.substring(i);
  if (mot.length <= 3 || !RegExp(r'[sx]$').hasMatch(mot)) {
    return unite;
  }
  // « bocaux » → « bocal », « boîtes » → « boîte ».
  final base = mot.endsWith('aux')
      ? '${mot.substring(0, mot.length - 3)}al'
      : mot.substring(0, mot.length - 1);
  return '$base$suite';
}

/// « 2 » « oignon » → « oignons » : le nom s'accorde quand la quantité est
/// un simple nombre (pas « 200 g de farine »).
String nomAccorde(String nom, String? quantite) {
  final m = RegExp(r'^(\d+(?:[.,]\d+)?)$').firstMatch(quantite?.trim() ?? '');
  if (m == null) {
    return nom;
  }
  return accorderUnite(nom, double.parse(m[1]!.replaceAll(',', '.')).ceil());
}
