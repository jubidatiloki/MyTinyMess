import 'mots.dart';
import 'recette.dart';

/// Régime ou allergie à respecter dans les recettes proposées.
enum Regime {
  vegetarien('Végétarien', 'Ni viande, ni poisson', [
    ..._viande,
    ..._poisson,
    ..._fruitsDeMer,
  ]),
  vegan('Végan', 'Aucun produit d\'origine animale', [
    ..._viande,
    ..._poisson,
    ..._fruitsDeMer,
    ..._laitier,
    ..._oeuf,
    _Aliments('miel honey'),
  ]),
  sansPorc('Sans porc', 'Porc et charcuterie', _porc),
  sansPoisson('Sans poisson ni fruits de mer', 'Crustacés compris', [
    ..._poisson,
    ..._fruitsDeMer,
  ]),
  sansAlcool('Sans alcool', 'Vin, bière, liqueurs…', _alcool),
  sansGluten('Sans gluten', 'Blé, pâtes, pain, semoule…', _gluten),
  sansLait('Sans produits laitiers', 'Lait, beurre, crème, fromage', _laitier),
  sansOeuf('Sans œuf', 'Mayonnaise et meringue comprises', _oeuf),
  sansFruitsACoque(
    'Sans fruits à coque',
    'Noix, amandes, noisettes…',
    _fruitsACoque,
  ),
  sansArachide('Sans arachide', 'Cacahuètes', _arachide),
  sansSoja('Sans soja', 'Sauce soja et tofu compris', _soja);

  const Regime(this.libelle, this.detail, this._interdits);

  final String libelle;
  final String detail;
  final List<_Aliments> _interdits;

  bool interdit(String ingredient) =>
      _interdits.any((a) => a.contient(ingredient));
}

/// Mots qui désignent des aliments (séparés par des espaces ; « a+b » : les
/// deux mots ensemble), sauf si l'ingrédient contient aussi un mot de
/// [sauf] : « lait » mais pas « lait de coco ».
class _Aliments {
  const _Aliments(this.mots, {this.sauf = ''});

  final String mots;
  final String sauf;

  static final _lus = <String, List<List<String>>>{};

  static List<List<String>> _lire(String texte) => _lus[texte] ??= [
    for (final m in texte.split(' '))
      if (m.isNotEmpty) motsCles(m.replaceAll('+', ' ')),
  ];

  bool contient(String ingredient) {
    final presents = _motsDe(ingredient);
    return _lire(mots).any((m) => m.every(presents.contains)) &&
        !_lire(sauf).any((m) => m.every(presents.contains));
  }
}

final _memoire = <String, List<String>>{};

List<String> _motsDe(String ingredient) {
  if (_memoire.length > 5000) {
    _memoire.clear();
  }
  return _memoire[ingredient] ??= motsCles(ingredient);
}

// Noms français, puis anglais (recettes trouvées en ligne).
const _vegetal =
    'vegetal vegetale vegetarien vegetarienne vegan soja tofu '
    'seitan lentille vegetable vegetarian';

const _porc = [
  _Aliments('porc pork gelatine gelatin'),
  _Aliments(
    'lardon lard jambon saucisse saucisson chorizo bacon pancetta coppa '
    'prosciutto salami mortadelle rillettes andouille andouillette boudin '
    'chipolata knack charcuterie guanciale filet+mignon ham sausage',
    sauf:
        'volaille dinde poulet boeuf canard agneau turkey chicken beef '
        '$_vegetal',
  ),
];

const _viande = [
  ..._porc,
  _Aliments(
    'viande boeuf veau agneau mouton lapin poulet dinde canard volaille poule '
    'pintade caille oie lardon jambon saucisse steak steack gigot magret foie '
    'merguez cotelette rillettes terrine nuggets escalope bavette entrecote '
    'rumsteck cordon+bleu gesier escargot chevreuil sanglier '
    'beef chicken lamb turkey duck veal meat goat+meat rabbit mince',
    sauf: _vegetal,
  ),
];

const _poisson = [
  _Aliments(
    'poisson saumon thon cabillaud morue colin lieu merlu merlan sardine '
    'maquereau truite dorade daurade bar sole anchois hareng haddock lotte '
    'raie surimi tarama espadon fletan rouget eglefin nuoc worcestershire '
    'fish salmon tuna cod anchovy anchovies mackerel trout halibut',
    sauf: _vegetal,
  ),
];

