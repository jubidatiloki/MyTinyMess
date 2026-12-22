import 'package:flutter/material.dart';

import '../../data/recherche_isbn.dart';
import '../../models/lieu.dart';
import '../../models/livre.dart';
import '../../state/bibliotheque_controller.dart';
import '../../state/lieux_controller.dart';
import '../../state/preferences_controller.dart';
import '../../widgets/communs.dart';
import '../../widgets/lieux.dart';
import '../../widgets/page.dart';
import '../scan_serie_screen.dart';
import 'formulaire_livre_screen.dart';
import 'scanner_isbn_screen.dart';
import 'serie_livres.dart';

/// Icône et couleur de l'avancement d'un livre.
({IconData icone, Color couleur}) styleLecture(StatutLecture s) => switch (s) {
  StatutLecture.aLire => (
    icone: Icons.bookmark_border,
    couleur: const Color(0xFF5BB8E8),
  ),
  StatutLecture.enCours => (
    icone: Icons.auto_stories,
    couleur: const Color(0xFFE5913A),
  ),
  StatutLecture.lu => (
    icone: Icons.check_circle_outline,
    couleur: const Color(0xFF6CBF5F),
  ),
  StatutLecture.souhait => (
    icone: Icons.favorite_border,
    couleur: const Color(0xFFE0708A),
  ),
};

class ListeLivresScreen extends StatefulWidget {
  const ListeLivresScreen({
    super.key,
    required this.controller,
    required this.lieux,
    this.menu,
    this.onGererLieux,
    this.recherche,
    this.scanner,
    this.vueScanner,
    this.preferences,
  });

  /// Appareil photo du scan à la chaîne (null : codes tapés).
  final VueScanner? vueScanner;

  final BibliothequeController controller;

  /// Objectif de lecture de l'année (affiché dans l'en-tête).
  final PreferencesController? preferences;

  /// Emplacements personnalisés (communs avec la cave).
  final LieuxController lieux;

  /// Ouvre l'écran « Emplacements » (bouton de la barre de titre).
  final VoidCallback? onGererLieux;

  /// Recherche des infos d'un livre par ISBN.
  final RechercheIsbn? recherche;

  /// Scanner de code-barres (null = indisponible, ex. Windows).
  final ScannerIsbn? scanner;

  /// Menu latéral (tiroir) affiché par le bouton ☰.
  final Widget? menu;

  @override
  State<ListeLivresScreen> createState() => _ListeLivresScreenState();
}

class _ListeLivresScreenState extends State<ListeLivresScreen> {
  String _recherche = '';
  FiltreLivres _filtre = FiltreLivres.tous;
  String? _lieu;

