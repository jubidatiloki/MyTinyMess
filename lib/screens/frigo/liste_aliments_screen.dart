import 'package:flutter/material.dart';

import '../../data/recherche_produit.dart';
import '../../models/aliment.dart';
import '../../models/lieu.dart';
import '../../state/agenda_controller.dart';
import '../../state/frigo_controller.dart';
import '../../state/lieux_controller.dart';
import '../../state/preferences_controller.dart';
import '../../theme.dart';
import '../../widgets/communs.dart';
import '../../widgets/icones_aliments.dart';
import '../../widgets/lieux.dart';
import '../../widgets/page.dart';
import '../bibliotheque/scanner_isbn_screen.dart';
import '../repas/actions_repas.dart';
import 'formulaire_aliment_screen.dart';
import 'quantite.dart';

/// Couleur d'alerte selon la péremption (null = rien à signaler).
Color? couleurPeremption(EtatPeremption e) => switch (e) {
  EtatPeremption.perime => const Color(0xFFE05A4F),
  EtatPeremption.bientot => const Color(0xFFE5A23A),
  _ => null,
};

/// « Périmé depuis 2 jours », « À consommer aujourd'hui », « Avant le 20/11
/// (dans 5 jours) », ou null sans date.
String? textePeremption(Aliment a, DateTime aujourdhui) {
  final j = a.joursRestants(aujourdhui);
  if (j == null) {
    return null;
  }
  String jours(int n) => '$n jour${n > 1 ? 's' : ''}';
  if (j < 0) {
    return 'Périmé depuis ${jours(-j)}';
  }
  if (j == 0) {
    return 'À consommer aujourd\'hui';
  }
  if (j == 1) {
    return 'À consommer demain';
  }
  return 'Avant le ${formaterDate(a.datePeremption!)} (dans ${jours(j)})';
}

/// Rubrique « Mon frigo » : les aliments, du plus urgent au moins urgent.
class ListeAlimentsScreen extends StatefulWidget {
  const ListeAlimentsScreen({
    super.key,
    required this.controller,
    required this.lieux,
    required this.preferences,
    this.menu,
    this.onGererLieux,
    this.courses,
    this.scanner,
    this.recherche,
  });

  final FrigoController controller;

  /// Liste de courses (bouton « Ajouter à la liste de courses »).
  final CoursesController? courses;
  final LieuxController lieux;
  final PreferencesController preferences;
  final Widget? menu;
  final VoidCallback? onGererLieux;

  /// Scan du code-barres d'un produit (null = pas d'appareil photo).
  final ScannerProduit? scanner;

  /// Nom, marque… d'un produit scanné (Open Food Facts).
  final RechercheProduit? recherche;

  @override
  State<ListeAlimentsScreen> createState() => _ListeAlimentsScreenState();
}

class _ListeAlimentsScreenState extends State<ListeAlimentsScreen> {
  String _recherche = '';
  FiltreAliments _filtre = FiltreAliments.tous;
  String? _lieu;
  String? _categorie;

