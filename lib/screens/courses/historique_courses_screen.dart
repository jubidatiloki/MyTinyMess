import 'package:flutter/material.dart';

import '../../models/courses_faites.dart';
import '../../state/cuisine.dart';
import '../../widgets/communs.dart';
import '../../widgets/page.dart';
import '../bazar/formulaire_objet_screen.dart';
import '../frigo/formulaire_aliment_screen.dart';

/// Les deux dernières courses : ce qui a été ajouté, et où.
class HistoriqueCoursesScreen extends StatelessWidget {
  const HistoriqueCoursesScreen({super.key, required this.cuisine});

  final Cuisine cuisine;

  /// Emplacement actuel, ou celui du rangement si la fiche n'existe plus.
  String _ou(AchatRange a) {
    final String? lieu;
    if (a.objet) {
      final o = cuisine.bazar?.parId(a.elementId);
      lieu = o == null ? a.lieu : cuisine.bazar!.emplacementDe(o);
    } else {
      final al = cuisine.frigo.parId(a.elementId);
      lieu = al == null ? a.lieu : cuisine.frigo.emplacementDe(al);
    }
    return '${a.objet ? 'Mon bazar' : 'Mon frigo'} · '
        '${lieu ?? 'emplacement non précisé'}';
  }

  /// Fiche de l'aliment ou de l'objet (null s'il a été supprimé).
  Widget? _fiche(AchatRange a) {
    if (a.objet) {
      final bazar = cuisine.bazar;
      final o = bazar?.parId(a.elementId);
      final lieux = bazar?.lieux;
      return o == null || lieux == null
          ? null
          : FormulaireObjetScreen(controller: bazar!, lieux: lieux, objet: o);
    }
    final al = cuisine.frigo.parId(a.elementId);
    final lieux = cuisine.frigo.lieux;
    return al == null || lieux == null
        ? null
        : FormulaireAlimentScreen(
            controller: cuisine.frigo,
            lieux: lieux,
            aliment: al,
          );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Dernières courses')),
    body: ListenableBuilder(
      listenable: Listenable.merge([
        cuisine.tout,
        ?cuisine.frigo.lieux,
        ?cuisine.bazar?.lieux,
      ]),
      builder: (context, _) {
        final courses = cuisine.historique?.dernieres ?? const [];
        if (courses.isEmpty) {
          return const ListeVide(
            icone: Icons.history,
            message:
                'Rien pour l\'instant.\nCochez vos achats dans la liste, puis '
                'touchez « Ranger les achats » : vous retrouverez ici ce qui '
                'a été ajouté, et où.',
          );
        }
        return ListView(
          padding: margesCentrees(context),
          children: [
            for (final c in courses) ...[
              TitreSection(
                'Courses du ${jourEnLettres(c.date)} · '
                '${c.achats.length} article${c.achats.length > 1 ? 's' : ''}',
              ),
              CarteGroupe(
                key: Key('courses-${c.id}'),
                enfants: [for (final a in c.achats) _ligne(context, a)],
              ),
            ],
          ],
        );
      },
    ),
  );

  Widget _ligne(BuildContext context, AchatRange a) {
    final fiche = _fiche(a);
    return ListTile(
      leading: IconeCarree(
        a.objet ? Icons.inventory_2_outlined : Icons.kitchen_outlined,
        couleur: a.objet ? const Color(0xFFE5A23A) : const Color(0xFF5BB8E8),
      ),
      title: Text([a.nom, ?a.quantite].join(' · ')),
      subtitle: Text(
        '${_ou(a)}\n'
        '${a.nouveau ? 'Nouvelle fiche' : 'Ajouté à ce qu\'il y avait déjà'}'
        '${fiche == null ? ' · supprimé depuis' : ''}',
      ),
      trailing: fiche == null ? null : const Icon(Icons.chevron_right),
      onTap: fiche == null
          ? null
          : () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => fiche),
            ),
    );
  }
}
