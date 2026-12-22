import 'package:flutter/material.dart';

import '../data/changelog.dart';
import '../theme.dart';
import 'nouveautes_screen.dart';

/// Fenêtre affichée au premier lancement après une mise à jour.
class NouveautesDialog extends StatelessWidget {
  const NouveautesDialog({super.key, required this.versions});

  /// Versions sorties depuis la dernière utilisée, la plus récente en premier.
  final List<VersionApp> versions;

  @override
  Widget build(BuildContext context) {
    final p = PaletteOdv.de(context);
    return AlertDialog(
      key: const Key('fenetre-nouveautes'),
      icon: const Icon(Icons.auto_awesome, color: vertOdv),
      title: const Text('Application mise à jour'),
      contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      content: SizedBox(
        width: 460,
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final v in versions) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: Text(
                  'Version ${v.version} · ${v.date}',
                  style: TextStyle(
                    color: p.accentDoux,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              for (final n in v.nouveautes)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        iconeNouveaute(n.type),
                        size: 20,
                        color: n.type == TypeNouveaute.correction
                            ? p.texteSecondaire
                            : vertOdv,
                        semanticLabel: n.type.libelle,
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(n.texte)),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: 8),
            Text(
              'À retrouver dans le menu, rubrique « Nouveautés ».',
              style: TextStyle(fontSize: 13, color: p.texteSecondaire),
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          key: const Key('fermer-nouveautes'),
          onPressed: () => Navigator.pop(context),
          child: const Text('C\'est noté'),
        ),
      ],
    );
  }
}
