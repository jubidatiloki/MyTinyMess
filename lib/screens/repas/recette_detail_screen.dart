import 'package:flutter/material.dart';

import '../../models/recette.dart';
import '../../state/cuisine.dart';
import '../../state/recettes_controller.dart';
import '../../theme.dart';
import '../../widgets/communs.dart';
import '../../widgets/page.dart';
import 'actions_repas.dart';
import 'contraintes_screen.dart';
import 'formulaire_recette_screen.dart';
import 'photo_recette.dart';

/// Fiche d'une recette : ingrédients (présents ou non dans le frigo),
/// préparation, et actions (prévoir, courses, ajouter au carnet).
class RecetteDetailScreen extends StatefulWidget {
  const RecetteDetailScreen({
    super.key,
    required this.cuisine,
    required this.recette,
  });

  final Cuisine cuisine;
  final Recette recette;

  @override
  State<RecetteDetailScreen> createState() => _RecetteDetailScreenState();
}

class _RecetteDetailScreenState extends State<RecetteDetailScreen> {
  Cuisine get cuisine => widget.cuisine;
  Recette get recette => widget.recette;

  /// Nombre de personnes choisi (null : celui de la recette).
  int? _personnes;

  Future<void> _faite() async {
    await cuisine.recettes.marquerFaite(recette.id);
    if (mounted) {
      final n = cuisine.recettes.suivi(recette.id).fois;
      await informer(
        context,
        n == 1
            ? 'Bravo ! Première fois pour « ${recette.nom} ».'
            : 'Bravo ! « ${recette.nom} » faite $n fois.',
      );
    }
  }

  Future<void> _ajouterAuCarnet(BuildContext context) async {
    await cuisine.recettes.ajouterAuCarnet(recette);
    if (context.mounted) {
      await informer(context, '« ${recette.nom} » ajoutée à votre carnet.');
    }
  }

