import 'package:flutter/material.dart';

import '../../models/recette.dart';
import '../../state/agenda_controller.dart';
import '../../state/cuisine.dart';
import '../../widgets/communs.dart';
import '../../widgets/page.dart';

/// Récapitulatif du menu proposé pour la semaine : les repas (on peut en
/// retirer) et ce qu'il faudra acheter. Rien n'est enregistré avant
/// « Prévoir ». Renvoie le message à afficher, ou null si on annule.
class RecapMenuScreen extends StatefulWidget {
  const RecapMenuScreen({
    super.key,
    required this.cuisine,
    required this.plan,
    this.titre = 'Menu de la semaine',
    this.avecCourses = true,
  });

  final Cuisine cuisine;
  final List<RepasPropose> plan;
  final String titre;

  /// Faux pour des plats déjà cuisinés (batch cooking) : rien à acheter.
  final bool avecCourses;

  @override
  State<RecapMenuScreen> createState() => _RecapMenuScreenState();
}

class _RecapMenuScreenState extends State<RecapMenuScreen> {
  late final List<RepasPropose> _plan = [...widget.plan];
  bool _ajouterCourses = true;
  bool _occupe = false;

  Future<void> _valider() async {
    setState(() => _occupe = true);
    final c = widget.cuisine;
    final achats = widget.avecCourses
        ? c.aAcheterPour(_plan.map((p) => p.recette))
        : const <({Ingredient ingredient, Recette recette})>[];
    await c.repas.prevoirMenu(_plan);
    var ajoutes = 0;
    if (_ajouterCourses) {
      for (final a in achats) {
        if (await c.courses.ajouter(
          a.ingredient.nom,
          quantite: a.ingredient.quantite,
          origine: 'Repas : ${a.recette.nom}',
        )) {
          ajoutes++;
        }
      }
    }
    if (!mounted) {
      return;
    }
    final n = _plan.length;
    Navigator.pop(
      context,
      [
        '$n repas prévu${n > 1 ? 's' : ''}.',
        if (ajoutes > 0)
          '$ajoutes article${ajoutes > 1 ? 's' : ''} ajouté'
              '${ajoutes > 1 ? 's' : ''} à la liste de courses.',
      ].join(' '),
    );
  }

  @override
  Widget build(BuildContext context) {
    final achats = widget.avecCourses
        ? widget.cuisine.aAcheterPour(_plan.map((p) => p.recette))
        : const <({Ingredient ingredient, Recette recette})>[];
    final n = _plan.length;
    return Scaffold(
      appBar: AppBar(title: TitreLong(widget.titre)),
      body: ListView(
        padding: margesCentrees(context),
        children: [
          TitreSection('Repas proposés ($n)'),
          if (_plan.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('Tous les repas ont été retirés.'),
            ),
          for (final p in _plan)
            Card(
              child: ListTile(
                dense: true,
                title: Text(
                  p.recette.nom,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text('${p.moment.libelle}, ${jourEnLettres(p.jour)}'),
                trailing: IconButton(
                  key: Key('retirer-repas-${p.recette.id}'),
                  tooltip: 'Retirer ce repas',
                  icon: const Icon(Icons.close),
                  onPressed: _occupe
                      ? null
                      : () => setState(() => _plan.remove(p)),
                ),
              ),
            ),
          if (widget.avecCourses) TitreSection('À acheter (${achats.length})'),
          if (!widget.avecCourses)
            const SizedBox.shrink()
          else if (achats.isEmpty)
            const Padding(
              key: Key('rien-a-acheter'),
              padding: EdgeInsets.all(12),
              child: Text(
                'Rien à acheter : tout est dans le frigo ou déjà sur la liste '
                'de courses.',
              ),
            )
          else ...[
            CheckboxListTile(
              key: const Key('ajouter-courses'),
              value: _ajouterCourses,
              title: const Text('Ajouter à la liste de courses'),
              onChanged: _occupe
                  ? null
                  : (v) => setState(() => _ajouterCourses = v ?? true),
            ),
            Card(
              child: Column(
                children: [
                  for (final a in achats)
                    ListTile(
                      dense: true,
                      leading: const Icon(Icons.shopping_basket_outlined),
                      title: Text(
                        a.ingredient.libelle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        a.recette.nom,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('valider-menu'),
            icon: const Icon(Icons.check),
            label: Text('Prévoir ces $n repas'),
            onPressed: _occupe || n == 0 ? null : _valider,
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
