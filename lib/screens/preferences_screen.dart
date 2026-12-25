import 'package:flutter/material.dart';

import '../data/liens.dart';
import '../data/notifications.dart';
import '../data/sauvegarde.dart';
import 'repas/actions_repas.dart';
import '../models/section.dart';
import '../widgets/communs.dart';
import '../state/categories_controller.dart';
import '../state/cave_controller.dart';
import '../state/frigo_controller.dart';
import '../state/preferences_controller.dart';
import '../state/recettes_controller.dart';
import '../state/synchro_controller.dart';
import '../state/types_bouteille_controller.dart';
import '../theme.dart';
import '../widgets/menu_lateral.dart';
import '../widgets/page.dart';
import 'cave/types_bouteille_screen.dart';
import 'compte_screen.dart';
import 'frigo/categories_screen.dart';
import 'repas/contraintes_screen.dart';

class PreferencesScreen extends StatelessWidget {
  const PreferencesScreen({
    super.key,
    required this.controller,
    required this.types,
    required this.cave,
    required this.categories,
    required this.frigo,
    this.recettes,
    this.synchro,
    this.ouvrirLien,
    this.sauvegarde,
    this.notifieur,
    this.menu,
  });

  final Sauvegarde? sauvegarde;

  /// Notifications de rappel (null = indisponibles, ex. navigateur).
  final Notifieur? notifieur;

  final PreferencesController controller;
  final TypesBouteilleController types;
  final CaveController cave;
  final CategoriesController categories;
  final FrigoController frigo;

  /// Recettes et leurs contraintes alimentaires.
  final RecettesController? recettes;
  final SynchroController? synchro;
  final OuvrirLien? ouvrirLien;
  final Widget? menu;

