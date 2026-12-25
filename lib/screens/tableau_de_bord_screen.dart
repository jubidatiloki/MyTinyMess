import 'package:flutter/material.dart';

import '../models/agenda.dart';
import 'agenda/agenda_screen.dart';
import 'repas/batch_cooking_screen.dart';
import 'cave/liste_bouteilles_screen.dart';
import '../models/lieu.dart';
import '../models/section.dart';
import '../state/annuaire_controller.dart';
import '../state/bibliotheque_controller.dart';
import '../state/cave_controller.dart';
import '../state/cuisine.dart';
import '../state/frigo_controller.dart';
import '../state/bazar_controller.dart';
import '../state/lieux_controller.dart';
import '../state/pense_betes_controller.dart';
import 'pense_betes/pense_bete_screen.dart';
import 'pense_betes/pense_betes_screen.dart';
import '../state/preferences_controller.dart';
import '../theme.dart';
import '../widgets/communs.dart';
import '../widgets/lieux.dart';
import '../widgets/page.dart';

/// « Vue d'ensemble » : les pense-bêtes épinglés tout en haut, une
/// tuile par collection avec son compteur, une
/// alerte pour les aliments à consommer vite, puis tous les emplacements
/// avec ce qu'ils contiennent.
class TableauDeBordScreen extends StatelessWidget {
  const TableauDeBordScreen({
    super.key,
    required this.bibliotheque,
    required this.cave,
    required this.frigo,
    required this.bazar,
    required this.penseBetes,
    required this.cuisine,
    required this.annuaire,
    required this.preferences,
    required this.lieux,
    required this.onOuvrir,
    this.onRechercher,
    this.menu,
  });

  final BibliothequeController bibliotheque;
  final CaveController cave;
  final FrigoController frigo;

  /// Mon bazar (garanties, emplacements).
  final BazarController bazar;

  /// Pense-bêtes (les épinglés sont affichés).
  final PenseBetesController penseBetes;

  /// Agenda, repas et courses (carte « Aujourd'hui »).
  final Cuisine cuisine;
  final AnnuaireController annuaire;
  final LieuxController lieux;

  /// Mémorise les groupes d'emplacements repliés.
  final PreferencesController preferences;
  final ValueChanged<Section> onOuvrir;

  /// Ouvre la recherche dans toute l'application.
  final VoidCallback? onRechercher;
  final Widget? menu;

