import '../state/collection_controller.dart';

const _motsVides = {
  'de',
  'des',
  'du',
  'la',
  'le',
  'les',
  'aux',
  'au',
  'en',
  'et',
  'pour',
  'avec',
  'sans',
  'une',
  'un',
  'bio',
  'frais',
  'fraiche',
  'fraiches',
};

String _singulier(String mot) =>
    mot.length > 3 && (mot.endsWith('s') || mot.endsWith('x'))
    ? mot.substring(0, mot.length - 1)
    : mot;

/// Mots significatifs d'un nom, dans l'ordre : « Pommes de terre » →
/// [pomme, terre] ; « Œufs bio » → [oeuf].
List<String> motsCles(String texte) {
  final propre = normaliser(
    texte.toLowerCase().replaceAll('œ', 'oe').replaceAll('æ', 'ae'),
  );
  return [
    for (final mot in propre.split(RegExp(r'[^a-z]+')))
      if (mot.length >= 3 && !_motsVides.contains(mot)) _singulier(mot),
  ];
}
