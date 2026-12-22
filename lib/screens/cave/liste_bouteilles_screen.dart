import 'package:flutter/material.dart';

import '../../data/liens.dart';
import '../../data/partage_adresse.dart';
import '../../data/recherche_produit.dart';
import '../../models/lieu.dart';
import '../../models/bouteille.dart';
import '../../state/annuaire_controller.dart';
import '../../state/cave_controller.dart';
import '../../state/lieux_controller.dart';
import '../../state/types_bouteille_controller.dart';
import '../../widgets/communs.dart';
import '../../widgets/lieux.dart';
import '../../widgets/page.dart';
import '../bibliotheque/scanner_isbn_screen.dart';
import '../frigo/quantite.dart';
import '../repas/actions_repas.dart';
import '../scan_serie_screen.dart';
import 'formulaire_bouteille_screen.dart';
import 'serie_bouteilles.dart';
import 'types_bouteille_screen.dart';
import 'vins_bus_screen.dart';

class ListeBouteillesScreen extends StatefulWidget {
  const ListeBouteillesScreen({
    super.key,
    required this.controller,
    required this.lieux,
    required this.types,
    this.menu,
    this.onGererLieux,
    this.annuaire,
    this.ouvrirLien,
    this.partager,
    this.scanner,
    this.recherche,
    this.vueScanner,
  });

  /// Appareil photo du scan à la chaîne (null : codes tapés).
  final VueScanner? vueScanner;

  final CaveController controller;

  /// Scan du code-barres d'une bouteille (null : pas de caméra).
  final ScannerProduit? scanner;

  /// Recherche du produit scanné (Open Food Facts).
  final RechercheProduit? recherche;

  /// Annuaire : d'où viennent les bouteilles.
  final AnnuaireController? annuaire;
  final OuvrirLien? ouvrirLien;
  final Partager? partager;

  /// Emplacements personnalisés (communs avec la bibliothèque).
  final LieuxController lieux;

  /// Types de bouteille (liste paramétrable).
  final TypesBouteilleController types;

  /// Ouvre l'écran « Emplacements » (bouton de la barre de titre).
  final VoidCallback? onGererLieux;

  /// Menu latéral (tiroir) affiché par le bouton ☰.
  final Widget? menu;

  @override
  State<ListeBouteillesScreen> createState() => _ListeBouteillesScreenState();
}

/// Couleur des vins à boire en priorité.
const couleurABoire = Color(0xFFE5A23A);

class _ListeBouteillesScreenState extends State<ListeBouteillesScreen> {
  Future<void> _supprimer(Bouteille b) async {
    if (await confirmer(
      context,
      'Supprimer définitivement « ${b.nom} » de la cave ?',
    )) {
      await widget.controller.supprimer(b.id);
    }
  }

  String _recherche = '';
  String? _typeId;
  bool _seulementEnStock = false;
  bool _aBoire = false;
  String? _lieu;

