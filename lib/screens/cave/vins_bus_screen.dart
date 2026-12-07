import 'package:flutter/material.dart';

import '../../state/cave_controller.dart';
import '../../widgets/communs.dart';
import '../../widgets/page.dart';

/// Historique des bouteilles bues, avec leur note de dégustation.
class VinsBusScreen extends StatelessWidget {
  const VinsBusScreen({super.key, required this.cave});

  final CaveController cave;

  Future<void> _noter(BuildContext context, VinBu v) async {
    final resultat = await showDialog<(int?, String?)>(
      context: context,
      builder: (_) => _Degustation(vin: v),
    );
    if (resultat != null) {
      await cave.noterDegustation(
        v.bouteille.id,
        v.index,
        note: resultat.$1,
        commentaire: resultat.$2,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Vins bus')),
      body: ListenableBuilder(
        listenable: cave,
        builder: (context, _) {
          final vins = cave.vinsBus;
          if (vins.isEmpty) {
            return const ListeVide(
              icone: Icons.history_edu_outlined,
              message:
                  'Aucune bouteille bue pour l\'instant.\n'
                  'Le bouton « − » de la cave les note ici.',
            );
          }
          return ListView(
            padding: margesCentrees(context),
            children: [
              for (final v in vins)
                CarteLigne(
                  key: Key('vin-bu-${v.bouteille.id}-${v.index}'),
                  leading: const IconeCarree(Icons.wine_bar),
                  title: Text(
                    [
                      v.bouteille.nom,
                      if (v.bouteille.millesime != null)
                        '${v.bouteille.millesime}',
                    ].join(' '),
                  ),
                  subtitle: Text(
                    [
                      formaterDate(v.mouvement.date),
                      if (-v.mouvement.quantite > 1)
                        '${-v.mouvement.quantite} bouteilles',
                      if (v.mouvement.note != null)
                        etoiles(v.mouvement.note!)
                      else
                        'Pas encore notée',
                      ?v.mouvement.commentaire,
                    ].join(' · '),
                  ),
                  actions: [
                    IconButton(
                      tooltip: 'Noter la dégustation',
                      icon: const Icon(Icons.rate_review_outlined),
                      onPressed: () => _noter(context, v),
                    ),
                  ],
                  onTap: () => _noter(context, v),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Fenêtre : note en étoiles et commentaire.
class _Degustation extends StatefulWidget {
  const _Degustation({required this.vin});

  final VinBu vin;

  @override
  State<_Degustation> createState() => _DegustationState();
}

class _DegustationState extends State<_Degustation> {
  late int? _note = widget.vin.mouvement.note;
  late final _commentaire = TextEditingController(
    text: widget.vin.mouvement.commentaire,
  );

  @override
  void dispose() {
    _commentaire.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.vin.bouteille.nom),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            child: Row(
              children: [
                for (var i = 1; i <= 5; i++)
                  IconButton(
                    key: Key('etoile-$i'),
                    tooltip: '$i sur 5',
                    icon: Icon(
                      (_note ?? 0) >= i ? Icons.star : Icons.star_border,
                      color: const Color(0xFFE5A23A),
                    ),
                    // Toucher la note choisie l'enlève.
                    onPressed: () =>
                        setState(() => _note = _note == i ? null : i),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('champ-degustation'),
            controller: _commentaire,
            minLines: 2,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Commentaire',
              hintText: 'Avec quel plat, avec qui, impressions…',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(
          key: const Key('valider-degustation'),
          onPressed: () =>
              Navigator.pop(context, (_note, texteOuNull(_commentaire.text))),
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}
