import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../models/agenda.dart';
import '../../models/recette.dart';
import '../../models/seance_cuisine.dart';
import '../../state/agenda_controller.dart';
import '../../state/collection_controller.dart';
import '../../state/cuisine.dart';
import '../../widgets/communs.dart';
import '../../widgets/page.dart';
import '../agenda/recap_menu_screen.dart';

/// « 1 repas », « 3 repas ».
String _repas(int n) => '$n repas';

String _boites(int n) => '$n boîte${n > 1 ? 's' : ''}';

/// Batch cooking : les séances prévues, et « Nouvelle séance ».
class SeancesScreen extends StatelessWidget {
  const SeancesScreen({super.key, required this.cuisine});

  final Cuisine cuisine;

  static Future<void> ouvrirSeance(
    BuildContext context,
    Cuisine cuisine,
    SeanceCuisine seance,
  ) async {
    final message = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => SeanceScreen(cuisine: cuisine, seance: seance),
      ),
    );
    if (message != null && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final seances = cuisine.seances;
    return Scaffold(
      appBar: AppBar(title: const TitreLong('Batch cooking')),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('nouvelle-seance'),
        icon: const Icon(Icons.add),
        label: const Text('Nouvelle séance'),
        onPressed: () => ouvrirSeance(
          context,
          cuisine,
          SeanceCuisine(id: const Uuid().v4(), date: jourDe(DateTime.now())),
        ),
      ),
      body: ListenableBuilder(
        listenable: cuisine.tout,
        builder: (context, _) {
          final liste = seances?.triees ?? const <SeanceCuisine>[];
          return ListView(
            padding: margesCentrees(context),
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(4, 12, 4, 8),
                child: Text(
                  'Cuisinez plusieurs recettes le même jour, au jour de votre '
                  'choix : une seule liste de courses, les préparations '
                  'communes faites en une fois, puis les plats rangés au '
                  'frigo ou au congélateur et répartis dans le menu.',
                ),
              ),
              if (liste.isEmpty)
                const Card(
                  child: ListTile(
                    key: Key('aucune-seance'),
                    leading: Icon(Icons.soup_kitchen_outlined),
                    title: Text('Aucune séance prévue'),
                    subtitle: Text('Choisissez le jour et les recettes.'),
                  ),
                )
              else ...[
                const TitreSection('Séances prévues'),
                for (final s in liste)
                  Card(
                    child: ListTile(
                      key: Key('seance-${s.id}'),
                      leading: const Icon(Icons.soup_kitchen_outlined),
                      title: Text(
                        jourEnLettres(s.date),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        [
                          for (final p in cuisine.platsDe(s)) p.recette.nom,
                        ].join(', '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => ouvrirSeance(context, cuisine, s),
                    ),
                  ),
              ],
              const SizedBox(height: 80),
            ],
          );
        },
      ),
    );
  }
}

/// Une séance : jour, recettes (× N), courses, préparations communes, pas
/// à pas, puis « Séance terminée ». Chaque changement est enregistré.
class SeanceScreen extends StatefulWidget {
  const SeanceScreen({super.key, required this.cuisine, required this.seance});

  final Cuisine cuisine;
  final SeanceCuisine seance;

  @override
  State<SeanceScreen> createState() => _SeanceScreenState();
}

class _SeanceScreenState extends State<SeanceScreen> {
  late SeanceCuisine _s = widget.seance;

  /// Étapes cochées (« recette-numéro »), le temps de la séance.
  final _faites = <String>{};

  Cuisine get _c => widget.cuisine;

  bool get _enregistree => _c.seances?.parId(_s.id) != null;

  Future<void> _changer(SeanceCuisine s) async {
    setState(() => _s = s);
    await _c.enregistrerSeance(s);
  }