const _fruitsDeMer = [
  _Aliments(
    'fruits+mer crustace crevette gambas huitre crabe homard langouste '
    'langoustine saint+jacques calamar encornet poulpe seiche palourde bulot '
    'bigorneau escargot shrimp prawn mussel crab lobster squid scallop oyster '
    'clam',
  ),
  _Aliments('moule', sauf: 'beurre'),
];

const _fromages = _Aliments(
  'fromage parmesan gruyere emmental comte mozzarella reblochon chevre cheddar '
  'feta ricotta mascarpone roquefort camembert brie raclette burrata halloumi '
  'gorgonzola cantal beaufort morbier munster pecorino boursin pesto cheese',
  sauf: 'vegetal vegan',
);

const _laitier = [
  _fromages,
  _Aliments(
    'lait creme beurre yaourt yogourt bechamel skyr faisselle petit+suisse '
    'kefir milk cream butter yogurt yoghurt',
    sauf:
        'coco amande soja avoine riz noisette cacahuete cacao cajou marron '
        'vegetal vegetale vegan coconut almond peanut soy oat',
  ),
];

const _oeuf = [
  _Aliments('oeuf mayonnaise meringue brioche egg', sauf: 'vegan'),
];

const _gluten = [
  _Aliments(
    'farine pain pate nouille semoule vermicelle galette tortilla crepe '
    'flour noodle pasta bread',
    sauf:
        'mais riz sarrasin pois+chiche chataigne coco amande lentille '
        'konjac soja gluten curry fruits sesame miso piment datte pistache '
        'arachide rice corn coconut almond',
  ),
  _Aliments(
    'ble spaghetti lasagne macaroni penne tagliatelle linguine fusilli '
    'farfalle coquillettes ravioli tortellini gnocchi crozets boulgour '
    'couscous orge seigle epeautre avoine biscuit biscotte chapelure panko '
    'crouton brioche baguette croissant pizza filo biere seitan speculoos '
    'sauce+soja wheat barley breadcrumbs beer soy+sauce',
    sauf: 'gluten',
  ),
];

const _alcool = [
  _Aliments(
    'vin biere rhum cognac armagnac porto marsala madere whisky whiskey vodka '
    'gin kirsch liqueur champagne cidre calvados pastis marnier cointreau '
    'amaretto martini prosecco sake mirin limoncello alcool '
    'wine beer brandy rum sherry cider',
    sauf: 'vinaigre vinegar',
  ),
];

const _fruitsACoque = [
  _Aliments('noix', sauf: 'coco muscade jacques veau beurre jambon'),
  _Aliments(
    'amande noisette pistache pecan macadamia cajou pralin praline nougat '
    'nutella frangipane almond walnut hazelnut cashew pistachio',
  ),
];

const _arachide = [_Aliments('cacahuete cacahouete arachide peanut')];
const _soja = [_Aliments('soja tofu edamame miso tempeh soy soya')];

/// Familles reconnues quand on exclut un aliment : exclure « poisson »
/// exclut aussi le saumon et le thon.
const _familles = <String, List<_Aliments>>{
  'viande': _viande,
  'porc': _porc,
  'charcuterie': _porc,
  'poisson': _poisson,
  'fruits de mer': _fruitsDeMer,
  'crustaces': _fruitsDeMer,
  'fromage': [_fromages],
  'laitages': _laitier,
  'produits laitiers': _laitier,
  'lactose': _laitier,
  'gluten': _gluten,
  'alcool': _alcool,
  'oeuf': _oeuf,
  'fruits a coque': _fruitsACoque,
  'noix': [
    _Aliments('noix walnut', sauf: 'coco muscade jacques veau beurre jambon'),
  ],
  'arachide': _arachide,
  'cacahuete': _arachide,
  'soja': _soja,
};

/// Aliments différents malgré un nom proche : exclure « pomme » n'exclut pas
/// les pommes de terre.
const _confusions = {
  'pomme': 'terre',
  'lait': 'coco amande soja avoine riz',
  'creme': 'coco soja marron',
  'beurre': 'cacahuete cacao',
  'vin': 'vinaigre',
  'cidre': 'vinaigre',
  'riz': 'vinaigre',
  'chou': 'fleur bruxelles',
  'patate': 'douce',
};