  Future<void> _supprimer(BuildContext context) async {
    if (!await confirmer(
      context,
      'Supprimer la recette « ${recette.nom} » ?',
    )) {
      return;
    }
    await cuisine.recettes.supprimer(recette.id);
    if (context.mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = PaletteOdv.de(context);
    return ListenableBuilder(
      listenable: cuisine.tout,
      builder: (context, _) {
        // Recette personnelle modifiée entre-temps : on affiche la nouvelle.
        final r = recette.modifiable
            ? (cuisine.recettes.recette(recette.id) ?? recette)
            : recette;
        final noms = [
          for (final a in cuisine.frigo.elements)
            if (a.enStock) a.nom,
        ];
        final s = cuisine.recettes.analyser(r, noms);
        final vins = cuisine.cave?.accordsPour(r) ?? const [];
        final conflits = cuisine.recettes.conflits(r);
        final photo = cuisine.recettes.photo(r.id);
        final suivi = cuisine.recettes.suivi(recette.id);
        final personnes = _personnes ?? r.personnes;
        final facteur = r.personnes == null || personnes == null
            ? 1.0
            : personnes / r.personnes!;
        final etapes = r.etapes
            .split('\n')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
        return Scaffold(
          appBar: AppBar(
            title: TitreLong(r.nom),
            actions: [
              if (r.source != SourceRecette.enLigne)
                IconButton(
                  key: const Key('favori-recette'),
                  tooltip: suivi.favori
                      ? 'Retirer des favoris'
                      : 'Ajouter aux favoris',
                  icon: Icon(
                    suivi.favori ? Icons.star : Icons.star_border,
                    color: suivi.favori ? const Color(0xFFE5A23A) : null,
                  ),
                  onPressed: () => cuisine.recettes.basculerFavori(r.id),
                ),
              if (r.modifiable) ...[
                IconButton(
                  tooltip: 'Modifier',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => FormulaireRecetteScreen(
                        recettes: cuisine.recettes,
                        choisirPhoto: cuisine.choisirPhoto,
                        recette: r,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Supprimer',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _supprimer(context),
                ),
              ],
            ],
          ),
          bottomNavigationBar: r.source == SourceRecette.enLigne
              ? BarreEnregistrer(
                  libelle: 'Ajouter à mon carnet',
                  onPressed: () => _ajouterAuCarnet(context),
                )
              : null,
          body: ListView(
            padding: margesCentrees(context),
            children: [
              GrandePhotoRecette(
                recette: r,
                octets: photo,
                onModifier: r.source == SourceRecette.enLigne
                    ? null
                    : () => demanderPhoto(
                        context,
                        choisir: cuisine.choisirPhoto,
                        dejaPhoto: photo != null,
                        onPhoto: (o) => cuisine.recettes.definirPhoto(r, o),
                      ),
              ),
              const SizedBox(height: 12),
              if (conflits.isNotEmpty) ...[
                Card(
                  key: const Key('recette-interdite'),
                  child: ListTile(
                    leading: const IconeCarree(
                      Icons.warning_amber_rounded,
                      couleur: Color(0xFFE5A23A),
                    ),
                    title: const Text('Ne respecte pas vos contraintes'),
                    subtitle: Text(
                      [
                        for (final c in conflits)
                          '${c.contrainte.libelle} : '
                              '${c.ingredients.join(', ')}',
                      ].join('\n'),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () =>
                        ContraintesScreen.ouvrir(context, cuisine.recettes),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final st in r.styles) Chip(label: Text(st.libelle)),
                  if (r.minutes != null)
                    Chip(
                      avatar: const Icon(Icons.timer_outlined, size: 18),
                      label: Text('${r.minutes} min'),
                    ),
                  if (suivi.fois > 0)
                    Chip(
                      key: const Key('recette-faite'),
                      avatar: const Icon(Icons.check, size: 18),
                      label: Text(
                        'Faite ${suivi.fois} fois'
                        '${suivi.derniere == null ? '' : ' · ${jourCourt(suivi.derniere!)}'}',
                      ),
                    ),
                  if (r.source == SourceRecette.enLigne)
                    const Chip(label: Text('En ligne (en anglais)')),
                ],
              ),
              if (r.personnes != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.people_outline),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Pour $personnes personne${personnes! > 1 ? 's' : ''}',
                          key: const Key('personnes-recette'),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Une personne de moins',
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: personnes > 1
                            ? () => setState(() => _personnes = personnes - 1)
                            : null,
                      ),
                      IconButton(
                        tooltip: 'Une personne de plus',
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: personnes < 50
                            ? () => setState(() => _personnes = personnes + 1)
                            : null,
                      ),
                    ],
                  ),
                ),
              const TitreSection('Ingrédients'),
              Card(
                child: Column(
                  children: [
                    for (final i in r.ingredients)
                      ListTile(
                        dense: true,
                        leading: Icon(
                          i.placard
                              ? Icons.kitchen_outlined
                              : s.disponibles.contains(i)
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          color: i.placard
                              ? p.texteSecondaire
                              : s.disponibles.contains(i)
                              ? vertOdv
                              : const Color(0xFFE5A23A),
                        ),
                        title: Text(
                          Ingredient(
                            nom: i.nom,
                            quantite: quantiteAjustee(i.quantite, facteur),
                          ).libelle,
                        ),
                        subtitle: i.placard
                            ? const Text('Placard')
                            : s.disponibles.contains(i)
                            ? const Text('Dans le frigo')
                            : const Text('Manquant'),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (r.source != SourceRecette.enLigne)
                    FilledButton.tonalIcon(
                      key: const Key('recette-je-l-ai-faite'),
                      icon: const Icon(Icons.check_circle_outline),
                      label: const Text('Je l\'ai faite'),
                      onPressed: _faite,
                    ),
                  FilledButton.tonalIcon(
                    key: const Key('prevoir-recette'),
                    icon: const Icon(Icons.event_available_outlined),
                    label: const Text('Prévoir dans l\'agenda'),
                    onPressed: () => prevoirRecette(context, cuisine, r),
                  ),
                  if (s.manquants.isNotEmpty)
                    FilledButton.tonalIcon(
                      key: const Key('manquants-courses'),
                      icon: const Icon(Icons.add_shopping_cart),
                      label: Text(
                        'Ajouter les ${s.manquants.length} manquants aux courses',
                      ),
                      onPressed: () =>
                          ajouterManquantsAuxCourses(context, cuisine, r),
                    ),
                ],
              ),
              if (vins.isNotEmpty) ...[
                const TitreSection('Quel vin ?'),
                CarteGroupe(
                  enfants: [
                    for (final b in vins)
                      ListTile(
                        key: Key('accord-${b.id}'),
                        leading: const Icon(Icons.wine_bar),
                        title: Text(
                          [
                            b.nom,
                            if (b.millesime != null) '${b.millesime}',
                          ].join(' '),
                        ),
                        subtitle: Text(
                          '${b.quantite} en cave · avec ${b.accords}',
                        ),
                      ),
                  ],
                ),
              ],
              if (etapes.isNotEmpty) ...[
                const TitreSection('Préparation'),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var n = 0; n < etapes.length; n++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Text(
                              '${n + 1}. ${etapes[n]}',
                              style: const TextStyle(height: 1.4),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
              if (r.conseils.trim().isNotEmpty) ...[
                const TitreSection('Conseils'),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.tips_and_updates_outlined),
                    title: Text(
                      r.conseils.trim(),
                      key: const Key('conseils-recette'),
                      style: const TextStyle(height: 1.4),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// « 4/5 ingrédients · Manque : farine, crème » pour les listes.
String resumeSuggestion(Suggestion s) {
  final total = s.disponibles.length + s.manquants.length;
  if (s.complete) {
    return 'Tout est dans le frigo';
  }
  return '${s.disponibles.length}/$total ingrédients · Manque : '
      '${s.manquants.map((i) => i.nom).join(', ')}';
}
