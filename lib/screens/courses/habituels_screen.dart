import 'package:flutter/material.dart';

import '../../models/agenda.dart';
import '../../state/agenda_controller.dart';
import '../../state/cuisine.dart';
import '../../theme.dart';
import '../../widgets/communs.dart';
import '../../widgets/page.dart';
import '../repas/actions_repas.dart';

/// Produits achetés régulièrement : on les ajoute aux courses en un geste,
/// tous d'un coup s'ils ne sont ni dans la liste ni dans le frigo.
class HabituelsScreen extends StatefulWidget {
  const HabituelsScreen({super.key, required this.cuisine});

  final Cuisine cuisine;

  @override
  State<HabituelsScreen> createState() => _HabituelsScreenState();
}

class _HabituelsScreenState extends State<HabituelsScreen> {
  final _nouveau = TextEditingController();

  HabituelsController get _h => widget.cuisine.habituels!;
  Cuisine get _c => widget.cuisine;

  @override
  void dispose() {
    _nouveau.dispose();
    super.dispose();
  }

  Future<void> _creer() async {
    final t = _nouveau.text.trim();
    if (t.isEmpty) {
      return;
    }
    final ajoute = await _h.ajouter(t);
    _nouveau.clear();
    if (!ajoute && mounted) {
      await informer(context, '« $t » est déjà dans vos produits habituels.');
    }
  }

  Future<void> _toutAjouter() async {
    final n = await _h.ajouterManquants(_c.courses, _c.frigo);
    if (mounted) {
      await informer(
        context,
        n == 0
            ? 'Rien à ajouter : tout est dans la liste ou dans le frigo.'
            : '$n produit${n > 1 ? 's' : ''} ajouté${n > 1 ? 's' : ''} '
                  'à la liste de courses.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = PaletteOdv.de(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Produits habituels')),
      body: ListenableBuilder(
        listenable: _c.tout,
        builder: (context, _) {
          final produits = _h.tries;
          final manquants = _h.manquants(_c.courses, _c.frigo).length;
          return ListView(
            padding: margesCentrees(context),
            children: [
              TextField(
                key: const Key('champ-habituel'),
                controller: _nouveau,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _creer(),
                decoration: InputDecoration(
                  hintText: 'Nouveau produit habituel (lait, pain…)',
                  prefixIcon: const Icon(Icons.replay),
                  suffixIcon: IconButton(
                    key: const Key('ajouter-habituel'),
                    tooltip: 'Retenir ce produit',
                    icon: const Icon(Icons.add),
                    onPressed: _creer,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (produits.isNotEmpty)
                FilledButton.icon(
                  key: const Key('habituels-manquants'),
                  icon: const Icon(Icons.add_shopping_cart),
                  label: Text(
                    manquants == 0
                        ? 'Tout est déjà prévu'
                        : 'Ajouter les $manquants manquants aux courses',
                  ),
                  onPressed: manquants == 0 ? null : _toutAjouter,
                ),
              const SizedBox(height: 8),
              if (produits.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 32),
                  child: ListeVide(
                    icone: Icons.replay,
                    message:
                        'Notez ici ce que vous achetez souvent :\n'
                        'il suffira ensuite d\'un geste pour les ajouter.',
                  ),
                )
              else
                CarteGroupe(
                  enfants: [
                    for (final produit in produits) _ligne(context, produit, p),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _ligne(BuildContext context, ProduitHabituel produit, PaletteOdv p) {
    final dansLaListe = _c.courses.contient(produit.nom);
    final enStock = HabituelsController.enStock(produit, _c.frigo);
    return ListTile(
      key: Key('habituel-${produit.id}'),
      title: Text(produit.nom),
      subtitle: Text(
        dansLaListe
            ? 'Dans la liste de courses'
            : enStock
            ? 'Encore dans le frigo'
            : 'À racheter',
        style: TextStyle(
          color: dansLaListe || enStock ? p.texteSecondaire : vertOdv,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: Key('habituel-ajouter-${produit.id}'),
            tooltip: 'Ajouter aux courses',
            icon: Icon(dansLaListe ? Icons.check : Icons.add_shopping_cart),
            onPressed: dansLaListe
                ? null
                : () => _c.courses.ajouter(
                    produit.nom,
                    quantite: produit.quantite,
                    origine: 'Habituel',
                  ),
          ),
          IconButton(
            tooltip: 'Ne plus le retenir',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _h.supprimer(produit.id),
          ),
        ],
      ),
    );
  }
}
