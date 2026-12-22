import 'package:flutter/material.dart';

import '../../models/agenda.dart';
import '../../state/agenda_controller.dart';
import '../../state/collection_controller.dart';
import '../../state/cuisine.dart';
import '../../theme.dart';
import '../../widgets/communs.dart';
import '../../widgets/icones_aliments.dart';
import '../../widgets/page.dart';
import '../repas/actions_repas.dart';
import 'habituels_screen.dart';
import 'historique_courses_screen.dart';

/// Rayon des articles dont l'aliment n'est pas connu du frigo.
const rayonDivers = 'Divers';

/// Articles regroupés par rayon, par ordre alphabétique, « Divers » en
/// dernier.
Map<String, List<ArticleCourses>> rayons(
  Iterable<ArticleCourses> articles,
  String? Function(String nom) categorieDe,
) {
  final groupes = <String, List<ArticleCourses>>{};
  for (final a in articles) {
    (groupes[categorieDe(a.nom) ?? rayonDivers] ??= []).add(a);
  }
  final noms = groupes.keys.toList()
    ..sort((a, b) {
      if ((a == rayonDivers) != (b == rayonDivers)) {
        return a == rayonDivers ? 1 : -1;
      }
      return normaliser(a).compareTo(normaliser(b));
    });
  return {for (final n in noms) n: groupes[n]!};
}

/// Rubrique « Liste de courses ».
class CoursesScreen extends StatefulWidget {
  const CoursesScreen({super.key, required this.cuisine, this.menu});

  final Cuisine cuisine;
  final Widget? menu;

  @override
  State<CoursesScreen> createState() => _CoursesScreenState();
}

class _CoursesScreenState extends State<CoursesScreen> {
  final _nouvel = TextEditingController();

  /// Ce que l'on ajoute : un objet (bazar) ou un aliment (frigo).
  bool _objet = false;

  @override
  void dispose() {
    _nouvel.dispose();
    super.dispose();
  }

  Future<void> _ajouter() async {
    final t = _nouvel.text.trim();
    if (t.isEmpty) {
      return;
    }
    final ajoute = await widget.cuisine.courses.ajouter(
      t,
      objet: _objet || widget.cuisine.estObjetConnu(t),
    );
    _nouvel.clear();
    if (!ajoute && mounted) {
      await informer(context, '« $t » est déjà dans la liste.');
    }
  }

