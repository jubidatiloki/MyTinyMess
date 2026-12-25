import 'package:flutter/material.dart';

import '../../models/contrainte.dart';
import '../../state/contraintes_controller.dart';
import '../../state/recettes_controller.dart';
import '../../theme.dart';
import '../../widgets/page.dart';

/// Contraintes alimentaires : régimes à suivre et aliments à exclure. Ouvert
/// depuis les préférences et depuis les recettes.
class ContraintesScreen extends StatefulWidget {
  const ContraintesScreen({
    super.key,
    required this.contraintes,
    required this.recettes,
  });

  final ContraintesController contraintes;

  /// Pour compter les recettes écartées.
  final RecettesController recettes;

  static Future<void> ouvrir(
    BuildContext context,
    RecettesController recettes,
  ) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => ContraintesScreen(
        contraintes: recettes.contraintes!,
        recettes: recettes,
      ),
    ),
  );

  @override
  State<ContraintesScreen> createState() => _ContraintesScreenState();
}

class _ContraintesScreenState extends State<ContraintesScreen> {
  final _aliment = TextEditingController();
  String? _erreur;

  ContraintesController get _c => widget.contraintes;

  @override
  void dispose() {
    _aliment.dispose();
    super.dispose();
  }

  Future<void> _exclure() async {
    if (_aliment.text.trim().isEmpty) {
      return;
    }
    final ok = await _c.exclure(_aliment.text);
    if (mounted) {
      setState(() => _erreur = ok ? null : 'Entrez le nom d\'un aliment');
      if (ok) {
        _aliment.clear();
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const TitreLong('Contraintes alimentaires')),
    // Les recettes suivent les contraintes : un seul contrôleur à écouter.
    body: ListenableBuilder(
      listenable: widget.recettes,
      builder: (context, _) {
        final p = PaletteOdv.de(context);
        final total = widget.recettes.toutes;
        final ecartees = total.where((r) => !widget.recettes.convient(r));
        return ListView(
          padding: margesCentrees(context),
          children: [
            Text(
              'Les recettes qui ne respectent pas ces choix ne sont plus '
              'proposées, ni dans les idées de repas, ni dans le menu de la '
              'semaine.',
              style: TextStyle(color: p.texteSecondaire),
            ),
            const SizedBox(height: 8),
            Text(
              '${ecartees.length} recette${ecartees.length > 1 ? 's' : ''} '
              'masquée${ecartees.length > 1 ? 's' : ''} sur ${total.length}',
              key: const Key('recettes-ecartees'),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const TitreSection('Aliments à exclure'),
            TextField(
              key: const Key('champ-exclure'),
              controller: _aliment,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _exclure(),
              decoration: InputDecoration(
                hintText: 'Champignons, poisson, coriandre…',
                errorText: _erreur,
                suffixIcon: IconButton(
                  key: const Key('valider-exclure'),
                  tooltip: 'Exclure cet aliment',
                  icon: const Icon(Icons.add),
                  onPressed: _exclure,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final c in _c.exclus)
                  InputChip(
                    key: Key(c.id),
                    label: Text(c.aliment!),
                    deleteButtonTooltipMessage: 'Ne plus exclure',
                    onDeleted: () => _c.supprimer(c.id),
                  ),
              ],
            ),
            const TitreSection('Régimes et allergies'),
            CarteGroupe(
              enfants: [
                for (final r in Regime.values)
                  SwitchListTile(
                    key: Key('regime-${r.name}'),
                    title: Text(r.libelle),
                    subtitle: Text(r.detail),
                    value: _c.suit(r),
                    onChanged: (v) => _c.changerRegime(r, v),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Le tri se fait d\'après le nom des ingrédients et peut se '
                    'tromper. En cas d\'allergie, vérifiez toujours la recette '
                    'et les étiquettes.',
                    style: TextStyle(color: p.texteSecondaire),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    ),
  );
}

/// « Contient : lardons, crème » (null si tout convient).
String? resumeConflits(List<Conflit> conflits) => conflits.isEmpty
    ? null
    : 'Contient : ${{for (final c in conflits) ...c.ingredients}.join(', ')}';

/// Ligne en haut des recettes : contraintes en cours, à toucher pour les
/// modifier, et recettes masquées, à montrer quand même si besoin.
class BandeauContraintes extends StatelessWidget {
  const BandeauContraintes({
    super.key,
    required this.recettes,
    required this.masqueesVisibles,
    required this.onMasquees,
  });

  final RecettesController recettes;
  final bool masqueesVisibles;
  final ValueChanged<bool> onMasquees;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: recettes,
    builder: (context, _) {
      final p = PaletteOdv.de(context);
      final resume = recettes.contraintes?.resume;
      return ListTile(
        key: const Key('contraintes-recettes'),
        dense: true,
        leading: Icon(
          Icons.no_food_outlined,
          color: resume == null ? p.texteSecondaire : p.accentDoux,
        ),
        title: Text(resume ?? 'Contraintes alimentaires'),
        subtitle: resume == null
            ? const Text('Régime, allergies, aliments à exclure')
            : null,
        trailing: resume == null
            ? const Icon(Icons.chevron_right)
            : TextButton(
                key: const Key('montrer-masquees'),
                onPressed: () => onMasquees(!masqueesVisibles),
                child: Text(masqueesVisibles ? 'Masquer' : 'Tout voir'),
              ),
        onTap: () => ContraintesScreen.ouvrir(context, recettes),
      );
    },
  );
}
