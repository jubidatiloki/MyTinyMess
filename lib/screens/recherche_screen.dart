import 'package:flutter/material.dart';

import '../models/adresse.dart';
import '../models/aliment.dart';
import '../models/objet.dart';
import '../state/bazar_controller.dart';
import '../models/bouteille.dart';
import '../models/livre.dart';
import '../models/pense_bete.dart';
import '../models/recette.dart';
import '../state/annuaire_controller.dart';
import '../state/bibliotheque_controller.dart';
import '../state/cave_controller.dart';
import '../state/cuisine.dart';
import '../state/pense_betes_controller.dart';
import '../widgets/communs.dart';
import '../widgets/page.dart';

/// Recherche dans toute l'application : livres (souhaits compris),
/// bouteilles, aliments, adresses et recettes.
class RechercheScreen extends StatefulWidget {
  const RechercheScreen({
    super.key,
    required this.bibliotheque,
    required this.cave,
    required this.bazar,
    required this.cuisine,
    required this.annuaire,
    required this.penseBetes,
    required this.ouvrir,
  });

  final BibliothequeController bibliotheque;
  final CaveController cave;
  final BazarController bazar;
  final Cuisine cuisine;
  final AnnuaireController annuaire;
  final PenseBetesController penseBetes;

  /// Ouvre la fiche d'un élément trouvé.
  final void Function(BuildContext context, Object element) ouvrir;

  @override
  State<RechercheScreen> createState() => _RechercheScreenState();
}

class _RechercheScreenState extends State<RechercheScreen> {
  String _texte = '';

  @override
  Widget build(BuildContext context) {
    final t = _texte.trim();
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          key: const Key('champ-recherche-globale'),
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Livre, vin, aliment, objet, adresse…',
            border: InputBorder.none,
            filled: false,
          ),
          onChanged: (v) => setState(() => _texte = v),
        ),
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([
          widget.bibliotheque,
          widget.cave,
          widget.bazar,
          widget.annuaire,
          widget.penseBetes,
          widget.cuisine.tout,
        ]),
        builder: (context, _) {
          if (t.length < 2) {
            return const ListeVide(
              icone: Icons.search,
              message: 'Tapez au moins deux lettres.',
            );
          }
          final groupes = <(String, IconData, List<(Object, String, String)>)>[
            (
              'Livres',
              Icons.menu_book_outlined,
              [
                for (final l in [
                  ...widget.bibliotheque.rechercher(texte: t),
                  ...widget.bibliotheque.rechercher(
                    texte: t,
                    filtre: FiltreLivres.souhaits,
                  ),
                ])
                  (l, l.titre, l.estSouhait ? 'Liste de souhaits' : l.auteur),
              ],
            ),
            (
              'Cave',
              Icons.wine_bar_outlined,
              [
                for (final b in widget.cave.rechercher(texte: t))
                  (
                    b,
                    [
                      b.nom,
                      if (b.millesime != null) '${b.millesime}',
                    ].join(' '),
                    '${b.quantite} bouteille${b.quantite > 1 ? 's' : ''}',
                  ),
              ],
            ),
            (
              'Frigo',
              Icons.kitchen_outlined,
              [
                for (final a in widget.cuisine.frigo.rechercher(texte: t))
                  (a, a.nomComplet, a.quantiteLisible),
              ],
            ),
            (
              'Bazar',
              Icons.inventory_2_outlined,
              [
                for (final o in widget.bazar.rechercher(texte: t))
                  (
                    o,
                    o.nom,
                    [
                      o.categorie.libelle,
                      ?widget.bazar.emplacementDe(o),
                      if (o.pretA != null) 'Prêté à ${o.pretA}',
                    ].join(' · '),
                  ),
              ],
            ),
            (
              'Pense-bêtes',
              Icons.sticky_note_2_outlined,
              [
                for (final p in widget.penseBetes.rechercher(texte: t))
                  (p, p.nom, p.type.libelle),
              ],
            ),
            (
              'Annuaire',
              Icons.contacts_outlined,
              [
                for (final a in widget.annuaire.rechercher(texte: t))
                  (a, a.nom, [a.type.libelle, ?a.description].join(' · ')),
              ],
            ),
            (
              'Recettes',
              Icons.restaurant_menu,
              [
                for (final r in widget.cuisine.recettes.rechercher(texte: t))
                  (r, r.nom, r.styles.map((s) => s.libelle).join(' · ')),
              ],
            ),
          ].where((g) => g.$3.isNotEmpty).toList();
          if (groupes.isEmpty) {
            return ListeVide(
              icone: Icons.search_off,
              message: 'Rien ne correspond à « $t ».',
            );
          }
          return ListView(
            padding: margesCentrees(context),
            children: [
              for (final (titre, icone, elements) in groupes) ...[
                TitreSection('$titre (${elements.length})'),
                for (final (element, nom, detail) in elements)
                  CarteLigne(
                    key: Key('resultat-${_id(element)}'),
                    leading: IconeCarree(icone),
                    title: Text(nom),
                    subtitle: detail.isEmpty ? null : Text(detail),
                    onTap: () => widget.ouvrir(context, element),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }

  static String _id(Object e) => switch (e) {
    Livre l => l.id,
    Bouteille b => b.id,
    Aliment a => a.id,
    Objet o => o.id,
    Adresse a => a.id,
    Recette r => r.id,
    PenseBete p => p.id,
    _ => '$e',
  };
}