/// Noms anglais des aliments souvent exclus (recettes en ligne).
const _anglais = {
  'champignon': 'mushroom',
  'tomate': 'tomato tomatoes',
  'oignon': 'onion',
  'ail': 'garlic',
  'coriandre': 'coriander cilantro',
  'poivron': 'pepper+red pepper+green bell+pepper',
  'piment': 'chilli chili',
  'aubergine': 'aubergine eggplant',
  'courgette': 'courgette zucchini',
  'epinard': 'spinach',
  'carotte': 'carrot',
  'concombre': 'cucumber',
  'celeri': 'celery',
  'chou': 'cabbage',
  'olive': 'olive',
  'avocat': 'avocado',
  'chocolat': 'chocolate',
  'fraise': 'strawberry strawberries',
  'pomme': 'apple',
  'banane': 'banana',
  'citron': 'lemon',
  'gingembre': 'ginger',
  'persil': 'parsley',
  'betterave': 'beetroot',
};

/// Un ingrédient (ou un nom de recette) contient-il l'aliment exclu ?
bool contientAliment(String texte, String aliment) {
  final cherches = motsCles(aliment);
  if (cherches.isEmpty) {
    return false;
  }
  final cle = cherches.join(' ');
  for (final MapEntry(key: nom, value: famille) in _familles.entries) {
    if (motsCles(nom).join(' ') == cle) {
      return famille.any((a) => a.contient(texte));
    }
  }
  final presents = _motsDe(texte);
  return (cherches.every(presents.contains) &&
          !motsCles(_confusions[cle] ?? '').any(presents.contains)) ||
      _Aliments(_anglais[cle] ?? '').contient(texte);
}

/// Une contrainte alimentaire du foyer : un [regime], ou un [aliment] à
/// exclure.
class Contrainte {
  /// Enregistrée par une version plus récente : gardée telle quelle.
  Contrainte._inconnue(Map<String, dynamic> json)
    : id = '${json['id']}',
      regime = null,
      aliment = null,
      _brut = json;

  Contrainte.regime(Regime this.regime)
    : id = 'regime-${regime.name}',
      aliment = null,
      _brut = null;

  /// L'identifiant vient du nom : un même aliment n'est là qu'une fois.
  Contrainte.aliment(String this.aliment)
    : id = 'exclu-${motsCles(aliment).join('-')}',
      regime = null,
      _brut = null;

  final String id;
  final Regime? regime;
  final String? aliment;
  final Map<String, dynamic>? _brut;

  bool get connue => _brut == null;

  /// « Végétarien », « Sans champignons ».
  String get libelle =>
      regime?.libelle ?? 'Sans ${(aliment ?? '?').toLowerCase()}';

  /// Ingrédients de [r] qui ne respectent pas la contrainte.
  List<String> interditsDans(Recette r) {
    if (!connue) {
      return const [];
    }
    bool interdit(String texte) =>
        regime?.interdit(texte) ?? contientAliment(texte, aliment!);
    final noms = [
      for (final i in r.ingredients)
        if (interdit(i.nom)) i.nom,
    ];
    // Aliment exclu cité seulement dans le nom de la recette.
    return noms.isEmpty &&
            (aliment != null || r.ingredients.isEmpty) &&
            interdit(r.nom)
        ? [r.nom]
        : noms;
  }

  Map<String, dynamic> toJson() =>
      _brut ??
      {'id': id, 'nom': libelle, 'regime': ?regime?.name, 'aliment': ?aliment};

  factory Contrainte.fromJson(Map<String, dynamic> json) {
    final aliment = json['aliment'];
    if (aliment is String && motsCles(aliment).isNotEmpty) {
      return Contrainte.aliment(aliment);
    }
    final regime = Regime.values
        .where((r) => r.name == json['regime'])
        .firstOrNull;
    return regime == null
        ? Contrainte._inconnue(json)
        : Contrainte.regime(regime);
  }
}

/// Contrainte non respectée par une recette, et les ingrédients en cause.
typedef Conflit = ({Contrainte contrainte, List<String> ingredients});
