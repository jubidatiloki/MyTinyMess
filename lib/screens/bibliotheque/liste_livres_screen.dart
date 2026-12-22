import 'package:flutter/material.dart';

import '../../data/recherche_isbn.dart';
import '../../models/lieu.dart';
import '../../models/livre.dart';
import '../../state/bibliotheque_controller.dart';
import '../../state/collection_controller.dart';
import '../../state/lieux_controller.dart';
import '../../state/preferences_controller.dart';
import '../../widgets/communs.dart';
import '../../widgets/lieux.dart';
import '../../widgets/page.dart';
import '../scan_serie_screen.dart';
import 'formulaire_livre_screen.dart';
import 'saga_screen.dart';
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

  /// Sagas dépliées (noms normalisés).
  final _depliees = <String>{};

  /// Livres cochés pour les mettre dans une saga (null : pas en cours).
  Set<String>? _coches;

  /// Sans préférences enregistrées (tests), le choix reste dans l'écran.
  bool _regrouperIci = true;
  bool get _regrouper => widget.preferences?.sagasRegroupees ?? _regrouperIci;

  void _basculerRegroupement() {
    final p = widget.preferences;
    if (p != null) {
      p.changerSagasRegroupees(!p.sagasRegroupees);
    } else {
      setState(() => _regrouperIci = !_regrouperIci);
    }
  }

  void _cocher(String id) => setState(() {
    final c = _coches ??= {};
    if (!c.remove(id)) {
      c.add(id);
    }
  });

  /// Nom et numéros de tome ; la saga enregistrée s'affiche dépliée.
  Future<void> _ouvrirSaga(List<Livre> livres) async {
    final nom = await Navigator.push(
      context,
      MaterialPageRoute<String>(
        builder: (_) =>
            SagaScreen(controller: widget.controller, livres: livres),
      ),
    );
    if (nom != null && mounted) {
      setState(() {
        _coches = null;
        _depliees.add(normaliser(nom));
      });
    }
  }

  Future<void> _chercherSagas() async {
    final messages = ScaffoldMessenger.of(context);
    final livres = widget.controller.sansSagaAvecIsbn;
    if (livres.isEmpty) {
      messages.showSnackBar(
        const SnackBar(
          content: Text('Aucun livre à compléter (il faut un ISBN).'),
        ),
      );
      return;
    }
    final r = await showDialog<({int trouves, int echecs})>(
      context: context,
      barrierDismissible: false,
      builder: (_) => RechercheSagasDialog(
        controller: widget.controller,
        recherche: widget.recherche!,
        livres: livres,
      ),
    );
    if (r == null) {
      return;
    }
    messages.showSnackBar(
      SnackBar(
        content: Text(
          [
            switch (r.trouves) {
              0 => 'Aucune saga trouvée',
              1 => '1 livre rangé dans sa saga',
              final n => '$n livres rangés dans leur saga',
            },
            if (r.echecs > 0) 'recherche impossible pour ${r.echecs}',
          ].join(' · '),
        ),
      ),
    );
  }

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
        ListenableBuilder(
          listenable: Listenable.merge([?widget.preferences]),
          builder: (context, _) => PopupMenuButton<VoidCallback>(
            key: const Key('menu-sagas'),
            tooltip: 'Sagas',
            icon: const Icon(Icons.collections_bookmark_outlined),
            onSelected: (action) => action(),
            itemBuilder: (_) => [
              CheckedPopupMenuItem(
                key: const Key('regrouper-sagas'),
                value: _basculerRegroupement,
                checked: _regrouper,
                child: const Text('Regrouper par saga'),
              ),
              PopupMenuItem(
                key: const Key('choisir-saga'),
                value: () => setState(() => _coches = {}),
                child: const Text('Mettre des livres dans une saga'),
              ),
              if (widget.recherche != null)
                PopupMenuItem(
                  key: const Key('chercher-sagas'),
                  value: _chercherSagas,
                  child: const Text('Retrouver les sagas en ligne'),
                ),
            ],
          ),
        ),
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
      bouton: switch (_coches) {
        null => BoutonAjout(libelle: 'Ajouter un livre', onPressed: _ouvrir),
        final c when c.isEmpty => null,
        final c => FloatingActionButton.extended(
          key: const Key('valider-saga'),
          heroTag: null,
          icon: const Icon(Icons.collections_bookmark_outlined),
          label: Text('Choisir la saga (${c.length})'),
          onPressed: () =>
              _ouvrirSaga([for (final id in c) ?widget.controller.parId(id)]),
        ),
      },
      corps: ListenableBuilder(
        listenable: Listenable.merge([
          widget.controller,
          widget.lieux,
          ?widget.preferences,
        ]),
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
          final lignes = _lignes(livres);
          return Column(
            children: [
              if (_coches != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 4, 0),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text('Cochez les livres de la même saga'),
                      ),
                      IconButton(
                        key: const Key('annuler-saga'),
                        tooltip: 'Annuler',
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() => _coches = null),
                      ),
                    ],
                  ),
                ),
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
                        itemCount: lignes.length,
                        itemBuilder: (context, i) => lignes[i](),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Lignes de la liste, construites seulement une fois à l'écran.
  List<Widget Function()> _lignes(List<Livre> livres) {
    final coches = _coches;
    Widget ligne(Livre l, {bool dansSaga = false}) => _LigneLivre(
      livre: l,
      emplacement: widget.controller.emplacementDe(l),
      dansSaga: dansSaga,
      coche: coches?.contains(l.id),
      onTap: () => coches == null ? _ouvrir(l) : _cocher(l.id),
      onLongPress: () => _cocher(l.id),
    );
    // Pendant le choix, chaque livre doit pouvoir être coché.
    if (!_regrouper || coches != null) {
      return [for (final l in livres) () => ligne(l)];
    }
    // Une recherche montre directement les livres trouvés.
    final toutDeplier = _recherche.trim().isNotEmpty;
    final lignes = <Widget Function()>[];
    for (final g in widget.controller.grouper(livres)) {
      final saga = g.saga;
      if (saga == null) {
        lignes.add(() => ligne(g.livres.single));
        continue;
      }
      final cle = normaliser(saga);
      final depliee = toutDeplier || _depliees.contains(cle);
      lignes.add(
        () => _LigneSaga(
          key: Key('saga-$cle'),
          nom: saga,
          livres: g.livres,
          manquants: _filtre == FiltreLivres.tous
              ? widget.controller.tomes(saga).manquants
              : const [],
          depliee: depliee,
          onTap: toutDeplier
              ? null
              : () => setState(() {
                  if (!_depliees.remove(cle)) {
                    _depliees.add(cle);
                  }
                }),
          onModifier: () => _ouvrirSaga(widget.controller.livresDeSaga(saga)),
        ),
      );
      if (depliee) {
        lignes.addAll([
          for (final l in g.livres) () => ligne(l, dansSaga: true),
        ]);
      }
    }
    return lignes;
  }
}

