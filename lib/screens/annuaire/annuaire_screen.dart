import 'package:flutter/material.dart';

import '../../data/contacts.dart';
import '../../data/liens.dart';
import '../../data/partage_adresse.dart';
import '../../models/adresse.dart';
import '../../state/annuaire_controller.dart';
import '../../widgets/communs.dart';
import '../../widgets/page.dart';
import 'adresse_detail_screen.dart';
import 'formulaire_adresse_screen.dart';
import 'partage.dart';

IconData iconeTypeAdresse(TypeAdresse t) => switch (t) {
  TypeAdresse.personne => Icons.person_outline,
  TypeAdresse.commerce => Icons.storefront_outlined,
  TypeAdresse.restaurant => Icons.restaurant_outlined,
  TypeAdresse.artisan => Icons.handyman_outlined,
  TypeAdresse.sante => Icons.spa_outlined,
  TypeAdresse.site => Icons.public,
  TypeAdresse.festival => Icons.celebration_outlined,
  TypeAdresse.sortie => Icons.place_outlined,
  TypeAdresse.application => Icons.apps,
  TypeAdresse.autre => Icons.bookmark_border,
};

Color couleurTypeAdresse(TypeAdresse t) => switch (t) {
  TypeAdresse.personne => const Color(0xFF5B9BE0),
  TypeAdresse.commerce => const Color(0xFFE5913A),
  TypeAdresse.restaurant => const Color(0xFFD9645A),
  TypeAdresse.artisan => const Color(0xFFC9A26B),
  TypeAdresse.sante => const Color(0xFF4FB286),
  TypeAdresse.site => const Color(0xFF4FA3B8),
  TypeAdresse.festival => const Color(0xFFC77DD1),
  TypeAdresse.sortie => const Color(0xFF6CBF5F),
  TypeAdresse.application => const Color(0xFF8C82E0),
  TypeAdresse.autre => const Color(0xFF8A9690),
};

const couleurFavori = Color(0xFFE5A23A);

/// « Annuaire » : les bonnes adresses, regroupées par type.
class AnnuaireScreen extends StatefulWidget {
  const AnnuaireScreen({
    super.key,
    required this.annuaire,
    required this.ouvrirLien,
    required this.partager,
    this.menu,
    this.choisirContact,
  });

  final AnnuaireController annuaire;

  /// Contacts du téléphone, pour remplir une nouvelle fiche.
  final ChoisirContact? choisirContact;
  final OuvrirLien ouvrirLien;
  final Partager partager;
  final Widget? menu;

  @override
  State<AnnuaireScreen> createState() => _AnnuaireScreenState();
}

class _AnnuaireScreenState extends State<AnnuaireScreen> {
  String _recherche = '';
  TypeAdresse? _type;
  String? _etiquette;
  bool _favoris = false;

  /// Groupes (types) repliés : seul leur titre reste affiché.
  final Set<TypeAdresse> _replies = {};