  Future<void> _choisirCategorie() async {
    final choix = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Filtrer par catégorie'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, ''),
            child: const Text('Toutes les catégories'),
          ),
          for (final c in widget.controller.categories!.elements)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, c.nom),
              child: Row(
                children: [
                  Icon(
                    styleCategorie(c.nom).icone,
                    size: 20,
                    color: styleCategorie(c.nom).couleur,
                  ),
                  const SizedBox(width: 10),
                  Flexible(child: Text(c.nom)),
                ],
              ),
            ),
        ],
      ),
    );
    if (choix != null) {
      setState(() => _categorie = choix.isEmpty ? null : choix);
    }
  }

  Future<void> _changerQuantite(Aliment a) async {
    final q = await demanderQuantite(context, a);
    if (q != null) {
      await widget.controller.changerQuantite(
        a.id,
        q.quantite,
        niveau: q.niveau,
      );
    }
  }

  Future<void> _supprimer(Aliment a) async {
    if (await confirmer(
      context,
      'Supprimer définitivement « ${a.nom} » du frigo ?',
    )) {
      await widget.controller.supprimer(a.id);
    }
  }

  /// Produit déjà connu : +1 ; sinon fiche pré-remplie (Open Food Facts).
  Future<void> _scanner() async {
    final code = await widget.scanner!(context);
    if (code == null || !mounted) {
      return;
    }
    final c = widget.controller;
    final connu = c.parCodeBarres(code);
    if (connu != null) {
      await c.ajouterUn(connu.id);
      final a = c.parId(connu.id) ?? connu;
      if (mounted) {
        await informer(
          context,
          '« ${a.nomComplet} » ajouté : ${a.quantiteLisible} en stock.',
        );
      }
      return;
    }
    InfosProduit? infos;
    var horsLigne = false;
    try {
      infos = await widget.recherche?.chercher(code);
    } catch (_) {
      horsLigne = true;
    }
    if (!mounted) {
      return;
    }
    if (infos == null) {
      await informer(
        context,
        horsLigne
            ? 'Recherche impossible (pas d\'Internet ?) : complétez la fiche.'
            : 'Produit inconnu : complétez la fiche, il sera reconnu la '
                  'prochaine fois.',
      );
      if (!mounted) {
        return;
      }
    }
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => FormulaireAlimentScreen(
          controller: c,
          lieux: widget.lieux,
          modele: Aliment(
            id: '',
            nom: infos?.nom ?? '',
            variante: infos?.marque,
            contenance: infos?.contenance,
            categorie: infos == null ? null : c.categorieDe(infos.nom),
            codeBarres: code,
          ),
          lieuParDefaut: _lieu,
        ),
      ),
    );
  }

  Future<void> _ouvrir([Aliment? aliment]) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => FormulaireAlimentScreen(
          controller: widget.controller,
          lieux: widget.lieux,
          aliment: aliment,
          lieuParDefaut: _lieu,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return PageOdv(
      titre: 'Mon frigo',
      titreWidget: ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          final n = c.nombreArticles;
          final s = c.nombreASurveiller;
          return TitrePage(
            titre: 'Mon frigo',
            sousTitre: [
              '$n article${n > 1 ? 's' : ''}',
              if (s > 0) '$s à consommer vite',
            ].join(' · '),
          );
        },
      ),
      menu: widget.menu,
      actions: [
        if (widget.scanner != null)
          IconButton(
            key: const Key('scanner-produit'),
            tooltip: 'Scanner un produit',
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: _scanner,
          ),
        if (widget.onGererLieux != null)
          IconButton(
            tooltip: 'Emplacements',
            icon: const Icon(Icons.shelves),
            onPressed: widget.onGererLieux,
          ),
      ],
      bouton: BoutonAjout(libelle: 'Ajouter un aliment', onPressed: _ouvrir),
      corps: ListenableBuilder(
        listenable: Listenable.merge([
          c,
          widget.lieux,
          widget.preferences,
          ?widget.courses,
          ?c.categories,
        ]),
        builder: (context, _) {
          if (!c.charge) {
            return const Center(child: CircularProgressIndicator());
          }
          final lieu = widget.lieux.parId(_lieu ?? '') == null ? null : _lieu;
          // Catégorie supprimée ou renommée entre-temps : on revient à toutes.
          final categorie = c.categories?.parNom(_categorie)?.nom;
          final visibles = widget.preferences.epuisesVisibles;
          final epuises = c.nombreEpuises;
          final aliments = c.rechercher(
            epuises: visibles,
            categorie: categorie,
            texte: _recherche,
            filtre: _filtre,
            lieuId: lieu,
          );
          return Column(
            children: [
              ChampRecherche(
                indice: 'Nom, catégorie, emplacement…',
                onChanged: (t) => setState(() => _recherche = t),
              ),
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    if (widget.lieux.arbre(type: TypeLieu.frigo).isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: FiltreLieu(
                          lieux: widget.lieux,
                          type: TypeLieu.frigo,
                          valeur: lieu,
                          onChanged: (v) => setState(() => _lieu = v),
                        ),
                      ),
                    if (c.categories != null)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: InputChip(
                          key: const Key('filtre-categorie'),
                          avatar: const Icon(Icons.label_outline, size: 18),
                          label: Text(categorie ?? 'Catégories'),
                          selected: categorie != null,
                          showCheckmark: false,
                          onPressed: _choisirCategorie,
                          onDeleted: categorie == null
                              ? null
                              : () => setState(() => _categorie = null),
                        ),
                      ),
                    for (final f in FiltreAliments.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(f.libelle),
                          selected: _filtre == f,
                          onSelected: (_) => setState(() => _filtre = f),
                        ),
                      ),
                  ],
                ),
              ),
              if (epuises > 0 && _filtre == FiltreAliments.tous)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: TextButton.icon(
                      key: const Key('bouton-epuises'),
                      icon: Icon(
                        visibles
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                      label: Text(
                        '${visibles ? 'Cacher' : 'Afficher'} '
                        'les épuisés ($epuises)',
                      ),
                      onPressed: () =>
                          widget.preferences.changerEpuisesVisibles(!visibles),
                    ),
                  ),
                ),
              Expanded(
                child: aliments.isEmpty
                    ? ListeVide(
                        icone: Icons.kitchen_outlined,
                        message: c.elements.isEmpty
                            ? 'Le frigo est vide.\n'
                                  'Touchez « Ajouter un aliment ».'
                            : 'Aucun aliment ne correspond.',
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                        itemCount: aliments.length,
                        itemBuilder: (context, i) => _LigneAliment(
                          aliment: aliments[i],
                          etat: c.etatDe(aliments[i]),
                          peremption: textePeremption(
                            aliments[i],
                            c.aujourdhui,
                          ),
                          emplacement: c.emplacementDe(aliments[i]),
                          onTap: () => _ouvrir(aliments[i]),
                          onAjouter: () => c.ajouterUn(aliments[i].id),
                          onRetirer: () => c.retirerUn(aliments[i].id),
                          onQuantite: () => _changerQuantite(aliments[i]),
                          onSupprimer: () => _supprimer(aliments[i]),
                          dansLesCourses:
                              widget.courses?.contient(aliments[i].nom) ??
                              false,
                          onCourses: widget.courses == null
                              ? null
                              : () => widget.courses!.ajouter(
                                  aliments[i].nom,
                                  origine: 'Frigo',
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

class _LigneAliment extends StatelessWidget {
  const _LigneAliment({
    required this.aliment,
    required this.etat,
    required this.peremption,
    required this.emplacement,
    required this.onTap,
    required this.onAjouter,
    required this.onRetirer,
    required this.onQuantite,
    required this.onSupprimer,
    this.dansLesCourses = false,
    this.onCourses,
  });

  final Aliment aliment;
  final bool dansLesCourses;
  final VoidCallback? onCourses;
  final EtatPeremption etat;
  final String? peremption;
  final String? emplacement;
  final VoidCallback onTap;
  final VoidCallback onAjouter;
  final VoidCallback onRetirer;
  final VoidCallback onQuantite;
  final VoidCallback onSupprimer;

  @override
  Widget build(BuildContext context) {
    final a = aliment;
    final p = PaletteOdv.de(context);
    final alerte = a.enStock ? couleurPeremption(etat) : null;
    final titre = [
      a.nomComplet,
      if (a.contenance != null) '(${a.contenance})',
    ].join(' ');
    return Opacity(
      opacity: a.enStock ? 1 : 0.5,
      child: CarteLigne(
        leading: IconeCarree(
          styleCategorie(a.categorie).icone,
          // Sans catégorie : la couleur d'alerte de la péremption.
          couleur: a.categorie == null
              ? alerte
              : styleCategorie(a.categorie).couleur,
        ),
        title: Text(titre),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              [
                a.enStock ? (peremption ?? 'Pas de date') : 'Épuisé',
                ?a.categorie,
              ].join(' · '),
              style: TextStyle(
                color: alerte ?? p.texteSecondaire,
                fontWeight: alerte != null ? FontWeight.w600 : null,
              ),
            ),
            if (a.enStock && a.niveau != null)
              Row(
                children: [
                  const Icon(Icons.opacity, size: 14),
                  const SizedBox(width: 2),
                  Flexible(
                    child: Text(
                      texteNiveau(a.niveau),
                      key: Key('niveau-${a.id}'),
                    ),
                  ),
                ],
              ),
            if (emplacement != null)
              Row(
                children: [
                  const Icon(Icons.place_outlined, size: 14),
                  const SizedBox(width: 2),
                  Flexible(child: Text(emplacement!)),
                ],
              ),
          ],
        ),
        actions: [
          if (onCourses != null)
            IconButton(
              tooltip: dansLesCourses
                  ? 'Déjà dans la liste de courses'
                  : 'Ajouter à la liste de courses',
              icon: Icon(
                dansLesCourses ? Icons.shopping_cart : Icons.add_shopping_cart,
                color: dansLesCourses ? vertOdv : null,
              ),
              onPressed: dansLesCourses ? null : onCourses,
            ),
          if (a.enStock)
            IconButton(
              tooltip: 'Retirer 1 du stock',
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: onRetirer,
            )
          else
            IconButton(
              tooltip: 'Supprimer définitivement',
              icon: const Icon(Icons.delete_outline),
              onPressed: onSupprimer,
            ),
          // Toucher la quantité permet de la saisir.
          Tooltip(
            message: 'Modifier la quantité',
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: onQuantite,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: 36,
                  maxWidth: 110,
                  minHeight: 44,
                ),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      a.quantiteLisible,
                      key: Key('quantite-${a.id}'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Ajouter 1 au stock',
            icon: const Icon(Icons.add_circle_outline),
            onPressed: onAjouter,
          ),
        ],
        onTap: onTap,
      ),
    );
  }
}