  void _message(String texte) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texte)));

  Future<void> _choisirJour() async {
    final aujourdhui = jourDe(DateTime.now());
    final debut = _s.date.isBefore(aujourdhui) ? _s.date : aujourdhui;
    final jour = await showDatePicker(
      context: context,
      initialDate: _s.date,
      firstDate: debut,
      lastDate: DateTime(aujourdhui.year + 1, aujourdhui.month),
      helpText: 'Jour de la séance',
    );
    if (jour != null) {
      await _changer(_s.copie(date: jour));
    }
  }

  Future<void> _ajouterRecette() async {
    final r = await Navigator.push<Recette>(
      context,
      MaterialPageRoute(
        builder: (_) => _ChoixRecetteScreen(cuisine: _c, seance: _s),
      ),
    );
    if (r != null && !_s.contient(r.id)) {
      await _changer(
        _s.copie(
          plats: [
            ..._s.plats,
            PlatSeance(recetteId: r.id),
          ],
        ),
      );
    }
  }

  Future<void> _changerFois(String id, int delta) => _changer(
    _s.copie(
      plats: [
        for (final p in _s.plats)
          p.recetteId == id ? p.avecFois(p.fois + delta) : p,
      ],
    ),
  );

  Future<void> _retirer(String id) =>
      _changer(_s.copie(plats: [..._s.plats.where((p) => p.recetteId != id)]));

  Future<void> _versCourses(List<IngredientCommun> achats) async {
    var n = 0;
    for (final a in achats) {
      if (await _c.courses.ajouter(
        a.nom,
        quantite: a.quantite,
        origine: 'Batch cooking',
      )) {
        n++;
      }
    }
    if (mounted) {
      _message(
        n == 0
            ? 'Tout est déjà sur la liste de courses.'
            : '$n article${n > 1 ? 's' : ''} ajouté${n > 1 ? 's' : ''} à '
                  'la liste de courses.',
      );
    }
  }

  Future<void> _supprimer() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer la séance ?'),
        content: const Text(
          'La séance et son rappel dans l\'agenda seront retirés. Les '
          'recettes restent dans le carnet.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            key: const Key('confirmer-suppression-seance'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _c.supprimerSeance(_s);
      if (mounted) {
        Navigator.pop(context, 'Séance supprimée.');
      }
    }
  }

  Future<void> _terminer() async {
    final message = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => RangementScreen(cuisine: _c, seance: _s),
      ),
    );
    if (message != null && mounted) {
      Navigator.pop(context, message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const TitreLong('Séance de batch cooking'),
        actions: [
          if (_enregistree)
            IconButton(
              key: const Key('supprimer-seance'),
              tooltip: 'Supprimer la séance',
              icon: const Icon(Icons.delete_outline),
              onPressed: _supprimer,
            ),
        ],
      ),
      body: ListenableBuilder(
        listenable: _c.tout,
        builder: (context, _) {
          final plats = _c.platsDe(_s);
          final achats = _c.aAcheterPourSeance(_s);
          final communs = _c.preparationsCommunes(_s);
          return ListView(
            padding: margesCentrees(context),
            children: [
              Card(
                child: ListTile(
                  key: const Key('date-seance'),
                  leading: const Icon(Icons.event_outlined),
                  title: const Text('Jour de la séance'),
                  subtitle: Text(jourEnLettres(_s.date)),
                  trailing: const Icon(Icons.edit_calendar_outlined),
                  onTap: _choisirJour,
                ),
              ),
              TitreSection(
                plats.isEmpty
                    ? 'Recettes'
                    : 'Recettes (${_repas(_s.nombreRepas)})',
              ),
              for (final (:recette, :fois) in plats)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                recette.nom,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                fois == 1
                                    ? '1 fois la recette · 1 repas'
                                    : '$fois fois la recette · '
                                          '${_repas(fois)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          key: Key('moins-${recette.id}'),
                          tooltip: 'Une fois de moins',
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: fois > 1
                              ? () => _changerFois(recette.id, -1)
                              : null,
                        ),
                        Text('× $fois', key: Key('fois-${recette.id}')),
                        IconButton(
                          key: Key('plus-${recette.id}'),
                          tooltip: 'Une fois de plus',
                          icon: const Icon(Icons.add_circle_outline),
                          onPressed: () => _changerFois(recette.id, 1),
                        ),
                        IconButton(
                          key: Key('retirer-plat-${recette.id}'),
                          tooltip: 'Retirer de la séance',
                          icon: const Icon(Icons.close),
                          onPressed: () => _retirer(recette.id),
                        ),
                      ],
                    ),
                  ),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  key: const Key('ajouter-recette-seance'),
                  icon: const Icon(Icons.add),
                  label: const Text('Ajouter une recette'),
                  onPressed: _ajouterRecette,
                ),
              ),
              if (plats.isNotEmpty) ...[
                TitreSection('À acheter (${achats.length})'),
                if (achats.isEmpty)
                  const Padding(
                    key: Key('seance-rien-a-acheter'),
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'Rien à acheter : tout est au frigo ou déjà sur la '
                      'liste de courses.',
                    ),
                  )
                else ...[
                  Card(
                    child: Column(
                      children: [
                        for (final a in achats)
                          ListTile(
                            dense: true,
                            leading: const Icon(Icons.shopping_basket_outlined),
                            title: Text(
                              a.libelle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              a.recettes.join(', '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                    ),
                  ),
                  FilledButton.tonalIcon(
                    key: const Key('seance-vers-courses'),
                    icon: const Icon(Icons.add_shopping_cart),
                    label: const Text('Ajouter à la liste de courses'),
                    onPressed: () => _versCourses(achats),
                  ),
                ],
                if (communs.isNotEmpty) ...[
                  const TitreSection('À préparer en une fois'),
                  Card(
                    key: const Key('preparations-communes'),
                    child: Column(
                      children: [
                        for (final c in communs)
                          ListTile(
                            dense: true,
                            leading: const Icon(Icons.content_cut),
                            title: Text(
                              c.libelle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              c.recettes.join(', '),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                const TitreSection('Pas à pas'),
                for (final (:recette, :fois) in plats)
                  Card(
                    child: ExpansionTile(
                      key: Key('pas-a-pas-${recette.id}'),
                      title: Text(
                        fois == 1 ? recette.nom : '${recette.nom} (× $fois)',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      childrenPadding: const EdgeInsets.only(bottom: 8),
                      children: [
                        for (final i in recette.ingredients)
                          if (additionnerQuantites([
                                quantiteAjustee(i.quantite, fois.toDouble()),
                              ])
                              case final q)
                            ListTile(
                              dense: true,
                              leading: const Icon(Icons.circle, size: 8),
                              title: Text(
                                // Accordés : « 2 boîtes », « 2 oignons ».
                                Ingredient(
                                  nom: nomAccorde(i.nom, q),
                                  quantite: q,
                                ).libelle,
                              ),
                            ),
                        for (final (n, etape) in etapesDe(recette).indexed)
                          CheckboxListTile(
                            dense: true,
                            controlAffinity: ListTileControlAffinity.leading,
                            value: _faites.contains('${recette.id}-$n'),
                            title: Text(etape),
                            onChanged: (v) => setState(
                              () => v == true
                                  ? _faites.add('${recette.id}-$n')
                                  : _faites.remove('${recette.id}-$n'),
                            ),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  key: const Key('terminer-seance'),
                  icon: const Icon(Icons.kitchen_outlined),
                  label: const Text('Séance terminée : ranger les plats'),
                  onPressed: _terminer,
                ),
              ],
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }
}

/// Étapes d'une recette, une par ligne, sans leur numéro (« 1. », « 2) »).
List<String> etapesDe(Recette r) => [
  for (final l in r.etapes.split('\n'))
    if (l.trim().isNotEmpty)
      l.trim().replaceFirst(RegExp(r'^\d+\s*[.)-]\s*'), ''),
];

/// Choix d'une recette à ajouter : celles du frigo et les favorites
/// d'abord, avec une recherche.
class _ChoixRecetteScreen extends StatefulWidget {
  const _ChoixRecetteScreen({required this.cuisine, required this.seance});

  final Cuisine cuisine;
  final SeanceCuisine seance;

  @override
  State<_ChoixRecetteScreen> createState() => _ChoixRecetteScreenState();
}

class _ChoixRecetteScreenState extends State<_ChoixRecetteScreen> {
  String _texte = '';

  @override
  Widget build(BuildContext context) {
    final t = normaliser(_texte.trim());
    final liste = [
      for (final r in widget.cuisine.candidatsMenu(jourDe(DateTime.now())))
        if (!widget.seance.contient(r.id) &&
            (t.isEmpty || normaliser(r.nom).contains(t)))
          r,
    ];
    return Scaffold(
      appBar: AppBar(title: const TitreLong('Ajouter une recette')),
      body: ListView(
        padding: margesCentrees(context),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: TextField(
              key: const Key('chercher-recette-seance'),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Curry, lasagnes…',
              ),
              onChanged: (v) => setState(() => _texte = v),
            ),
          ),
          if (liste.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('Aucune recette ne correspond.'),
            ),
          for (final r in liste)
            Card(
              child: ListTile(
                key: Key('choix-recette-${r.id}'),
                title: Text(
                  r.nom,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  [
                    if (r.personnes != null) '${r.personnes} pers.',
                    if (r.minutes != null) '${r.minutes} min',
                  ].join(' · '),
                ),
                trailing: const Icon(Icons.add),
                onTap: () => Navigator.pop(context, r),
              ),
            ),
        ],
      ),
    );
  }
}

/// Fin de séance : combien de boîtes, frigo ou congélateur, puis
/// répartition des boîtes du frigo dans le menu.
class RangementScreen extends StatefulWidget {
  const RangementScreen({
    super.key,
    required this.cuisine,
    required this.seance,
  });

  final Cuisine cuisine;
  final SeanceCuisine seance;

  @override
  State<RangementScreen> createState() => _RangementScreenState();
}

class _RangementScreenState extends State<RangementScreen> {
  late final _plats = widget.cuisine.platsDe(widget.seance);
  late final _nb = {for (final p in _plats) p.recette.id: p.fois};
  final _congeles = <String>{};
  bool _repartir = true;
  bool _occupe = false;

  DateTime _limite(bool congele) {
    final d = widget.seance.date;
    return DateTime(
      d.year,
      d.month,
      d.day +
          (congele ? SeanceCuisine.joursCongelateur : SeanceCuisine.joursFrigo),
    );
  }

  Future<void> _ranger() async {
    setState(() => _occupe = true);
    final c = widget.cuisine;
    final ranges = await c.rangerSeance(widget.seance, [
      for (final p in _plats)
        PlatRange(
          recette: p.recette,
          boites: _nb[p.recette.id]!,
          congelateur: _congeles.contains(p.recette.id),
        ),
    ]);
    final total = ranges.fold(0, (s, r) => s + r.aliment.quantite);
    var message =
        '${_boites(total)} rangée${total > 1 ? 's' : ''} dans '
        '« ${SeanceCuisine.categoriePlats} ».';
    final aujourdhui = jourDe(DateTime.now());
    final depuis = widget.seance.date.isBefore(aujourdhui)
        ? aujourdhui
        : widget.seance.date;
    final plan = _repartir
        ? c.repartirPlats([
            for (final r in ranges)
              if (!_congeles.contains(r.recette.id)) r,
          ], depuis)
        : const <RepasPropose>[];
    if (plan.isNotEmpty && mounted) {
      final prevus = await Navigator.push<String>(
        context,
        MaterialPageRoute(
          builder: (_) => RecapMenuScreen(
            cuisine: c,
            plan: plan,
            titre: 'Répartir dans le menu',
            avecCourses: false,
          ),
        ),
      );
      if (prevus != null) {
        message = '$message $prevus';
      }
    }
    if (mounted) {
      Navigator.pop(context, message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const TitreLong('Ranger les plats')),
      body: ListView(
        padding: margesCentrees(context),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 12, 4, 4),
            child: Text(
              'Une boîte = un repas. Au frigo, un plat maison se garde '
              '3 jours ; au congélateur, 3 mois.',
            ),
          ),
          for (final (:recette, fois: _) in _plats)
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      recette.nom,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _boites(_nb[recette.id]!),
                            key: Key('boites-${recette.id}'),
                          ),
                        ),
                        IconButton(
                          key: Key('boites-moins-${recette.id}'),
                          tooltip: 'Une boîte de moins',
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: _nb[recette.id]! > 0
                              ? () => setState(
                                  () => _nb[recette.id] = _nb[recette.id]! - 1,
                                )
                              : null,
                        ),
                        IconButton(
                          key: Key('boites-plus-${recette.id}'),
                          tooltip: 'Une boîte de plus',
                          icon: const Icon(Icons.add_circle_outline),
                          onPressed: () => setState(
                            () => _nb[recette.id] = _nb[recette.id]! + 1,
                          ),
                        ),
                      ],
                    ),
                    SwitchListTile(
                      key: Key('congeler-${recette.id}'),
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Au congélateur'),
                      subtitle: Text(
                        'À manger avant le '
                        '${jourEnLettres(_limite(_congeles.contains(recette.id)))}',
                      ),
                      value: _congeles.contains(recette.id),
                      onChanged: (v) => setState(
                        () => v
                            ? _congeles.add(recette.id)
                            : _congeles.remove(recette.id),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          CheckboxListTile(
            key: const Key('repartir-plats'),
            value: _repartir,
            title: const Text('Répartir les boîtes du frigo dans le menu'),
            onChanged: _occupe
                ? null
                : (v) => setState(() => _repartir = v ?? true),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            key: const Key('ranger-plats'),
            icon: const Icon(Icons.check),
            label: const Text('Ranger les plats'),
            onPressed: _occupe ? null : _ranger,
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
