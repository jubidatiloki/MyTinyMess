/// Genres de livres proposés dans le formulaire (« Autre » en dernier).
/// Par ordre alphabétique (un test le vérifie).
const genresLivre = [
  'Arts',
  'Bande dessinée',
  'Biographie',
  'Cuisine',
  'Développement personnel',
  'Essai',
  'Fantasy',
  'Histoire',
  'Jeunesse',
  'Loisirs, pratique',
  'Manga',
  'Poésie',
  'Policier, thriller',
  'Roman',
  'Science-fiction',
  'Sciences',
  'Théâtre',
  'Voyage',
  genreAutre,
];

const genreAutre = 'Autre';

/// Mots qui désignent chaque genre, en anglais (Google Books, Open Library)
/// et en français, du plus précis au plus général : « Juvenile Fiction »
/// est de la jeunesse avant d'être un roman.
const _mots = <String, List<String>>{
  'Manga': ['manga'],
  'Bande dessinée': ['comic', 'graphic novel', 'bande dessinee', 'bd'],
  'Jeunesse': ['juvenile', 'children', 'jeunesse', 'young adult', 'enfant'],
  'Science-fiction': ['science fiction', 'science-fiction', 'dystopi'],
  'Fantasy': ['fantasy', 'fantastique', 'fantastic'],
  'Policier, thriller': [
    'detective',
    'mystery',
    'crime',
    'thriller',
    'policier',
    'suspense',
    'polar',
  ],
  'Biographie': ['biograph', 'memoir', 'memoire', 'souvenirs'],
  'Histoire': ['history', 'histoire', 'historique', 'historical'],
  'Cuisine': ['cooking', 'cookery', 'cuisine', 'recipe', 'recette'],
  'Voyage': ['travel', 'voyage', 'guide'],
  'Développement personnel': [
    'self-help',
    'self help',
    'developpement personnel',
    'psycholog',
    'body mind',
  ],
  'Poésie': ['poetry', 'poesie', 'poem', 'poeme'],
  'Théâtre': ['drama', 'theatre', 'theater', 'play'],
  'Arts': ['art', 'photograph', 'music', 'musique', 'design', 'architecture'],
  'Sciences': [
    'science',
    'nature',
    'mathemat',
    'technolog',
    'computer',
    'informatique',
    'medic',
  ],
  'Essai': [
    'philosoph',
    'essay',
    'essai',
    'political',
    'politique',
    'social',
    'religion',
    'economi',
  ],
  'Loisirs, pratique': [
    'health',
    'sante',
    'sport',
    'game',
    'jeu',
    'craft',
    'hobby',
    'garden',
    'jardin',
    'house',
    'pet',
  ],
  'Roman': ['fiction', 'roman', 'novel', 'literature', 'litterature'],
};

String _simple(String t) {
  const avec = 'àâäéèêëîïôöùûüç';
  const sans = 'aaaeeeeiioouuuc';
  final b = StringBuffer();
  for (final c in t.toLowerCase().split('')) {
    final i = avec.indexOf(c);
    b.write(i < 0 ? c : sans[i]);
  }
  return b.toString();
}

/// Genre de la liste correspondant à une catégorie trouvée en ligne
/// (« Juvenile Fiction » → « Jeunesse ») ; « Autre » si elle ne ressemble à
/// aucun genre, null si rien n'a été trouvé.
String? genreDepuis(String? trouve) {
  final t = _simple((trouve ?? '').trim());
  if (t.isEmpty) {
    return null;
  }
  for (final g in genresLivre) {
    if (_simple(g) == t) {
      return g;
    }
  }
  // Mots entiers seulement : « art » ne doit pas trouver « party ».
  final mots = RegExp(r"[a-z0-9-]+").allMatches(t).map((m) => m[0]!).toList();
  final texte = ' ${mots.join(' ')} ';
  for (final e in _mots.entries) {
    for (final m in e.value) {
      if (m.contains(' ') || m.endsWith('-')) {
        if (texte.contains(' $m')) {
          return e.key;
        }
      } else if (mots.any(
        (x) => x == m || x == '${m}s' || (m.length > 4 && x.startsWith(m)),
      )) {
        return e.key;
      }
    }
  }
  return genreAutre;
}
