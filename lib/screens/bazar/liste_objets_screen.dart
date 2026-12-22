import 'package:flutter/material.dart';

import '../../models/lieu.dart';
import '../../models/objet.dart';
import '../../state/agenda_controller.dart';
import '../../state/bazar_controller.dart';
import '../../state/lieux_controller.dart';
import '../../theme.dart';
import '../../widgets/communs.dart';
import '../../widgets/lieux.dart';
import '../../widgets/page.dart';
import 'formulaire_objet_screen.dart';

/// Icône de chaque catégorie d'objets.
IconData iconeCategorieObjet(CategorieObjet c) => switch (c) {
  CategorieObjet.outils => Icons.handyman_outlined,
  CategorieObjet.electromenager => Icons.blender_outlined,
  CategorieObjet.electronique => Icons.devices_other_outlined,
  CategorieObjet.jeux => Icons.extension_outlined,
  CategorieObjet.linge => Icons.checkroom_outlined,
  CategorieObjet.decoration => Icons.emoji_objects_outlined,
  CategorieObjet.sport => Icons.sports_tennis_outlined,
  CategorieObjet.papiers => Icons.description_outlined,
  CategorieObjet.autre => Icons.inventory_2_outlined,
};

/// Couleur des garanties qui se terminent et des objets prêtés.
const couleurBazar = Color(0xFFE5A23A);

/// « Mon bazar » : les objets de la maison, où ils sont rangés.
class ListeObjetsScreen extends StatefulWidget {
  const ListeObjetsScreen({
    super.key,
    required this.controller,
    required this.lieux,
    this.menu,
    this.onGererLieux,
    this.courses,
  });

  /// Liste de courses (bouton « Ajouter à la liste de courses »).
  final CoursesController? courses;
  final BazarController controller;
  final LieuxController lieux;
  final Widget? menu;

  /// Ouvre l'écran « Emplacements ».
  final VoidCallback? onGererLieux;

  @override
  State<ListeObjetsScreen> createState() => _ListeObjetsScreenState();
}

class _ListeObjetsScreenState extends State<ListeObjetsScreen> {
  String _recherche = '';
  CategorieObjet? _categorie;
  bool _pretes = false;
  String? _lieu;