/// « Harry Potter (7 tomes) » : se déplie sur ses livres.
class _LigneSaga extends StatelessWidget {
  const _LigneSaga({
    super.key,
    required this.nom,
    required this.livres,
    required this.manquants,
    required this.depliee,
    required this.onTap,
    required this.onModifier,
  });

  final String nom;
  final List<Livre> livres;
  final List<int> manquants;
  final bool depliee;
  final VoidCallback? onTap;
  final VoidCallback onModifier;

  @override
  Widget build(BuildContext context) {
    final lus = livres.where((l) => l.statut == StatutLecture.lu).length;
    final auteur = livres
        .map((l) => l.auteur)
        .where((a) => a.isNotEmpty)
        .firstOrNull;
    return CarteLigne(
      onTap: onTap,
      leading: const IconeCarree(
        Icons.collections_bookmark,
        couleur: Color(0xFFA98BE0),
      ),
      title: Text('$nom (${livres.length} tomes)'),
      subtitle: Text(
        [
          ?auteur,
          if (lus > 0) '$lus lu${lus > 1 ? 's' : ''} sur ${livres.length}',
          if (manquants.isNotEmpty)
            'manquant${manquants.length > 1 ? 's' : ''} : '
                '${_enIntervalles(manquants)}',
        ].join(' · '),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Modifier la saga',
            icon: const Icon(Icons.edit_outlined, size: 20),
            onPressed: onModifier,
          ),
          if (onTap != null)
            Icon(depliee ? Icons.expand_less : Icons.expand_more),
        ],
      ),
    );
  }

  /// [2, 3, 4, 8] → « 2 à 4, 8 » (une longue saga a vite 50 manquants).
  static String _enIntervalles(List<int> tomes) {
    final morceaux = <String>[];
    for (var i = 0; i < tomes.length; i++) {
      final debut = i;
      while (i + 1 < tomes.length && tomes[i + 1] == tomes[i] + 1) {
        i++;
      }
      morceaux.add(switch (i - debut) {
        0 => '${tomes[i]}',
        1 => '${tomes[debut]}, ${tomes[i]}',
        _ => '${tomes[debut]} à ${tomes[i]}',
      });
    }
    return morceaux.join(', ');
  }
}

class _LigneLivre extends StatelessWidget {
  const _LigneLivre({
    required this.livre,
    required this.emplacement,
    required this.onTap,
    this.onLongPress,
    this.dansSaga = false,
    this.coche,
  });

  /// Sous la ligne de sa saga : en retrait, sans répéter son nom.
  final bool dansSaga;

  /// Case à cocher à la place de l'icône (null : pas de choix en cours).
  final bool? coche;
  final VoidCallback? onLongPress;

  final Livre livre;
  final String? emplacement;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final saga = livre.saga;
    final tome = livre.numeroTome;
    final details = [
      if (dansSaga && tome != null) 'Tome $tome',
      if (livre.auteur.isNotEmpty) livre.auteur,
      if (saga != null && !dansSaga) tome == null ? saga : '$saga · tome $tome',
      livre.statut.libelle,
    ].join(' · ');
    final carte = CarteLigne(
      onTap: onTap,
      onLongPress: onLongPress,
      leading: coche == null
          ? IconeCarree(
              styleLecture(livre.statut).icone,
              couleur: styleLecture(livre.statut).couleur,
            )
          : IgnorePointer(
              child: SizedBox(
                width: 36,
                child: Checkbox(value: coche, onChanged: (_) {}),
              ),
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
    return dansSaga
        ? Padding(padding: const EdgeInsets.only(left: 20), child: carte)
        : carte;
  }
}
