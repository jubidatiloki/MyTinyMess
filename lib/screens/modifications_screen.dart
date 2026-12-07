import 'package:flutter/material.dart';

import '../data/depot_synchronise.dart';
import '../widgets/page.dart';

/// Nom de chaque liste synchronisée, pour « qui a modifié quoi ».
const nomsListes = {
  'livres': 'Livres',
  'bouteilles': 'Cave',
  'typesBouteille': 'Types de vin',
  'aliments': 'Frigo',
  'objets': 'Bazar',
  'categoriesAliment': 'Catégories du frigo',
  'recettes': 'Recettes',
  'suiviRecettes': 'Recettes (favoris)',
  'courses': 'Courses',
  'repas': 'Repas',
  'habituels': 'Produits habituels',
  'evenements': 'Agenda',
  'annuaire': 'Annuaire',
  'lieux': 'Emplacements',
};

/// Libellé d'un élément : son titre ou son nom.
String libelleElement(Map<String, dynamic> e) {
  for (final champ in const ['titre', 'nom']) {
    final v = e[champ];
    if (v is String && v.trim().isNotEmpty) {
      return v.trim();
    }
  }
  final date = DateTime.tryParse('${e['date'] ?? ''}');
  if (date != null) {
    return 'Élément du ${deuxChiffres(date.day)}/${deuxChiffres(date.month)}';
  }
  return 'Élément';
}

String deuxChiffres(int n) => n.toString().padLeft(2, '0');

/// « à l'instant », « il y a 5 min », « il y a 3 h », sinon la date.
String quandModifie(DateTime le, DateTime maintenant) {
  final ecart = maintenant.difference(le);
  if (ecart.inMinutes < 1) {
    return 'à l\'instant';
  }
  if (ecart.inMinutes < 60) {
    return 'il y a ${ecart.inMinutes} min';
  }
  if (ecart.inHours < 24) {
    return 'il y a ${ecart.inHours} h';
  }
  final l = le.toLocal();
  return 'le ${deuxChiffres(l.day)}/${deuxChiffres(l.month)} à '
      '${deuxChiffres(l.hour)}:${deuxChiffres(l.minute)}';
}

/// « Dernières modifications » : qui a ajouté ou modifié quoi en ligne.
class ModificationsScreen extends StatelessWidget {
  const ModificationsScreen({super.key, required this.depot, this.maintenant});

  final DepotSynchronise depot;
  final DateTime Function()? maintenant;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const TitreLong('Dernières modifications')),
    body: StreamBuilder<String>(
      stream: depot.changements,
      builder: (context, _) {
        final liste = depot.dernieresModifications();
        if (liste.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Aucune modification enregistrée pour l\'instant.',
                key: Key('aucune-modification'),
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        final now = (maintenant ?? DateTime.now)();
        return ListView(
          padding: margesCentrees(context),
          children: [
            for (final m in liste)
              Card(
                child: ListTile(
                  leading: CircleAvatar(
                    child: Text(m.par.isEmpty ? '?' : m.par.characters.first),
                  ),
                  title: Text(
                    libelleElement(m.element),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    '${nomsListes[m.cle] ?? m.cle} · ${m.par}, '
                    '${quandModifie(m.le, now)}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}