  void _ajouter() => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => FormulaireAdresseScreen(
        annuaire: widget.annuaire,
        typeParDefaut: _type,
        choisirContact: widget.choisirContact,
      ),
    ),
  );

  void _ouvrir(Adresse a) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => AdresseDetailScreen(
        annuaire: widget.annuaire,
        id: a.id,
        ouvrirLien: widget.ouvrirLien,
        partager: widget.partager,
      ),
    ),
  );

  Widget _puce(
    String libelle,
    bool choisie,
    VoidCallback onTap, {
    Key? key,
    IconData? icone,
  }) => Padding(
    padding: const EdgeInsets.only(right: 6),
    child: ChoiceChip(
      key: key,
      avatar: icone == null || choisie ? null : Icon(icone, size: 18),
      label: Text(libelle),
      selected: choisie,
      onSelected: (_) => setState(onTap),
    ),
  );

  Widget _rangee(List<Widget> puces) => SizedBox(
    height: 48,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: puces,
    ),
  );

  /// Filtres en vigueur (ceux devenus sans objet, après la suppression de
  /// la dernière adresse concernée, sont ignorés) et adresses retenues.
  ({TypeAdresse? type, String? etiquette, bool favoris, List<Adresse> liste})
  _filtrage() {
    final c = widget.annuaire;
    final type = c.types.contains(_type) ? _type : null;
    final etiquette = c.etiquettes.contains(_etiquette) ? _etiquette : null;
    final favoris = _favoris && c.elements.any((a) => a.favori);
    return (
      type: type,
      etiquette: etiquette,
      favoris: favoris,
      liste: c.rechercher(
        texte: _recherche,
        type: type,
        etiquette: etiquette,
        favoris: favoris,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.annuaire;
    return PageOdv(
      titre: 'Annuaire',
      titreWidget: ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          final n = c.elements.length;
          // Filtre ou recherche : seulement les adresses qui correspondent.
          final m = _filtrage().liste.length;
          return TitrePage(
            titre: 'Annuaire',
            sousTitre: n == 0
                ? 'Mes bonnes adresses'
                : '$m bonne${m > 1 ? 's' : ''} adresse${m > 1 ? 's' : ''}'
                      '${m == n ? '' : ' sur $n'}',
          );
        },
      ),
      menu: widget.menu,
      bouton: BoutonAjout(libelle: 'Ajouter une adresse', onPressed: _ajouter),
      corps: ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          if (!c.charge) {
            return const Center(child: CircularProgressIndicator());
          }
          final types = c.types;
          final etiquettes = c.etiquettes;
          final (:type, :etiquette, :favoris, :liste) = _filtrage();
          // Un titre devant chaque type, puis ses adresses (sauf si le
          // groupe est replié).
          final lignes = <Object>[];
          final nombres = <TypeAdresse, int>{};
          TypeAdresse? precedent;
          for (final a in liste) {
            nombres[a.type] = (nombres[a.type] ?? 0) + 1;
            if (a.type != precedent) {
              lignes.add(a.type);
              precedent = a.type;
            }
            if (!_replies.contains(a.type)) {
              lignes.add(a);
            }
          }
          return Column(
            children: [
              ChampRecherche(
                indice: 'Nom, ville, mot-clé…',
                onChanged: (t) => setState(() => _recherche = t),
              ),
              if (c.elements.isNotEmpty)
                _rangee([
                  _puce('Toutes', type == null && !favoris, () {
                    _type = null;
                    _favoris = false;
                  }),
                  _puce(
                    'Favoris',
                    favoris,
                    () => _favoris = !favoris,
                    key: const Key('filtre-favoris'),
                    icone: Icons.star_border,
                  ),
                  for (final t in types)
                    _puce(
                      t.pluriel,
                      type == t,
                      () => _type = type == t ? null : t,
                      key: Key('filtre-type-${t.name}'),
                      icone: iconeTypeAdresse(t),
                    ),
                ]),
              if (etiquettes.isNotEmpty)
                _rangee([
                  for (final e in etiquettes)
                    _puce(
                      '#$e',
                      etiquette == e,
                      () => _etiquette = etiquette == e ? null : e,
                      key: Key('filtre-etiquette-$e'),
                    ),
                ]),
              Expanded(
                child: liste.isEmpty
                    ? ListeVide(
                        icone: Icons.contacts_outlined,
                        message: c.elements.isEmpty
                            ? 'L\'annuaire est vide.\n'
                                  'Notez ici vos bonnes adresses : personnes, '
                                  'commerçants, sites, festivals…'
                            : 'Aucune adresse ne correspond.',
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                        itemCount: lignes.length,
                        itemBuilder: (context, i) => switch (lignes[i]) {
                          final TypeAdresse t => _titreGroupe(t, nombres[t]!),
                          final Adresse a => _ligne(a),
                          _ => const SizedBox.shrink(),
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Titre d'un groupe : touché, il replie ou déplie ses adresses.
  Widget _titreGroupe(TypeAdresse t, int nombre) {
    final replie = _replies.contains(t);
    return InkWell(
      key: Key('groupe-${t.name}'),
      borderRadius: BorderRadius.circular(8),
      onTap: () =>
          setState(() => replie ? _replies.remove(t) : _replies.add(t)),
      child: Row(
        children: [
          Expanded(child: TitreSection('${t.pluriel} ($nombre)')),
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Icon(
              replie ? Icons.expand_more : Icons.expand_less,
              size: 20,
              semanticLabel: replie ? 'Déplier' : 'Replier',
            ),
          ),
        ],
      ),
    );
  }

  Widget _ligne(Adresse a) {
    final details = [
      [?a.relation?.libelle, ?a.description, ?a.lieu].join(' · '),
      a.etiquettes.map((e) => '#$e').join(' '),
    ].where((t) => t.isNotEmpty).join('\n');
    return CarteLigne(
      key: Key('adresse-${a.id}'),
      leading: IconeCarree(
        iconeTypeAdresse(a.type),
        couleur: couleurTypeAdresse(a.type),
      ),
      title: Text(a.nom),
      subtitle: details.isEmpty ? null : Text(details),
      actions: [
        IconButton(
          key: Key('partager-${a.id}'),
          tooltip: 'Partager',
          icon: const Icon(Icons.share_outlined),
          onPressed: () => partagerAdresse(context, a, widget.partager),
        ),
        IconButton(
          tooltip: a.favori ? 'Retirer des favoris' : 'Mettre en favori',
          icon: Icon(
            a.favori ? Icons.star : Icons.star_border,
            color: a.favori ? couleurFavori : null,
          ),
          onPressed: () => widget.annuaire.basculerFavori(a.id),
        ),
      ],
      onTap: () => _ouvrir(a),
    );
  }
}