  Future<void> _ouvrir([Objet? objet]) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => FormulaireObjetScreen(
        controller: widget.controller,
        lieux: widget.lieux,
        objet: objet,
        lieuParDefaut: _lieu,
        categorieParDefaut: _categorie,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return PageOdv(
      titre: 'Mon bazar',
      titreWidget: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) {
          final n = widget.controller.total;
          return TitrePage(
            titre: 'Mon bazar',
            sousTitre: '$n objet${n > 1 ? 's' : ''}',
          );
        },
      ),
      menu: widget.menu,
      actions: [
        if (widget.onGererLieux != null)
          IconButton(
            tooltip: 'Emplacements',
            icon: const Icon(Icons.shelves),
            onPressed: widget.onGererLieux,
          ),
      ],
      bouton: BoutonAjout(libelle: 'Ajouter un objet', onPressed: _ouvrir),
      corps: ListenableBuilder(
        listenable: Listenable.merge([
          widget.controller,
          widget.lieux,
          ?widget.courses,
        ]),
        builder: (context, _) {
          if (!widget.controller.charge) {
            return const Center(child: CircularProgressIndicator());
          }
          final lieu = widget.lieux.parId(_lieu ?? '') == null ? null : _lieu;
          final objets = widget.controller.rechercher(
            texte: _recherche,
            categorie: _categorie,
            lieuId: lieu,
            seulementPretes: _pretes,
          );
          final nombrePretes = widget.controller.pretes.length;
          return Column(
            children: [
              ChampRecherche(
                indice: 'Nom, emplacement, notes…',
                onChanged: (t) => setState(() => _recherche = t),
              ),
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    if (widget.lieux.arbre(type: TypeLieu.bazar).isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: FiltreLieu(
                          lieux: widget.lieux,
                          type: TypeLieu.bazar,
                          valeur: lieu,
                          onChanged: (v) => setState(() => _lieu = v),
                        ),
                      ),
                    if (nombrePretes > 0 || _pretes)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: FilterChip(
                          key: const Key('filtre-pretes'),
                          label: Text('Prêtés ($nombrePretes)'),
                          selected: _pretes,
                          onSelected: (v) => setState(() => _pretes = v),
                        ),
                      ),
                    for (final c in CategorieObjet.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          key: Key('categorie-${c.name}'),
                          label: Text(c.libelle),
                          selected: _categorie == c,
                          onSelected: (sel) =>
                              setState(() => _categorie = sel ? c : null),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: objets.isEmpty
                    ? ListeVide(
                        icone: Icons.inventory_2_outlined,
                        message: widget.controller.elements.isEmpty
                            ? 'Rien dans le bazar pour l\'instant.\n'
                                  'Touchez « Ajouter un objet ».'
                            : 'Aucun objet ne correspond.',
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                        itemCount: objets.length,
                        itemBuilder: (context, i) => _LigneObjet(
                          objet: objets[i],
                          emplacement: widget.controller.emplacementDe(
                            objets[i],
                          ),
                          onTap: () => _ouvrir(objets[i]),
                          dansLesCourses:
                              widget.courses?.contient(objets[i].nom) ?? false,
                          onCourses: widget.courses == null
                              ? null
                              : () => widget.courses!.ajouter(
                                  objets[i].nom,
                                  origine: 'Bazar',
                                  objet: true,
                                ),
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LigneObjet extends StatelessWidget {
  const _LigneObjet({
    required this.objet,
    required this.emplacement,
    required this.onTap,
    this.dansLesCourses = false,
    this.onCourses,
  });

  final bool dansLesCourses;
  final VoidCallback? onCourses;
  final Objet objet;
  final String? emplacement;
  final VoidCallback onTap;

  Widget _ligne(IconData icone, String texte, {Color? couleur, Key? key}) =>
      Row(
        key: key,
        children: [
          Icon(icone, size: 14, color: couleur),
          const SizedBox(width: 2),
          Flexible(
            child: Text(
              texte,
              style: couleur == null ? null : TextStyle(color: couleur),
            ),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final o = objet;
    final garantie = o.finGarantie;
    return CarteLigne(
      key: Key('objet-${o.id}'),
      leading: IconeCarree(iconeCategorieObjet(o.categorie)),
      title: Text(o.quantite > 1 ? '${o.nom} ×${o.quantite}' : o.nom),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ligne(
            Icons.place_outlined,
            emplacement ?? 'Emplacement non précisé',
          ),
          if (o.pretA != null)
            _ligne(
              Icons.handshake_outlined,
              'Prêté à ${o.pretA}',
              couleur: couleurBazar,
              key: Key('prete-${o.id}'),
            ),
          if (garantie != null)
            _ligne(
              Icons.verified_user_outlined,
              o.sousGarantie()
                  ? 'Garantie jusqu\'au ${formaterDate(garantie)}'
                  : 'Garantie terminée',
              couleur: o.garantieBientotFinie() ? couleurBazar : null,
              key: Key('garantie-${o.id}'),
            ),
        ],
      ),
      trailing: onCourses == null
          ? const Icon(Icons.chevron_right)
          : IconButton(
              key: Key('courses-objet-${o.id}'),
              tooltip: dansLesCourses
                  ? 'Déjà dans la liste de courses'
                  : 'Ajouter à la liste de courses',
              icon: Icon(
                dansLesCourses ? Icons.shopping_cart : Icons.add_shopping_cart,
                color: dansLesCourses ? vertOdv : null,
              ),
              onPressed: dansLesCourses ? null : onCourses,
            ),
      onTap: onTap,
    );
  }
}