  @override
  Widget build(BuildContext context) {
    return PageOdv(
      titre: Section.accueil.libelle,
      sousTitre: 'Vos collections en un coup d\'œil',
      menu: menu,
      actions: [
        // Au supermarché : la liste de courses en un geste.
        ListenableBuilder(
          listenable: cuisine.courses,
          builder: (context, _) {
            final n = cuisine.courses.nombreAAcheter;
            return IconButton(
              key: const Key('acces-courses'),
              tooltip: 'Liste de courses',
              icon: Badge(
                isLabelVisible: n > 0,
                label: Text('$n'),
                child: const Icon(Icons.shopping_cart_outlined),
              ),
              onPressed: () => onOuvrir(Section.courses),
            );
          },
        ),
        if (onRechercher != null)
          IconButton(
            key: const Key('recherche-globale'),
            tooltip: 'Rechercher partout',
            icon: const Icon(Icons.search),
            onPressed: onRechercher,
          ),
      ],
      corps: ListenableBuilder(
        listenable: Listenable.merge([
          bibliotheque,
          cave,
          bazar,
          penseBetes,
          annuaire,
          lieux,
          preferences,
          cuisine.tout,
        ]),
        builder: (context, _) {
          final aSurveiller = frigo.nombreASurveiller;
          final aBoire = cave.aBoireEnPriorite();
          final garanties = bazar.garantiesBientotFinies();
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (penseBetes.epingles.isNotEmpty) ...[
                  const TitreSection('Pense-bêtes épinglés'),
                  CarteGroupe(
                    key: const Key('carte-pense-betes'),
                    enfants: [
                      for (final n in penseBetes.epingles)
                        ListTile(
                          key: Key('epingle-${n.id}'),
                          leading: IconeCarree(
                            iconePenseBete(n.type),
                            couleur: couleurPenseBete(n.type),
                          ),
                          title: Text(n.nom),
                          subtitle: n.resume.isEmpty
                              ? null
                              : Text(
                                  n.resume,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () =>
                              PenseBeteScreen.ouvrir(context, penseBetes, n),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
                _tuiles(),
                if (aSurveiller > 0) ...[
                  const SizedBox(height: 16),
                  Card(
                    key: const Key('alerte-frigo'),
                    child: ListTile(
                      leading: const IconeCarree(
                        Icons.warning_amber_rounded,
                        couleur: Color(0xFFE5A23A),
                      ),
                      title: Text(
                        '$aSurveiller aliment${aSurveiller > 1 ? 's' : ''} '
                        'à consommer vite',
                      ),
                      subtitle: const Text('Périmés ou bientôt périmés'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => onOuvrir(Section.frigo),
                    ),
                  ),
                ],
                if (aBoire.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Card(
                    key: const Key('alerte-cave'),
                    child: ListTile(
                      leading: const IconeCarree(
                        Icons.hourglass_bottom,
                        couleur: couleurABoire,
                      ),
                      title: Text(
                        '${aBoire.length} vin${aBoire.length > 1 ? 's' : ''} '
                        'à boire en priorité',
                      ),
                      subtitle: Text(
                        aBoire.take(3).map((b) => b.nom).join(', ') +
                            (aBoire.length > 3 ? '…' : ''),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => onOuvrir(Section.cave),
                    ),
                  ),
                ],
                if (garanties.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Card(
                    key: const Key('alerte-garanties'),
                    child: ListTile(
                      leading: const IconeCarree(
                        Icons.verified_user_outlined,
                        couleur: Color(0xFFE5A23A),
                      ),
                      title: Text(
                        '${garanties.length} garantie${garanties.length > 1 ? 's' : ''} '
                        'bientôt finie${garanties.length > 1 ? 's' : ''}',
                      ),
                      subtitle: Text(
                        garanties
                                .take(3)
                                .map(
                                  (o) =>
                                      '${o.nom} (${formaterDate(o.finGarantie!)})',
                                )
                                .join(', ') +
                            (garanties.length > 3 ? '…' : ''),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => onOuvrir(Section.bazar),
                    ),
                  ),
                ],
                const TitreSection('Aujourd\'hui'),
                _aujourdhui(context),
                if (lieux.elements.isEmpty) ...[
                  const TitreSection('Emplacements'),
                  _aucunEmplacement(),
                ] else ...[
                  _titreEmplacements(),
                  for (final type in TypeLieu.values) _emplacements(type),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  /// Événements et repas du jour, articles à acheter.
  Widget _aujourdhui(BuildContext context) {
    final p = PaletteOdv.de(context);
    final jour = DateTime.now();
    final evenements = cuisine.evenements.du(jour);
    final anniversaires = anniversairesDu(annuaire, jour);
    final proches = anniversairesProches(annuaire, jour);
    String? repas(MomentRepas m) {
      final r = cuisine.repas.du(jour, m);
      return cuisine.recettes.recette(r?.recetteId)?.nom ?? r?.libelle;
    }

    final aAcheter = cuisine.courses.nombreAAcheter;
    final seance = cuisine.seances?.prochaine(jour);
    return CarteGroupe(
      key: const Key('carte-aujourdhui'),
      enfants: [
        ListTile(
          leading: const IconeCarree(Icons.calendar_month_outlined),
          title: Text(
            evenements.isEmpty
                ? 'Aucun événement'
                : evenements
                      .map(
                        (e) => [?e.heureLe(jour), e.titreLe(jour)].join(' · '),
                      )
                      .join('\n'),
          ),
          subtitle: Text(jourEnLettres(jour)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => onOuvrir(Section.agenda),
        ),
        for (final a in anniversaires)
          ListTile(
            key: Key('aujourdhui-anniversaire-${a.id}'),
            leading: const IconeCarree(
              Icons.cake_outlined,
              couleur: couleurAnniversaire,
            ),
            title: Text('Anniversaire de ${a.nom}'),
            subtitle: Text(
              [
                switch (a.anniversaire!.ageEn(jour.year)) {
                  null => 'Aujourd\'hui',
                  final age => '$age an${age > 1 ? 's' : ''} aujourd\'hui',
                },
                if (a.idees != null) 'Idées : ${a.idees}',
              ].join('\n'),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => onOuvrir(Section.agenda),
          ),
        for (final (:adresse, :dans) in proches)
          ListTile(
            key: Key('bientot-anniversaire-${adresse.id}'),
            leading: const IconeCarree(
              Icons.card_giftcard,
              couleur: couleurAnniversaire,
            ),
            title: Text(
              dans == 1
                  ? 'Demain : anniversaire de ${adresse.nom}'
                  : 'Dans $dans jours : anniversaire de ${adresse.nom}',
            ),
            subtitle: Text(
              adresse.idees == null
                  ? 'Pensez au cadeau !'
                  : 'Idées : ${adresse.idees}',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => onOuvrir(Section.agenda),
          ),
        if (seance != null)
          Builder(
            builder: (context) => ListTile(
              key: const Key('aujourdhui-seance'),
              leading: const IconeCarree(Icons.soup_kitchen_outlined),
              title: Text(
                jourDe(seance.date) == jourDe(jour)
                    ? 'Batch cooking aujourd\'hui'
                    : seance.date.isBefore(jour)
                    ? 'Batch cooking : plats à ranger'
                    : 'Batch cooking ${jourEnLettres(seance.date)}',
              ),
              subtitle: Text(
                [
                  for (final p in cuisine.platsDe(seance)) p.recette.nom,
                ].join(', '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => SeancesScreen.ouvrirSeance(context, cuisine, seance),
            ),
          ),
        for (final m in MomentRepas.values)
          ListTile(
            leading: IconeCarree(
              m == MomentRepas.midi
                  ? Icons.wb_sunny_outlined
                  : Icons.nightlight_outlined,
            ),
            title: Text(
              repas(m) ?? 'Rien de prévu',
              style: repas(m) == null
                  ? TextStyle(color: p.texteSecondaire)
                  : null,
            ),
            subtitle: Text(m.libelle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () =>
                onOuvrir(repas(m) == null ? Section.recettes : Section.agenda),
          ),
        ListTile(
          leading: const IconeCarree(Icons.shopping_cart_outlined),
          title: Text(
            aAcheter == 0
                ? 'Liste de courses vide'
                : '$aAcheter article${aAcheter > 1 ? 's' : ''} à acheter',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => onOuvrir(Section.courses),
        ),
      ],
    );
  }

  Widget _aucunEmplacement() => Card(
    child: ListTile(
      leading: const IconeCarree(Icons.shelves),
      title: const Text('Aucun emplacement'),
      subtitle: const Text(
        'Créez vos pièces, meubles et étagères pour savoir où est rangé '
        'chaque livre, chaque bouteille et chaque aliment.',
      ),
      trailing: TextButton(
        onPressed: () => onOuvrir(Section.emplacements),
        child: const Text('Créer'),
      ),
    ),
  );

  /// Ce qu'un emplacement contient (sous-emplacements compris).
  int _nombreDans(TypeLieu type, String lieuId) => switch (type) {
    TypeLieu.livres => bibliotheque.nombreDans(lieuId),
    TypeLieu.cave => cave.nombreDans(lieuId),
    TypeLieu.frigo => frigo.nombreDans(lieuId),
    TypeLieu.bazar => bazar.nombreDans(lieuId),
  };

  bool _sansLieu(String? lieuId) => lieux.parId(lieuId ?? '') == null;

  /// « Emplacements » et le bouton qui replie ou déplie tous les groupes.
  Widget _titreEmplacements() {
    final toutReplie = TypeLieu.values.every(
      (t) => preferences.replies.contains(t.name),
    );
    return Row(
      children: [
        const Expanded(child: TitreSection('Emplacements')),
        TextButton.icon(
          key: const Key('regrouper-emplacements'),
          icon: Icon(toutReplie ? Icons.unfold_more : Icons.unfold_less),
          label: Text(toutReplie ? 'Tout déplier' : 'Tout regrouper'),
          onPressed: () => preferences.changerReplies(
            toutReplie ? {} : {for (final t in TypeLieu.values) t.name},
          ),
        ),
      ],
    );
  }

  /// Emplacements visibles : sans le contenu de ceux qui sont repliés.
  List<NoeudLieu> _visibles(List<NoeudLieu> noeuds) {
    final resultat = <NoeudLieu>[];
    int? replie;
    for (final n in noeuds) {
      if (replie != null && n.profondeur > replie) {
        continue;
      }
      replie = preferences.replies.contains(n.lieu.id) ? n.profondeur : null;
      resultat.add(n);
    }
    return resultat;
  }

  /// Un groupe (repliable) par type : les emplacements avec ce qu'ils
  /// contiennent (sous-emplacements compris), puis ce qui n'est pas rangé.
  Widget _emplacements(TypeLieu type) {
    final noeuds = lieux.arbre(type: type);
    final replie = preferences.replies.contains(type.name);
    final sansLieu = switch (type) {
      TypeLieu.livres =>
        bibliotheque.elements
            .where((l) => !l.estSouhait && _sansLieu(l.lieuId))
            .length,
      TypeLieu.cave =>
        cave.elements
            .where((b) => _sansLieu(b.emplacement.lieuId))
            .fold(0, (s, b) => s + b.quantite),
      TypeLieu.frigo =>
        frigo.elements
            .where((a) => _sansLieu(a.lieuId))
            .fold(0, (s, a) => s + a.quantite),
      TypeLieu.bazar =>
        bazar.elements
            .where((o) => _sansLieu(o.lieuId))
            .fold(0, (s, o) => s + o.quantite),
    };
    final total = noeuds
        .where((n) => n.profondeur == 0)
        .fold(sansLieu, (s, n) => s + _nombreDans(type, n.lieu.id));
    final carte = CarteGroupe(
      enfants: [
        ListTile(
          key: Key('groupe-${type.name}'),
          leading: IconeCarree(iconeTypeLieu(type)),
          title: Text(
            type.libelle,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            '$total ${total > 1 ? type.contenu : type.unite} · '
            '${noeuds.length} emplacement${noeuds.length > 1 ? 's' : ''}',
          ),
          trailing: Icon(replie ? Icons.expand_more : Icons.expand_less),
          onTap: () => preferences.basculerRepli(type.name),
        ),
        if (!replie && noeuds.isEmpty)
          ListTile(
            leading: IconeCarree(iconeTypeLieu(type)),
            title: Text('Aucun emplacement pour les ${type.contenu}'),
            trailing: TextButton(
              onPressed: () => onOuvrir(Section.emplacements),
              child: const Text('Créer'),
            ),
          ),
        for (final n in replie ? const <NoeudLieu>[] : _visibles(noeuds))
          _LigneEmplacement(
            key: Key('resume-lieu-${n.lieu.id}'),
            nom: n.lieu.nom,
            profondeur: n.profondeur,
            type: type,
            nombre: _nombreDans(type, n.lieu.id),
            replie: lieux.enfants(n.lieu.id).isEmpty
                ? null
                : preferences.replies.contains(n.lieu.id),
            onReplier: () => preferences.basculerRepli(n.lieu.id),
            onTap: () => onOuvrir(Section.emplacements),
          ),
        if (!replie && sansLieu > 0)
          _LigneEmplacement(
            key: Key('resume-lieu-aucun-${type.name}'),
            nom: 'Sans emplacement',
            profondeur: 0,
            type: type,
            nombre: sansLieu,
            discret: true,
          ),
      ],
    );
    return Padding(padding: const EdgeInsets.only(bottom: 12), child: carte);
  }

  Widget _tuiles() {
    final livres = bibliotheque.nombreLivres;
    final bouteilles = cave.totalBouteilles;
    final aliments = frigo.nombreArticles;
    final adresses = annuaire.elements.length;
    final objets = bazar.total;
    return Wrap(
      spacing: 16,
      runSpacing: 16,
      children: [
        if (preferences.estVisible(Section.bibliotheque))
          TuileCompteur(
            key: const Key('tuile-livres'),
            nombre: livres,
            libelle: livres > 1 ? 'livres' : 'livre',
            image: 'assets/images/bibliotheque.jpg',
            icone: Icons.menu_book,
            couleurs: const [Color(0xFF6B4A2B), Color(0xFF2E2016)],
            onTap: () => onOuvrir(Section.bibliotheque),
          ),
        if (preferences.estVisible(Section.cave))
          TuileCompteur(
            key: const Key('tuile-bouteilles'),
            nombre: bouteilles,
            libelle: bouteilles > 1 ? 'bouteilles' : 'bouteille',
            image: 'assets/images/cave.jpg',
            icone: Icons.wine_bar,
            couleurs: const [Color(0xFF7B1E3A), Color(0xFF2A1218)],
            onTap: () => onOuvrir(Section.cave),
          ),
        if (preferences.estVisible(Section.frigo))
          TuileCompteur(
            key: const Key('tuile-aliments'),
            nombre: aliments,
            libelle: aliments > 1 ? 'aliments' : 'aliment',
            image: 'assets/images/frigo.jpg',
            icone: Icons.kitchen,
            couleurs: const [Color(0xFF2F6F7E), Color(0xFF143238)],
            onTap: () => onOuvrir(Section.frigo),
          ),
        if (preferences.estVisible(Section.bazar))
          TuileCompteur(
            key: const Key('tuile-objets'),
            nombre: objets,
            libelle: objets > 1 ? 'objets' : 'objet',
            image: 'assets/images/bazar.jpg',
            icone: Icons.inventory_2,
            couleurs: const [Color(0xFF5E6B3A), Color(0xFF262C16)],
            onTap: () => onOuvrir(Section.bazar),
          ),
        if (preferences.estVisible(Section.annuaire))
          TuileCompteur(
            key: const Key('tuile-adresses'),
            nombre: adresses,
            libelle: adresses > 1 ? 'adresses' : 'adresse',
            image: 'assets/images/annuaire.jpg',
            icone: Icons.contacts,
            couleurs: const [Color(0xFF4B4A86), Color(0xFF1D1C38)],
            onTap: () => onOuvrir(Section.annuaire),
          ),
      ],
    );
  }
}

/// Ligne « Salon ……… 📖 12 » de la vue d'ensemble.
class _LigneEmplacement extends StatelessWidget {
  const _LigneEmplacement({
    super.key,
    required this.nom,
    required this.profondeur,
    required this.type,
    required this.nombre,
    this.onTap,
    this.discret = false,
    this.replie,
    this.onReplier,
  });

  final String nom;
  final int profondeur;
  final TypeLieu type;

  /// Livres ou bouteilles (selon [type]) rangés dans cet emplacement.
  final int nombre;
  final VoidCallback? onTap;

  /// Ligne « Sans emplacement » : en italique.
  final bool discret;

  /// Contenu replié ou non (null = pas de sous-emplacement).
  final bool? replie;
  final VoidCallback? onReplier;

  @override
  Widget build(BuildContext context) {
    final p = PaletteOdv.de(context);
    return ListTile(
      onTap: onTap,
      contentPadding: EdgeInsets.only(left: 16 + 24.0 * profondeur, right: 16),
      leading: IconeCarree(
        discret
            ? Icons.help_outline
            : (profondeur == 0
                  ? iconeTypeLieu(type)
                  : Icons.subdirectory_arrow_right),
      ),
      title: Text(
        nom,
        style: discret
            ? TextStyle(fontStyle: FontStyle.italic, color: p.texteSecondaire)
            : null,
      ),
      trailing: Tooltip(
        message: '$nombre ${type.contenu}',
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              iconeTypeLieu(type),
              size: 16,
              color: nombre == 0 ? p.separateur : p.accentDoux,
            ),
            const SizedBox(width: 6),
            SizedBox(
              width: 32,
              child: Text(
                '$nombre',
                textAlign: TextAlign.end,
                style: TextStyle(
                  color: nombre == 0 ? p.texteSecondaire : null,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (replie != null)
              IconButton(
                tooltip: replie! ? 'Déplier' : 'Regrouper',
                icon: Icon(replie! ? Icons.expand_more : Icons.expand_less),
                onPressed: onReplier,
              ),
          ],
        ),
      ),
    );
  }
}

/// Tuile carrée : photo en fond, gros chiffre en haut, libellé en bas.
/// Si la photo n'existe pas encore, un dégradé avec une icône la remplace.
class TuileCompteur extends StatelessWidget {
  const TuileCompteur({
    super.key,
    required this.nombre,
    required this.libelle,
    required this.image,
    required this.icone,
    required this.couleurs,
    required this.onTap,
  });

  static const taille = 156.0;

  final int nombre;
  final String libelle;
  final String image;
  final IconData icone;
  final List<Color> couleurs;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const ombreTexte = [Shadow(blurRadius: 6, color: Colors.black87)];
    final remplacement = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: couleurs,
        ),
      ),
      child: Align(
        alignment: Alignment.centerRight,
        child: Icon(icone, size: 90, color: Colors.white12),
      ),
    );
    return Container(
      width: taille,
      height: taille,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Colors.black38,
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  image,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => remplacement,
                ),
                // Voile sombre pour que le texte reste lisible sur la photo.
                const DecoratedBox(
                  decoration: BoxDecoration(color: Colors.black26),
                ),
                Positioned(
                  left: 8,
                  top: 4,
                  right: 8,
                  height: 80,
                  child: FittedBox(
                    alignment: Alignment.centerLeft,
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '$nombre',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 64,
                        fontWeight: FontWeight.w300,
                        shadows: ombreTexte,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 8,
                  right: 8,
                  bottom: 8,
                  height: 30,
                  child: FittedBox(
                    alignment: Alignment.centerRight,
                    fit: BoxFit.scaleDown,
                    child: Text(
                      libelle,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontStyle: FontStyle.italic,
                        fontWeight: FontWeight.w600,
                        shadows: ombreTexte,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