  @override
  Widget build(BuildContext context) {
    return PageOdv(
      titre: Section.preferences.libelle,
      sousTitre: 'Apparence et navigation',
      menu: menu,
      corps: ListenableBuilder(
        listenable: Listenable.merge([
          controller,
          types,
          categories,
          ?recettes?.contraintes,
          ?synchro,
        ]),
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          children: [
            if (synchro != null) ...[
              const TitreSection('Compte'),
              CarteGroupe(
                enfants: [
                  ListTile(
                    key: const Key('pref-compte'),
                    leading: const IconeCarree(Icons.cloud_sync_outlined),
                    title: const Text('Compte et synchronisation'),
                    subtitle: Text(
                      synchro!.utilisateur == null
                          ? 'Retrouver vos données sur tous vos appareils'
                          : synchro!.etat.libelle,
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => CompteScreen(
                          synchro: synchro!,
                          ouvrirLien: ouvrirLien,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const TitreSection('Thème'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    for (final t in ChoixTheme.values) ...[
                      if (t != ChoixTheme.values.first)
                        const SizedBox(width: 10),
                      Expanded(
                        child: _VignetteTheme(
                          choix: t,
                          actif: controller.theme == t,
                          onTap: () => controller.changerTheme(t),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const TitreSection('Cave'),
            CarteGroupe(
              enfants: [
                ListTile(
                  key: const Key('pref-types-bouteille'),
                  leading: const IconeCarree(Icons.category_outlined),
                  title: const Text('Types de bouteille'),
                  subtitle: Text(types.elements.map((t) => t.nom).join(', ')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          TypesBouteilleScreen(types: types, cave: cave),
                    ),
                  ),
                ),
              ],
            ),
            const TitreSection('Frigo'),
            CarteGroupe(
              enfants: [
                ListTile(
                  key: const Key('pref-categories'),
                  leading: const IconeCarree(Icons.label_outline),
                  title: const Text('Catégories d\'aliments'),
                  subtitle: Text(
                    categories.elements.map((c) => c.nom).join(', '),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => CategoriesScreen(
                        categories: categories,
                        frigo: frigo,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (recettes?.contraintes != null) ...[
              const TitreSection('Repas & recettes'),
              CarteGroupe(
                enfants: [
                  ListTile(
                    key: const Key('pref-contraintes'),
                    leading: const IconeCarree(Icons.no_food_outlined),
                    title: const Text('Contraintes alimentaires'),
                    subtitle: Text(
                      recettes!.contraintes!.resume ??
                          'Régime, allergies, aliments à exclure',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => ContraintesScreen.ouvrir(context, recettes!),
                  ),
                ],
              ),
            ],
            const TitreSection('Bibliothèque'),
            CarteGroupe(
              enfants: [
                ListTile(
                  key: const Key('pref-objectif-lecture'),
                  leading: const IconeCarree(Icons.flag_circle_outlined),
                  title: const Text('Objectif de lecture'),
                  subtitle: Text(
                    controller.objectifLecture == null
                        ? 'Aucun'
                        : '${controller.objectifLecture} livres par an',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    final n = await demanderNombre(
                      context,
                      titre: 'Livres à lire par an',
                      valeur: controller.objectifLecture,
                    );
                    if (n != null) {
                      await controller.changerObjectifLecture(n);
                    }
                  },
                ),
              ],
            ),
            const TitreSection('Agenda'),
            CarteGroupe(
              enfants: [
                SwitchListTile(
                  key: const Key('pref-jours-feries'),
                  secondary: const IconeCarree(Icons.flag_outlined),
                  title: const Text('Jours fériés'),
                  subtitle: const Text('Affichés dans l\'agenda (France)'),
                  value: controller.joursFeries,
                  onChanged: controller.changerJoursFeries,
                ),
              ],
            ),
            if (notifieur != null) ...[
              const TitreSection('Rappels'),
              CarteGroupe(
                enfants: [
                  SwitchListTile(
                    key: const Key('pref-rappels'),
                    secondary: const IconeCarree(
                      Icons.notifications_active_outlined,
                    ),
                    title: const Text('Notifications de rappel'),
                    subtitle: const Text(
                      'Chaque matin à 8 h : agenda du jour, anniversaires '
                      '(une semaine avant, la veille et le jour même) et '
                      'aliments à consommer. Agenda : aux moments choisis dans '
                      'chaque fiche (30 min avant, sauf autre choix).',
                    ),
                    value: controller.rappels,
                    onChanged: (v) =>
                        _changerRappels(context, controller, notifieur!, v),
                  ),
                ],
              ),
            ],
            if (sauvegarde != null) ...[
              const TitreSection('Sauvegarde'),
              CarteGroupe(
                enfants: [
                  ListTile(
                    key: const Key('exporter-donnees'),
                    leading: const IconeCarree(Icons.save_alt),
                    title: const Text('Exporter mes données'),
                    subtitle: const Text(
                      'Un fichier avec tout le contenu de l\'application',
                    ),
                    onTap: () => _exporter(context, sauvegarde!),
                  ),
                  ListTile(
                    key: const Key('restaurer-donnees'),
                    leading: const IconeCarree(Icons.restore),
                    title: const Text('Restaurer une sauvegarde'),
                    subtitle: const Text(
                      'Remplace les données de l\'appareil par celles du fichier',
                    ),
                    onTap: () => _restaurer(context, sauvegarde!),
                  ),
                ],
              ),
            ],
            const TitreSection('Navigation'),
            CarteGroupe(
              enfants: [
                SwitchListTile(
                  key: const Key('pref-menu-fixe'),
                  secondary: const IconeCarree(Icons.view_sidebar_outlined),
                  title: const Text('Garder le menu ouvert'),
                  subtitle: const Text(
                    'Sur tablette et ordinateur. Sur téléphone, il s\'ouvre '
                    'avec ☰.',
                  ),
                  value: controller.menuFixe,
                  onChanged: controller.changerMenuFixe,
                ),
                ListTile(
                  leading: const IconeCarree(Icons.home_outlined),
                  title: const Text('Écran à l\'ouverture'),
                  subtitle: const Text('Ce que vous voyez en premier'),
                  trailing: _ChoixDemarrage(controller: controller),
                ),
              ],
            ),
            const TitreSection('Rubriques du menu'),
            CarteGroupe(
              enfants: [
                for (final s in Section.masquables)
                  SwitchListTile(
                    key: Key('pref-rubrique-${s.name}'),
                    secondary: IconeCarree(iconeSection(s)),
                    title: Text(s.libelle),
                    value: controller.estVisible(s),
                    onChanged: (v) => controller.changerVisibilite(s, v),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Liste déroulante compacte pour l'écran d'ouverture.
class _ChoixDemarrage extends StatelessWidget {
  const _ChoixDemarrage({required this.controller});

  final PreferencesController controller;

  @override
  Widget build(BuildContext context) {
    final p = PaletteOdv.de(context);
    return Container(
      padding: const EdgeInsets.only(left: 12, right: 4),
      decoration: BoxDecoration(
        color: p.champ,
        borderRadius: BorderRadius.circular(10),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<Section>(
          key: const Key('pref-demarrage'),
          value: controller.ecranDemarrage,
          borderRadius: BorderRadius.circular(12),
          dropdownColor: p.carte,
          items: [
            for (final s in Section.demarrages)
              if (controller.estVisible(s))
                DropdownMenuItem(
                  key: Key('demarrage-${s.name}'),
                  value: s,
                  child: Text(s.libelle),
                ),
          ],
          onChanged: (s) {
            if (s != null) {
              controller.changerEcranDemarrage(s);
            }
          },
        ),
      ),
    );
  }
}

/// Vignette d'aperçu d'un thème (mini fenêtre : menu + contenu).
class _VignetteTheme extends StatelessWidget {
  const _VignetteTheme({
    required this.choix,
    required this.actif,
    required this.onTap,
  });

  final ChoixTheme choix;
  final bool actif;
  final VoidCallback onTap;

  Widget _apercu(PaletteOdv p, Color fond) => Container(
    color: fond,
    padding: const EdgeInsets.all(5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          width: 14,
          decoration: BoxDecoration(
            color: p.menuSelection,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: p.carte,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = PaletteOdv.de(context);
    const fondSombre = Color(0xFF1E201F);
    const fondClair = Color(0xFFF3F4F3);
    final apercu = switch (choix) {
      ChoixTheme.sombre => _apercu(PaletteOdv.sombre, fondSombre),
      ChoixTheme.clair => _apercu(PaletteOdv.clair, fondClair),
      ChoixTheme.systeme => Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: Container(color: fondSombre)),
          Expanded(child: Container(color: fondClair)),
        ],
      ),
    };
    final icone = switch (choix) {
      ChoixTheme.sombre => Icons.dark_mode_outlined,
      ChoixTheme.clair => Icons.light_mode_outlined,
      ChoixTheme.systeme => Icons.devices_outlined,
    };
    return InkWell(
      key: Key('theme-${choix.name}'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: actif ? vertOdv : Colors.transparent,
            width: 2,
          ),
        ),
        child: Column(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(height: 52, child: apercu),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icone,
                  size: 16,
                  color: actif ? p.accentDoux : p.texteSecondaire,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    choix.libelle,
                    style: TextStyle(
                      fontWeight: actif ? FontWeight.w600 : FontWeight.w400,
                      color: actif ? null : p.texteSecondaire,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _exporter(BuildContext context, Sauvegarde s) async {
  final maintenant = DateTime.now();
  String deux(int n) => n.toString().padLeft(2, '0');
  final nom =
      'my_tiny_mess_${maintenant.year}-${deux(maintenant.month)}-'
      '${deux(maintenant.day)}.json';
  final octets = await exporterDonnees(s.depot, s.cles, le: maintenant);
  final ok = await s.enregistrer(nom, octets);
  if (ok && context.mounted) {
    await informer(context, 'Sauvegarde enregistrée : « $nom ».');
  }
}

Future<void> _restaurer(BuildContext context, Sauvegarde s) async {
  final octets = await s.choisir();
  if (octets == null || !context.mounted) {
    return;
  }
  final ContenuSauvegarde contenu;
  try {
    contenu = lireSauvegarde(octets, s.cles);
  } on SauvegardeInvalide catch (e) {
    await informer(context, e.message);
    return;
  }
  final date = contenu.date;
  if (!context.mounted) {
    return;
  }
  if (!await confirmer(
    context,
    'Remplacer toutes les données de l\'appareil par celles de la '
    'sauvegarde${date == null ? '' : ' du ${formaterDate(date)}'} '
    '(${contenu.nombreElements} éléments) ? Ce qui n\'est pas dans le '
    'fichier sera perdu.',
  )) {
    return;
  }
  if (!context.mounted) {
    return;
  }
  await appliquerSauvegarde(s.depot, contenu, s.cles);
  await s.recharger();
  if (context.mounted) {
    await informer(context, 'Sauvegarde restaurée.');
  }
}

/// Active les rappels après avoir demandé l'autorisation du téléphone.
Future<void> _changerRappels(
  BuildContext context,
  PreferencesController controller,
  Notifieur notifieur,
  bool actifs,
) async {
  if (actifs && !await notifieur.autoriser()) {
    if (context.mounted) {
      await informer(
        context,
        'Les notifications sont refusées. Vous pouvez les autoriser dans les '
        'réglages du téléphone (Applications › My Tiny Mess).',
      );
    }
    return;
  }
  await controller.changerRappels(actifs);
}