  /// Scanne une bouteille : déjà connue, une de plus en stock ; sinon,
  /// fiche pré-remplie (nom et producteur trouvés en ligne).
  Future<void> _scanner() async {
    final code = await widget.scanner!(context);
    if (code == null || !mounted) {
      return;
    }
    final c = widget.controller;
    final connue = c.parCodeBarres(code);
    if (connue != null) {
      await c.ajouterBouteilles(connue.id, 1, commentaire: 'Scannée');
      final b = c.parId(connue.id) ?? connue;
      if (mounted) {
        await informer(
          context,
          '« ${b.nom} » ajoutée : ${b.quantite} en stock.',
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
            : 'Bouteille inconnue : complétez la fiche, elle sera reconnue la '
                  'prochaine fois.',
      );
      if (!mounted) {
        return;
      }
    }
    await _ouvrir(
      null,
      Bouteille(
        id: '',
        nom: infos?.nom ?? '',
        producteur: infos?.marque,
        typeId: widget.types.deviner(infos?.nom ?? ''),
        codeBarres: code,
      ),
    );
  }

  FormulaireBouteilleScreen _formulaire({
    Bouteille? bouteille,
    Bouteille? modele,
    String? lieuId,
  }) => FormulaireBouteilleScreen(
    controller: widget.controller,
    lieux: widget.lieux,
    types: widget.types,
    bouteille: bouteille,
    modele: modele,
    lieuParDefaut: lieuId,
    annuaire: widget.annuaire,
    ouvrirLien: widget.ouvrirLien,
    partager: widget.partager,
  );

  Future<void> _ouvrir([Bouteille? bouteille, Bouteille? modele]) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            _formulaire(bouteille: bouteille, modele: modele, lieuId: _lieu),
      ),
    );
  }

  /// Plusieurs bouteilles à la suite, dans un même emplacement.
  void _scannerSerie() => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => ScanSerieScreen(
        serie: SerieBouteilles(
          controller: widget.controller,
          lieux: widget.lieux,
          types: widget.types,
          recherche: widget.recherche!,
          formulaire: _formulaire,
        ),
        vueScanner: widget.vueScanner,
        lieuParDefaut: widget.lieux.parId(_lieu ?? '')?.id,
      ),
    ),
  );

  void _gererTypes() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            TypesBouteilleScreen(types: widget.types, cave: widget.controller),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PageOdv(
      titre: 'Ma cave',
      titreWidget: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) {
          final n = widget.controller.totalBouteilles;
          return TitrePage(
            titre: 'Ma cave',
            sousTitre: '$n bouteille${n > 1 ? 's' : ''}',
          );
        },
      ),
      menu: widget.menu,
      actions: [
        if (widget.scanner != null || widget.recherche != null)
          BoutonScan(
            un: 'Une bouteille',
            plusieurs: 'Plusieurs bouteilles à la suite',
            onUn: widget.scanner == null ? null : _scanner,
            onPlusieurs: widget.recherche == null ? null : _scannerSerie,
          ),
        IconButton(
          key: const Key('vins-bus'),
          tooltip: 'Vins bus et dégustations',
          icon: const Icon(Icons.history_edu_outlined),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => VinsBusScreen(cave: widget.controller),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Types de bouteille',
          icon: const Icon(Icons.category_outlined),
          onPressed: _gererTypes,
        ),
        if (widget.onGererLieux != null)
          IconButton(
            tooltip: 'Emplacements',
            icon: const Icon(Icons.shelves),
            onPressed: widget.onGererLieux,
          ),
      ],
      bouton: BoutonAjout(
        libelle: 'Ajouter une bouteille',
        onPressed: () => _ouvrir(),
      ),
      corps: ListenableBuilder(
        listenable: Listenable.merge([
          widget.controller,
          widget.lieux,
          widget.types,
        ]),
        builder: (context, _) {
          if (!widget.controller.charge) {
            return const Center(child: CircularProgressIndicator());
          }
          // Lieu filtré supprimé entre-temps : on revient à « tous ».
          final lieu = widget.lieux.parId(_lieu ?? '') == null ? null : _lieu;
          final bouteilles = widget.controller.rechercher(
            texte: _recherche,
            typeId: widget.types.parId(_typeId ?? '') == null ? null : _typeId,
            seulementEnStock: _seulementEnStock,
            lieuId: lieu,
            aBoire: _aBoire,
          );
          final nombreABoire = widget.controller.aBoireEnPriorite().length;
          return Column(
            children: [
              ChampRecherche(
                indice: 'Nom, appellation, emplacement…',
                onChanged: (t) => setState(() => _recherche = t),
              ),
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    if (widget.lieux.arbre(type: TypeLieu.cave).isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: FiltreLieu(
                          lieux: widget.lieux,
                          type: TypeLieu.cave,
                          valeur: lieu,
                          onChanged: (v) => setState(() => _lieu = v),
                        ),
                      ),
                    if (nombreABoire > 0 || _aBoire)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: FilterChip(
                          key: const Key('filtre-a-boire'),
                          avatar: _aBoire
                              ? null
                              : const Icon(
                                  Icons.hourglass_bottom,
                                  size: 18,
                                  color: couleurABoire,
                                ),
                          label: Text('À boire ($nombreABoire)'),
                          selected: _aBoire,
                          onSelected: (v) => setState(() => _aBoire = v),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: FilterChip(
                        label: const Text('En stock'),
                        selected: _seulementEnStock,
                        onSelected: (v) =>
                            setState(() => _seulementEnStock = v),
                      ),
                    ),
                    for (final t in widget.types.elements)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(t.nom),
                          selected: _typeId == t.id,
                          onSelected: (sel) =>
                              setState(() => _typeId = sel ? t.id : null),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: bouteilles.isEmpty
                    ? ListeVide(
                        icone: Icons.wine_bar_outlined,
                        message: widget.controller.elements.isEmpty
                            ? 'La cave est vide.\nTouchez « Ajouter une bouteille ».'
                            : 'Aucune bouteille ne correspond.',
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                        itemCount: bouteilles.length,
                        itemBuilder: (context, i) => _LigneBouteille(
                          bouteille: bouteilles[i],
                          couleur: widget.types.couleurDe(bouteilles[i].typeId),
                          origine: widget.annuaire
                              ?.parId(bouteilles[i].adresseId ?? '')
                              ?.nom,
                          emplacement: widget.controller.emplacementDe(
                            bouteilles[i],
                          ),
                          onTap: () => _ouvrir(bouteilles[i]),
                          onAjouter: () => widget.controller.ajouterBouteilles(
                            bouteilles[i].id,
                            1,
                          ),
                          onRetirer: () => widget.controller.retirerBouteilles(
                            bouteilles[i].id,
                            1,
                          ),
                          onSupprimer: () => _supprimer(bouteilles[i]),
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

class _LigneBouteille extends StatelessWidget {
  const _LigneBouteille({
    required this.bouteille,
    required this.couleur,
    required this.emplacement,
    this.origine,
    required this.onTap,
    required this.onAjouter,
    required this.onRetirer,
    required this.onSupprimer,
  });

  final Bouteille bouteille;
  final Color couleur;
  final String emplacement;

  /// Nom de l'adresse d'où vient la bouteille.
  final String? origine;
  final VoidCallback onTap;
  final VoidCallback onAjouter;
  final VoidCallback onRetirer;
  final VoidCallback onSupprimer;

  @override
  Widget build(BuildContext context) {
    final b = bouteille;
    final titre = [b.nom, if (b.millesime != null) '${b.millesime}'].join(' ');
    return Opacity(
      opacity: b.enStock ? 1 : 0.5,
      child: CarteLigne(
        leading: IconeCarree(Icons.wine_bar, couleur: couleur),
        title: Text(titre),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.place_outlined, size: 14),
                const SizedBox(width: 2),
                Flexible(
                  child: Text(
                    emplacement.isEmpty
                        ? 'Emplacement non précisé'
                        : emplacement,
                  ),
                ),
              ],
            ),
            if (b.enStock && b.niveau != null)
              Row(
                children: [
                  const Icon(Icons.opacity, size: 14),
                  const SizedBox(width: 2),
                  Flexible(
                    child: Text(
                      texteNiveau(b.niveau),
                      key: Key('niveau-${b.id}'),
                    ),
                  ),
                ],
              ),
            if (b.aBoireVite(DateTime.now().year))
              Row(
                key: Key('a-boire-${b.id}'),
                children: [
                  const Icon(
                    Icons.hourglass_bottom,
                    size: 14,
                    color: couleurABoire,
                  ),
                  const SizedBox(width: 2),
                  Flexible(
                    child: Text(
                      b.aBoireAvant! < DateTime.now().year
                          ? 'Garde dépassée (${b.aBoireAvant})'
                          : 'À boire avant ${b.aBoireAvant}',
                      style: const TextStyle(color: couleurABoire),
                    ),
                  ),
                ],
              ),
            if (origine != null)
              Row(
                children: [
                  const Icon(Icons.storefront_outlined, size: 14),
                  const SizedBox(width: 2),
                  Flexible(child: Text(origine!)),
                ],
              ),
          ],
        ),
        actions: [
          if (b.enStock)
            IconButton(
              tooltip: 'Retirer 1 du stock',
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: onRetirer,
            )
          else
            IconButton(
              key: Key('supprimer-${b.id}'),
              tooltip: 'Supprimer définitivement',
              icon: const Icon(Icons.delete_outline),
              onPressed: onSupprimer,
            ),
          SizedBox(
            width: 28,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${b.quantite}',
                key: Key('quantite-${b.id}'),
                style: Theme.of(context).textTheme.titleMedium,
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
