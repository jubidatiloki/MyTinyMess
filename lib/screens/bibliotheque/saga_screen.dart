import 'package:flutter/material.dart';

import '../../data/recherche_isbn.dart';
import '../../models/livre.dart';
import '../../state/bibliotheque_controller.dart';
import '../../state/collection_controller.dart';
import '../../widgets/communs.dart';
import '../../widgets/page.dart';

/// Nom d'une saga et numéro de tome de chacun de ses livres.
class SagaScreen extends StatefulWidget {
  const SagaScreen({super.key, required this.controller, required this.livres});

  final BibliothequeController controller;

  /// Livres à mettre (ou déjà) dans la saga.
  final List<Livre> livres;

  @override
  State<SagaScreen> createState() => _SagaScreenState();
}

class _SagaScreenState extends State<SagaScreen> {
  final _form = GlobalKey<FormState>();
  late final _nom = TextEditingController(text: nomDeSaga(widget.livres));
  final _focusNom = FocusNode();
  late final _livres = [...widget.livres]..sort(comparerTomes);
  late final _tomes = {
    for (final l in _livres)
      l.id: TextEditingController(text: l.numeroTome?.toString()),
  };
  final _retires = <Livre>[];

  @override
  void dispose() {
    _nom.dispose();
    _focusNom.dispose();
    for (final c in _tomes.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _enregistrer() async {
    if (!_form.currentState!.validate()) {
      return;
    }
    final nom = _nom.text.trim();
    // Fiche relue : elle a pu changer entre-temps (foyer partagé).
    for (final l in _livres) {
      final actuel = widget.controller.parId(l.id);
      if (actuel != null) {
        await widget.controller.enregistrer(
          actuel.avecSaga(nom, entierOuNull(_tomes[l.id]!.text)),
        );
      }
    }
    for (final l in _retires) {
      final actuel = widget.controller.parId(l.id);
      if (actuel != null) {
        await widget.controller.enregistrer(actuel.avecSaga(null, null));
      }
    }
    if (mounted) {
      Navigator.pop(context, nom);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Saga')),
    bottomNavigationBar: BarreEnregistrer(
      libelle: 'Enregistrer la saga',
      onPressed: _enregistrer,
    ),
    body: Form(
      key: _form,
      child: ListView(
        padding: margesCentrees(context),
        children: [
          Autocomplete<String>(
            textEditingController: _nom,
            focusNode: _focusNom,
            optionsBuilder: (v) {
              final t = normaliser(v.text.trim());
              return t.isEmpty
                  ? const <String>[]
                  : widget.controller.series.where(
                      (s) => normaliser(s).contains(t) && s != v.text,
                    );
            },
            fieldViewBuilder: (context, controleur, focus, _) => TextFormField(
              key: const Key('champ-nom-saga'),
              controller: controleur,
              focusNode: focus,
              decoration: const InputDecoration(
                labelText: 'Nom de la saga *',
                hintText: 'Harry Potter, Astérix…',
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Le nom est obligatoire'
                  : null,
            ),
          ),
          const TitreSection('Numéro de tome de chaque livre'),
          for (final l in _livres)
            Padding(
              key: ValueKey(l.id),
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                children: [
                  SizedBox(
                    width: 84,
                    child: TextFormField(
                      key: Key('tome-${l.id}'),
                      controller: _tomes[l.id],
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Tome',
                        isDense: true,
                      ),
                      validator: (v) =>
                          (v != null &&
                              v.trim().isNotEmpty &&
                              entierOuNull(v) == null)
                          ? 'Nombre'
                          : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(l.titre)),
                  // « Naruto, tome 3 » : le titre seul le remet dans la saga.
                  if (_livres.length > 1 &&
                      l.saga != null &&
                      l.avecSaga(null, null).saga == null)
                    IconButton(
                      key: Key('retirer-${l.id}'),
                      tooltip: 'Retirer de la saga',
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() {
                        _livres.remove(l);
                        _retires.add(l);
                      }),
                    ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

/// Cherche en ligne, par leur ISBN, la saga des [livres] qui n'en ont pas.
/// Se ferme avec le nombre de livres complétés.
class RechercheSagasDialog extends StatefulWidget {
  const RechercheSagasDialog({
    super.key,
    required this.controller,
    required this.recherche,
    required this.livres,
  });

  final BibliothequeController controller;
  final RechercheIsbn recherche;
  final List<Livre> livres;

  @override
  State<RechercheSagasDialog> createState() => _RechercheSagasDialogState();
}

class _RechercheSagasDialogState extends State<RechercheSagasDialog> {
  int _faits = 0;
  int _trouves = 0;
  int _echecs = 0;
  bool _arret = false;

  @override
  void initState() {
    super.initState();
    _chercher();
  }

  @override
  void dispose() {
    _arret = true;
    super.dispose();
  }

  Future<void> _chercher() async {
    var suite = 0; // échecs de suite : plus de connexion
    for (final l in widget.livres) {
      try {
        final infos = await widget.recherche.chercher(l.isbn!);
        suite = 0;
        final serie = infos?.serie?.trim() ?? '';
        final actuel = widget.controller.parId(l.id);
        if (_arret) {
          return;
        }
        if (serie.isNotEmpty && actuel != null && actuel.saga == null) {
          await widget.controller.enregistrer(
            actuel.avecSaga(serie, infos!.tome),
          );
          _trouves++;
        }
      } catch (_) {
        _echecs++;
        suite++;
      }
      if (_arret || !mounted) {
        return;
      }
      setState(() => _faits++);
      if (suite == 3) {
        break;
      }
    }
    _fermer();
  }

  void _fermer() {
    if (!_arret && mounted) {
      _arret = true;
      Navigator.pop(context, (trouves: _trouves, echecs: _echecs));
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: AlertDialog(
      title: const Text('Recherche des sagas'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('$_faits sur ${widget.livres.length} · $_trouves trouvés'),
          const SizedBox(height: 12),
          LinearProgressIndicator(value: _faits / widget.livres.length),
        ],
      ),
      actions: [TextButton(onPressed: _fermer, child: const Text('Arrêter'))],
    ),
  );
}
