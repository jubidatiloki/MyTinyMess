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
  'photosRecettes': 'Photos des recettes',
  'contraintesRecettes': 'Contraintes alimentaires',
  'courses': 'Courses',
  'repas': 'Repas',
  'habituels': 'Produits habituels',
  'evenements': 'Agenda',
  'annuaire': 'Annuaire',
  'lieux': 'Emplacements',
  'seancesCuisine': 'Batch cooking',
  'historiqueCourses': 'Dernières courses',
  'penseBetes': 'Pense-bêtes',
};

/// Libellé d'un élément : son titre ou son nom.
String libelleElement(Map<String, dynamic> e) {
  for (final champ in const ['titre', 'nom', 'libelle']) {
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

/// Nom lisible des champs les plus courants.
const nomsChamps = {
  'nom': 'nom',
  'titre': 'titre',
  'libelle': 'libellé',
  'quantite': 'quantité',
  'niveau': 'niveau',
  'unite': 'unité',
  'contenance': 'contenance',
  'variante': 'variante',
  'categorie': 'catégorie',
  'coche': 'coché',
  'fait': 'fait',
  'date': 'date',
  'heure': 'heure',
  'dateFin': 'dernier jour',
  'rappels': 'rappels',
  'image': 'photo',
  'datePeremption': 'péremption',
  'dateLu': 'date de lecture',
  'statut': 'statut',
  'note': 'note',
  'notes': 'notes',
  'avis': 'avis',
  'description': 'description',
  'lieuId': 'emplacement',
  'emplacement': 'emplacement',
  'auteur': 'auteur',
  'telephone': 'téléphone',
  'email': 'e-mail',
  'site': 'site',
  'favori': 'favori',
  'etiquettes': 'étiquettes',
  'mouvements': 'stock',
  'ingredients': 'ingrédients',
  'etapes': 'étapes',
  'pretA': 'prêté à',
  'recetteId': 'recette',
  'moment': 'moment',
  'millesime': 'millésime',
  'producteur': 'producteur',
  'accords': 'accords',
  'codeBarres': 'code-barres',
  'texte': 'texte',
  'lignes': 'liste',
  'epingle': 'épinglé',
  'objet': 'objet',
};

/// « dateLu » → « date lu » pour un champ sans nom connu.
String libelleChamp(String champ) =>
    nomsChamps[champ] ??
    champ
        .replaceAllMapped(RegExp('[A-Z]'), (m) => ' ${m[0]!.toLowerCase()}')
        .trim();

/// Valeur lisible : dates au format jj/mm/aaaa, oui / non, « — » si vide.
String valeurLisible(Object? v) {
  if (v == null || (v is String && v.trim().isEmpty)) {
    return '—';
  }
  if (v is bool) {
    return v ? 'oui' : 'non';
  }
  if (v is num) {
    return v == v.roundToDouble() ? '${v.toInt()}' : '$v';
  }
  if (v is String) {
    final d = RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(v)
        ? DateTime.tryParse(v)
        : null;
    if (d != null) {
      return '${deuxChiffres(d.day)}/${deuxChiffres(d.month)}/${d.year}';
    }
    return v;
  }
  return '…';
}

/// Ce qui a changé : « quantité : 2 → 3 · notes modifiées ». null pour un
/// ajout, ou si on ne sait pas.
String? detailModification(Modification m) {
  final avant = m.avant;
  if (avant == null || avant.isEmpty) {
    return null;
  }
  return [
    for (final MapEntry(key: k, value: ancien) in avant.entries)
      if (ancien == '…' || m.element[k] is Map || m.element[k] is List)
        '${libelleChamp(k)} modifié'
      else
        '${libelleChamp(k)} : ${valeurLisible(ancien)} → '
            '${valeurLisible(m.element[k])}',
  ].join(' · ');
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
                    [
                      '${nomsListes[m.cle] ?? m.cle} · '
                          '${m.ajout ? 'ajouté' : 'modifié'} par ${m.par}, '
                          '${quandModifie(m.le, now)}',
                      ?detailModification(m),
                    ].join('\n'),
                    maxLines: 4,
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