  Future<void> _ouvrir([Livre? livre, String? isbn]) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => FormulaireLivreScreen(
          controller: widget.controller,
          lieux: widget.lieux,
          livre: livre,
          lieuParDefaut: _lieu,
          recherche: widget.recherche,
          scanner: widget.scanner,
          isbnInitial: isbn,
        ),
      ),
    );
  }

  /// Scanne un code-barres puis ouvre le formulaire pré-rempli.
  Future<void> _scanner() async {
    final isbn = await widget.scanner!(context);
    if (isbn != null && mounted) {
      await _ouvrir(null, isbn);
    }
  }

  /// Plusieurs livres à la suite, dans un même emplacement.
  void _scannerSerie() => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => ScanSerieScreen(
        serie: SerieLivres(
          controller: widget.controller,
          lieux: widget.lieux,
          recherche: widget.recherche!,
        ),
        vueScanner: widget.vueScanner,
        lieuParDefaut: widget.lieux.parId(_lieu ?? '')?.id,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return PageOdv(
      titre: 'Ma bibliothèque',
      titreWidget: ListenableBuilder(
        listenable: Listenable.merge([widget.controller, ?widget.preferences]),
        builder: (context, _) {
          final n = widget.controller.nombreLivres;
          final s = widget.controller.nombreSouhaits;
          final annee = DateTime.now().year;
          final lus = widget.controller.nombreLusEn(annee);
          final objectif = widget.preferences?.objectifLecture;
          return TitrePage(
            titre: 'Ma bibliothèque',
            sousTitre: [
              '$n livre${n > 1 ? 's' : ''}',
              if (s > 0) '$s en liste de souhaits',
              if (objectif != null)
                '$lus/$objectif lu${lus > 1 ? 's' : ''} en $annee'
              else if (lus > 0)
                '$lus lu${lus > 1 ? 's' : ''} en $annee',
            ].join(' · '),
          );
        },
      ),
      menu: widget.menu,
      actions: [
        if (widget.scanner != null || widget.recherche != null)
          BoutonScan(
            un: 'Un livre',
            plusieurs: 'Plusieurs livres à la suite',
            onUn: widget.scanner == null ? null : _scanner,
            onPlusieurs: widget.recherche == null ? null : _scannerSerie,
          ),
        if (widget.onGererLieux != null)
          IconButton(
            tooltip: 'Emplacements',
            icon: const Icon(Icons.shelves),
            onPressed: widget.onGererLieux,
          ),
      ],
      bouton: BoutonAjout(libelle: 'Ajouter un livre', onPressed: _ouvrir),
      corps: ListenableBuilder(
        listenable: Listenable.merge([widget.controller, widget.lieux]),
        builder: (context, _) {
          if (!widget.controller.charge) {
            return const Center(child: CircularProgressIndicator());
          }
          // Lieu filtré supprimé entre-temps : on revient à « tous ».
          final lieu = widget.lieux.parId(_lieu ?? '') == null ? null : _lieu;
          final livres = widget.controller.rechercher(
            texte: _recherche,
            filtre: _filtre,
            lieuId: lieu,
          );
          return Column(
            children: [
              ChampRecherche(
                indice: 'Titre, auteur, genre, emplacement…',
                onChanged: (t) => setState(() => _recherche = t),
              ),
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    if (widget.lieux.arbre(type: TypeLieu.livres).isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: FiltreLieu(
                          lieux: widget.lieux,
                          type: TypeLieu.livres,
                          valeur: lieu,
                          onChanged: (v) => setState(() => _lieu = v),
                        ),
                      ),
                    for (final f in FiltreLivres.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          avatar: switch (f.statut) {
                            // Coché : la coche prend la place de l'icône.
                            final s? when _filtre != f => Icon(
                              styleLecture(s).icone,
                              size: 18,
                              color: styleLecture(s).couleur,
                            ),
                            _ => null,
                          },
                          label: Text(f.libelle),
                          selected: _filtre == f,
                          onSelected: (_) => setState(() => _filtre = f),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: livres.isEmpty
                    ? ListeVide(
                        icone: Icons.menu_book_outlined,
                        message: widget.controller.elements.isEmpty
                            ? 'Aucun livre pour l\'instant.\n'
                                  'Touchez + pour en ajouter un.'
                            : 'Aucun livre ne correspond.',
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                        itemCount: livres.length,
                        itemBuilder: (context, i) => _LigneLivre(
                          livre: livres[i],
                          emplacement: widget.controller.emplacementDe(
                            livres[i],
                          ),
                          onTap: () => _ouvrir(livres[i]),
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

class _LigneLivre extends StatelessWidget {
  const _LigneLivre({
    required this.livre,
    required this.emplacement,
    required this.onTap,
  });

  final Livre livre;
  final String? emplacement;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final details = [
      if (livre.auteur.isNotEmpty) livre.auteur,
      if (livre.serie != null)
        livre.tome == null
            ? livre.serie!
            : '${livre.serie} · tome ${livre.tome}',
      livre.statut.libelle,
    ].join(' · ');
    return CarteLigne(
      onTap: onTap,
      leading: IconeCarree(
        styleLecture(livre.statut).icone,
        couleur: styleLecture(livre.statut).couleur,
      ),
      title: Text(livre.titre),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(details),
          if (!livre.estChezMoi && livre.dateRetour != null)
            Text(
              livre.enRetard()
                  ? 'En retard : à rendre le ${formaterDate(livre.dateRetour!)}'
                  : 'À rendre le ${formaterDate(livre.dateRetour!)}',
              key: Key('retour-${livre.id}'),
              style: TextStyle(
                color: livre.enRetard() ? const Color(0xFFE05A4F) : null,
              ),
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
      actions: livre.estChezMoi
          ? null
          : [
              Chip(
                label: Text(
                  livre.possession == Possession.prete
                      ? 'Prêté à ${livre.personne ?? '?'}'
                      : 'Emprunté à ${livre.personne ?? '?'}',
                  // Une pastille coupe son texte par défaut.
                  maxLines: 4,
                  softWrap: true,
                ),
                visualDensity: VisualDensity.compact,
              ),
            ],
    );
  }
}
