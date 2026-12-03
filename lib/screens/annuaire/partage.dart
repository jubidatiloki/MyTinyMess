import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/partage_adresse.dart';
import '../../models/adresse.dart';
import '../repas/actions_repas.dart';

/// Demande quoi partager : la fiche en texte, ou la fiche avec le lien qui
/// l'ajoute dans My Tiny Mess. Renvoie le texte choisi, null si annulé.
Future<String?> choisirTextePartage(BuildContext context, Adresse a) =>
    showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                'Partager « ${a.nom} »',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            ListTile(
              key: const Key('partage-texte'),
              leading: const Icon(Icons.notes),
              title: const Text('Les informations en texte'),
              subtitle: const Text('Pour tout le monde'),
              onTap: () => Navigator.pop(context, a.enTexte),
            ),
            ListTile(
              key: const Key('partage-lien'),
              leading: const Icon(Icons.add_link),
              title: const Text('Avec le lien My Tiny Mess'),
              subtitle: const Text(
                'La personne l\'ajoute dans son application d\'un geste',
              ),
              onTap: () => Navigator.pop(context, textePartage(a)),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

/// Copie le texte, puis le dit.
Future<void> copierTexte(BuildContext context, String texte) async {
  var copie = true;
  try {
    await Clipboard.setData(ClipboardData(text: texte));
  } catch (_) {
    copie = false;
  }
  if (context.mounted) {
    await informer(
      context,
      copie
          ? 'Fiche copiée : collez-la dans un message pour la partager.'
          : 'La copie n\'a pas fonctionné sur cet appareil.',
    );
  }
}

/// Partage une adresse avec le menu de l'appareil (texte ou lien, au
/// choix) ; sans menu de partage, la fiche est copiée.
Future<void> partagerAdresse(
  BuildContext context,
  Adresse a,
  Partager partager,
) async {
  final texte = await choisirTextePartage(context, a);
  if (texte == null || !context.mounted) {
    return;
  }
  if (!await partager(texte, a.nom) && context.mounted) {
    await copierTexte(context, texte);
  }
}

/// Copie une adresse (texte ou lien, au choix).
Future<void> copierAdresse(BuildContext context, Adresse a) async {
  final texte = await choisirTextePartage(context, a);
  if (texte != null && context.mounted) {
    await copierTexte(context, texte);
  }
}