  Future<void> _ranger() async {
    final ranges = await widget.cuisine.rangerAchats();
    final objets = ranges.where((a) => a.objet).length;
    final aliments = ranges.length - objets;
    String nombre(int n, String nom) =>
        '$n $nom${n > 1 ? 's' : ''} rangé${n > 1 ? 's' : ''}';
    if (mounted) {
      await informer(
        context,
        '${[if (aliments > 0) '${nombre(aliments, 'article')} dans le frigo', if (objets > 0) '${nombre(objets, 'objet')} dans Mon bazar'].join(', ')}.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final courses = widget.cuisine.courses;
    return PageOdv(
      titre: 'Liste de courses',
      titreWidget: ListenableBuilder(
        listenable: courses,
        builder: (context, _) {
          final n = courses.nombreAAcheter;
          return TitrePage(
            titre: 'Liste de courses',
            sousTitre: n == 0
                ? 'Rien à acheter'
                : '$n article${n > 1 ? 's' : ''} à acheter',
          );
        },
      ),
      menu: widget.menu,
      actions: [
        if (widget.cuisine.historique != null)
          IconButton(
            key: const Key('historique-courses'),
            tooltip: 'Dernières courses',
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) =>
                    HistoriqueCoursesScreen(cuisine: widget.cuisine),
              ),
            ),
          ),
        if (widget.cuisine.habituels != null)
          IconButton(
            key: const Key('produits-habituels'),
            tooltip: 'Produits habituels',
            icon: const Icon(Icons.replay_circle_filled_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => HabituelsScreen(cuisine: widget.cuisine),
              ),
            ),
          ),
      ],
      corps: ListenableBuilder(
        listenable: courses,
        builder: (context, _) {
          final aAcheter = courses.elements.where((a) => !a.coche).toList();
          final achetes = courses.elements.where((a) => a.coche).toList();
          final objets = aAcheter.where((a) => a.objet).toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              TextField(
                key: const Key('champ-article'),
                controller: _nouvel,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _ajouter(),
                decoration: InputDecoration(
                  hintText: _objet
                      ? 'Ajouter un objet (piles, ampoule…)'
                      : 'Ajouter un article (lait, pain…)',
                  prefixIcon: const Icon(Icons.add_shopping_cart),
                  suffixIcon: IconButton(
                    tooltip: 'Ajouter à la liste',
                    icon: const Icon(Icons.add),
                    onPressed: _ajouter,
                  ),
                ),
              ),
              if (widget.cuisine.bazar != null) ...[
                const SizedBox(height: 8),
                // Après l'achat, un objet va dans le bazar et pas au frigo.
                SegmentedButton<bool>(
                  key: const Key('sorte-article'),
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: false,
                      label: Text('Aliment'),
                      icon: Icon(Icons.kitchen_outlined),
                    ),
                    ButtonSegment(
                      value: true,
                      label: Text('Objet'),
                      icon: Icon(Icons.inventory_2_outlined),
                    ),
                  ],
                  selected: {_objet},
                  onSelectionChanged: (s) => setState(() => _objet = s.first),
                ),
              ],
              if (aAcheter.isEmpty && achetes.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 48),
                  child: ListeVide(
                    icone: Icons.shopping_cart_outlined,
                    message:
                        'La liste est vide.\nAjoutez des articles ici, '
                        'depuis le frigo ou depuis une recette.',
                  ),
                ),
              if (aAcheter.isNotEmpty) ...[
                const TitreSection('À acheter'),
                // Rangés par rayon (catégorie de l'aliment dans le frigo).
                for (final MapEntry(key: rayon, value: articles) in rayons(
                  aAcheter.where((a) => !a.objet),
                  widget.cuisine.frigo.categorieDe,
                ).entries) ...[
                  Padding(
                    key: Key('rayon-$rayon'),
                    padding: const EdgeInsets.fromLTRB(4, 4, 4, 6),
                    child: Row(
                      children: [
                        if (rayon == rayonDivers)
                          const Icon(Icons.shopping_basket_outlined, size: 18)
                        else
                          IconeCategorie(rayon, size: 18),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            rayon,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                  for (final a in articles)
                    _Article(article: a, cuisine: widget.cuisine),
                ],
                if (objets.isNotEmpty) ...[
                  const Padding(
                    key: Key('rayon-objets'),
                    padding: EdgeInsets.fromLTRB(4, 4, 4, 6),
                    child: Row(
                      children: [
                        Icon(
                          Icons.inventory_2_outlined,
                          size: 18,
                          color: Color(0xFFE5A23A),
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Objets',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  for (final a in objets)
                    _Article(article: a, cuisine: widget.cuisine),
                ],
              ],
              if (achetes.isNotEmpty) ...[
                const TitreSection('Dans le panier'),
                for (final a in achetes)
                  _Article(article: a, cuisine: widget.cuisine),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      key: const Key('ranger-frigo'),
                      icon: const Icon(Icons.kitchen_outlined),
                      label: Text(
                        !achetes.any((a) => a.objet)
                            ? 'Ranger les achats dans le frigo'
                            : achetes.every((a) => a.objet)
                            ? 'Ranger les achats dans le bazar'
                            : 'Ranger les achats (frigo et bazar)',
                      ),
                      onPressed: _ranger,
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.delete_sweep_outlined),
                      label: const Text('Retirer les articles cochés'),
                      onPressed: courses.supprimerCoches,
                    ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Article extends StatelessWidget {
  const _Article({required this.article, required this.cuisine});

  final ArticleCourses article;
  final Cuisine cuisine;

  @override
  Widget build(BuildContext context) {
    final p = PaletteOdv.de(context);
    final a = article;
    final details = [
      ?a.quantite,
      if (a.objet && a.coche) 'Objet',
      ?a.origine,
    ].join(' · ');
    return Padding(
      key: Key('article-${a.id}'),
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        clipBehavior: Clip.antiAlias,
        // Appui long : modifier la quantité (ou aliment / objet).
        child: GestureDetector(
          onLongPress: () => modifierQuantite(
            context,
            cuisine.courses,
            a,
            sorte: cuisine.bazar != null,
          ),
          child: CheckboxListTile(
            value: a.coche,
            onChanged: (_) => cuisine.courses.basculer(a.id),
            controlAffinity: ListTileControlAffinity.leading,
            activeColor: vertOdv,
            title: Text(
              a.nom,
              style: a.coche
                  ? TextStyle(
                      decoration: TextDecoration.lineThrough,
                      color: p.texteSecondaire,
                    )
                  : null,
            ),
            subtitle: details.isEmpty ? null : Text(details),
            secondary: IconButton(
              tooltip: 'Retirer de la liste',
              icon: const Icon(Icons.close),
              onPressed: () => cuisine.courses.supprimer(a.id),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ajoute [pas] au nombre en tête de la quantité (« 2 » → « 3 »,
/// « 500 g » → « 501 g ») ; vide, part de 1 ; sans nombre, rien ne change.
/// Jamais sous 1.
String quantitePlusMoins(String? quantite, int pas) {
  final q = (quantite ?? '').trim();
  final m = RegExp(r'^(\d+)(.*)$').firstMatch(q);
  if (m == null) {
    return q.isEmpty ? (pas > 0 ? '2' : '1') : q;
  }
  final n = int.parse(m.group(1)!) + pas;
  return '${n < 1 ? 1 : n}${m.group(2)}';
}

/// Fenêtre « Quantité » d'un article de la liste de courses. [sorte] : avec
/// le choix entre aliment et objet.
Future<void> modifierQuantite(
  BuildContext context,
  CoursesController courses,
  ArticleCourses article, {
  bool sorte = false,
}) => showDialog<void>(
  context: context,
  builder: (_) =>
      _DialogueQuantite(courses: courses, article: article, sorte: sorte),
);

class _DialogueQuantite extends StatefulWidget {
  const _DialogueQuantite({
    required this.courses,
    required this.article,
    required this.sorte,
  });

  final CoursesController courses;
  final ArticleCourses article;
  final bool sorte;

  @override
  State<_DialogueQuantite> createState() => _DialogueQuantiteState();
}

class _DialogueQuantiteState extends State<_DialogueQuantite> {
  late final _quantite = TextEditingController(text: widget.article.quantite);
  late bool _objet = widget.article.objet;

  @override
  void dispose() {
    _quantite.dispose();
    super.dispose();
  }

  void _ajuster(int pas) {
    final q = quantitePlusMoins(_quantite.text, pas);
    _quantite.value = TextEditingValue(
      text: q,
      selection: TextSelection.collapsed(offset: q.length),
    );
  }

  Future<void> _valider() async {
    await widget.courses.changerQuantite(widget.article.id, _quantite.text);
    if (_objet != widget.article.objet) {
      await widget.courses.changerSorte(widget.article.id, objet: _objet);
    }
    if (mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.article.nom),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _champQuantite(),
        if (widget.sorte)
          SwitchListTile(
            key: const Key('article-objet'),
            contentPadding: EdgeInsets.zero,
            title: const Text('C\'est un objet'),
            subtitle: const Text('Rangé dans Mon bazar'),
            value: _objet,
            onChanged: (v) => setState(() => _objet = v),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(
        key: const Key('valider-quantite'),
        onPressed: _valider,
        child: const Text('Enregistrer'),
      ),
    ],
  );

  Widget _champQuantite() => Row(
    children: [
      IconButton.outlined(
        key: const Key('quantite-moins'),
        tooltip: 'Un de moins',
        icon: const Icon(Icons.remove),
        onPressed: () => _ajuster(-1),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: TextField(
          key: const Key('champ-quantite-article'),
          controller: _quantite,
          autofocus: true,
          textAlign: TextAlign.center,
          decoration: const InputDecoration(
            labelText: 'Quantité',
            hintText: '2, 500 g, 1 l…',
          ),
          onSubmitted: (_) => _valider(),
        ),
      ),
      const SizedBox(width: 8),
      IconButton.outlined(
        key: const Key('quantite-plus'),
        tooltip: 'Un de plus',
        icon: const Icon(Icons.add),
        onPressed: () => _ajuster(1),
      ),
    ],
  );
}
