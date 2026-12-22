import 'package:flutter/material.dart';

import '../../models/pense_bete.dart';
import '../../state/pense_betes_controller.dart';
import '../../theme.dart';
import '../../widgets/communs.dart';
import '../../widgets/page.dart';
import 'pense_bete_screen.dart';

IconData iconePenseBete(TypePenseBete t) => switch (t) {
  TypePenseBete.note => Icons.sticky_note_2_outlined,
  TypePenseBete.aFaire => Icons.checklist,
  TypePenseBete.aPreparer => Icons.luggage_outlined,
};

Color couleurPenseBete(TypePenseBete t) => switch (t) {
  TypePenseBete.note => const Color(0xFFF2C14E),
  TypePenseBete.aFaire => const Color(0xFF6CBF5F),
  TypePenseBete.aPreparer => const Color(0xFF5BB8E8),
};

/// Rubrique « Pense-bêtes » : notes, choses à faire, choses à préparer.
class PenseBetesScreen extends StatefulWidget {
  const PenseBetesScreen({super.key, required this.controller, this.menu});

  final PenseBetesController controller;
  final Widget? menu;

  @override
  State<PenseBetesScreen> createState() => _PenseBetesScreenState();
}

class _PenseBetesScreenState extends State<PenseBetesScreen> {
  String _recherche = '';
  TypePenseBete? _type;

  /// Demande la sorte de pense-bête, puis l'ouvre.
  Future<void> _creer() async {
    final type = await showModalBottomSheet<TypePenseBete>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final t in TypePenseBete.values)
              ListTile(
                key: Key('nouveau-${t.name}'),
                leading: IconeCarree(
                  iconePenseBete(t),
                  couleur: couleurPenseBete(t),
                ),
                title: Text(t.libelle),
                subtitle: Text(t.aide),
                onTap: () => Navigator.pop(context, t),
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
    if (type != null && mounted) {
      await PenseBeteScreen.ouvrir(
        context,
        widget.controller,
        widget.controller.nouveau(type),
      );
    }
  }

  @override
  Widget build(BuildContext context) => PageOdv(
    titre: 'Pense-bêtes',
    titreWidget: ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final n = widget.controller.elements.length;
        return TitrePage(
          titre: 'Pense-bêtes',
          sousTitre: n == 0
              ? 'Notes et listes'
              : '$n pense-bête${n > 1 ? 's' : ''}',
        );
      },
    ),
    menu: widget.menu,
    bouton: BoutonAjout(libelle: 'Nouveau pense-bête', onPressed: _creer),
    corps: ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        if (!widget.controller.charge) {
          return const Center(child: CircularProgressIndicator());
        }
        final liste = widget.controller.rechercher(
          texte: _recherche,
          type: _type,
        );
        return Column(
          children: [
            ChampRecherche(
              indice: 'Titre, contenu…',
              onChanged: (t) => setState(() => _recherche = t),
            ),
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final t in [null, ...TypePenseBete.values])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        key: Key('filtre-pense-${t?.name ?? 'tous'}'),
                        label: Text(switch (t) {
                          null => 'Tous',
                          TypePenseBete.note => 'Notes',
                          _ => t.libelle,
                        }),
                        selected: _type == t,
                        onSelected: (_) => setState(() => _type = t),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: liste.isEmpty
                  ? ListeVide(
                      icone: Icons.sticky_note_2_outlined,
                      message: widget.controller.elements.isEmpty
                          ? 'Aucun pense-bête pour l\'instant.\n'
                                'Touchez « Nouveau pense-bête » pour une note '
                                'ou une liste à cocher.'
                          : 'Aucun pense-bête ne correspond.',
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                      itemCount: liste.length,
                      itemBuilder: (context, i) => _carte(context, liste[i]),
                    ),
            ),
          ],
        );
      },
    ),
  );

  Widget _carte(BuildContext context, PenseBete p) {
    final resume = [
      if (p.resume.isNotEmpty) p.resume,
      // Les premières lignes qui restent à cocher.
      for (final l in p.lignes.where((l) => !l.fait).take(3)) '• ${l.texte}',
    ].join('\n');
    return CarteLigne(
      key: Key('pense-${p.id}'),
      leading: IconeCarree(
        iconePenseBete(p.type),
        couleur: couleurPenseBete(p.type),
      ),
      title: Text(p.nom),
      subtitle: resume.isEmpty
          ? null
          : Text(resume, maxLines: 4, overflow: TextOverflow.ellipsis),
      trailing: IconButton(
        key: Key('epingler-${p.id}'),
        tooltip: p.epingle ? 'Ne plus épingler' : 'Épingler',
        icon: Icon(
          p.epingle ? Icons.push_pin : Icons.push_pin_outlined,
          color: p.epingle ? vertOdv : null,
        ),
        onPressed: () => widget.controller.epingler(p.id, !p.epingle),
      ),
      onTap: () => PenseBeteScreen.ouvrir(context, widget.controller, p),
    );
  }
}
