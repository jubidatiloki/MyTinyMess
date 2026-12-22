import 'package:flutter/material.dart';

import '../../models/pense_bete.dart';
import '../../state/pense_betes_controller.dart';
import '../../theme.dart';
import '../../widgets/communs.dart';
import '../../widgets/page.dart';

/// Un pense-bête ouvert. Tout s'enregistre tout seul : les cases tout de
/// suite, le titre et le texte dès qu'on quitte le champ ou l'écran.
class PenseBeteScreen extends StatefulWidget {
  const PenseBeteScreen({
    super.key,
    required this.controller,
    required this.penseBete,
  });

  final PenseBetesController controller;

  /// Celui à ouvrir (enregistré seulement s'il n'est pas vide).
  final PenseBete penseBete;

  static Future<void> ouvrir(
    BuildContext context,
    PenseBetesController controller,
    PenseBete p,
  ) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => PenseBeteScreen(controller: controller, penseBete: p),
    ),
  );

  @override
  State<PenseBeteScreen> createState() => _PenseBeteScreenState();
}

class _PenseBeteScreenState extends State<PenseBeteScreen> {
  late PenseBete _base = widget.penseBete;
  late final _titre = TextEditingController(text: _base.titre);
  late final _texte = TextEditingController(text: _base.texte);
  final _nouvelle = TextEditingController();

  /// Derniers textes enregistrés : on n'écrit que ce qui a été changé ici.
  late String _titreConnu = _base.titre;
  late String _texteConnu = _base.texte;

  /// Déjà dans la liste (sinon : pas encore enregistré, ou supprimé).
  late bool _existe = _c.parId(_id) != null;
  late final AppLifecycleListener _cycle;

  PenseBetesController get _c => widget.controller;
  String get _id => widget.penseBete.id;

  @override
  void initState() {
    super.initState();
    // Appli mise de côté : rien ne doit être perdu.
    _cycle = AppLifecycleListener(onInactive: _sauver);
  }

  @override
  void dispose() {
    _cycle.dispose();
    _titre.dispose();
    _texte.dispose();
    _nouvelle.dispose();
    super.dispose();
  }

  Future<void> _sauver() async {
    final titre = _titre.text.trim();
    final texte = _texte.text;
    if (!_existe) {
      final p = _base.avec(titre: titre, texte: texte);
      if (!p.estVide) {
        await _creer(p);
      }
      return;
    }
    final titreChange = titre != _titreConnu;
    final texteChange = texte != _texteConnu;
    if (titreChange || texteChange) {
      _titreConnu = titre;
      _texteConnu = texte;
      await _c.modifier(
        _id,
        (p) => p.avec(
          titre: titreChange ? titre : null,
          texte: texteChange ? texte : null,
        ),
      );
    }
  }

  Future<void> _creer(PenseBete p) async {
    _existe = true;
    _titreConnu = p.titre;
    _texteConnu = p.texte;
    await _c.enregistrer(p);
  }

  Future<void> _ajouterLigne() async {
    final t = _nouvelle.text.trim();
    if (t.isEmpty) {
      return;
    }
    _nouvelle.clear();
    if (!_existe) {
      await _creer(_base.avec(titre: _titre.text.trim()));
    }
    await _c.ajouterLigne(_id, t);
  }

  Future<void> _epingler(PenseBete p) async {
    if (_existe) {
      await _c.epingler(_id, !p.epingle);
    } else {
      setState(() => _base = _base.avec(epingle: !_base.epingle));
    }
  }

  Future<void> _supprimer(PenseBete p) async {
    if (!await confirmer(context, 'Supprimer « ${p.nom} » ?')) {
      return;
    }
    // Vidé d'abord : l'enregistrement à la fermeture ne le recrée pas.
    _titre.text = _titreConnu;
    _texte.text = _texteConnu;
    await _c.supprimer(_id);
    if (mounted) {
      Navigator.pop(context);
    }
  }

  Future<void> _renommer(LignePenseBete l) async {
    final t = await showDialog<String>(
      context: context,
      builder: (_) => _DialogueLigne(texte: l.texte),
    );
    if (t != null && t.trim().isNotEmpty) {
      await _c.renommerLigne(_id, l.id, t);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    onPopInvokedWithResult: (parti, _) {
      if (parti) {
        _sauver();
      }
    },
    child: ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final p = _c.parId(_id) ?? _base;
        final restants = p.lignes.where((l) => !l.fait).toList();
        final faits = p.lignes.where((l) => l.fait).toList();
        return Scaffold(
          appBar: AppBar(
            title: Text(p.type.libelle),
            actions: [
              // À gauche : l'épingle ne bouge pas quand la corbeille apparaît.
              if (_existe)
                IconButton(
                  tooltip: 'Supprimer',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _supprimer(p),
                ),
              IconButton(
                key: const Key('epingler'),
                tooltip: p.epingle
                    ? 'Ne plus épingler'
                    : 'Épingler (vue d\'ensemble)',
                icon: Icon(
                  p.epingle ? Icons.push_pin : Icons.push_pin_outlined,
                  color: p.epingle ? vertOdv : null,
                ),
                onPressed: () => _epingler(p),
              ),
            ],
          ),
          body: Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onFocusChange: (dedans) {
              if (!dedans) {
                _sauver();
              }
            },
            child: ListView(
              padding: margesCentrees(context),
              children: [
                TextField(
                  key: const Key('pense-titre'),
                  controller: _titre,
                  textCapitalization: TextCapitalization.sentences,
                  style: Theme.of(context).textTheme.titleLarge,
                  decoration: InputDecoration(
                    hintText: switch (p.type) {
                      TypePenseBete.note => 'Titre',
                      TypePenseBete.aFaire => 'Titre (Maison, travail…)',
                      TypePenseBete.aPreparer => 'Titre (Valise, Noël…)',
                    },
                  ),
                ),
                const SizedBox(height: 12),
                if (!p.type.estListe)
                  TextField(
                    key: const Key('pense-texte'),
                    controller: _texte,
                    minLines: 10,
                    maxLines: null,
                    keyboardType: TextInputType.multiline,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(hintText: 'Votre note…'),
                  )
                else ...[
                  TextField(
                    key: const Key('pense-nouvelle-ligne'),
                    controller: _nouvelle,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.done,
                    // Le clavier reste ouvert pour la ligne suivante.
                    onEditingComplete: _ajouterLigne,
                    decoration: InputDecoration(
                      hintText: p.type == TypePenseBete.aPreparer
                          ? 'Ajouter (chargeur, passeport…)'
                          : 'Ajouter une tâche',
                      prefixIcon: const Icon(Icons.add_task),
                      suffixIcon: IconButton(
                        key: const Key('pense-ajouter-ligne'),
                        tooltip: 'Ajouter à la liste',
                        icon: const Icon(Icons.add),
                        onPressed: _ajouterLigne,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (restants.isNotEmpty)
                    CarteGroupe(
                      enfants: [for (final l in restants) _ligne(context, l)],
                    ),
                  if (faits.isNotEmpty) ...[
                    Row(
                      children: [
                        Expanded(child: TitreSection(p.resume)),
                        TextButton.icon(
                          key: const Key('tout-decocher'),
                          icon: const Icon(Icons.restart_alt),
                          label: const Text('Tout décocher'),
                          onPressed: () => _c.toutDecocher(_id),
                        ),
                      ],
                    ),
                    CarteGroupe(
                      enfants: [for (final l in faits) _ligne(context, l)],
                    ),
                  ],
                ],
              ],
            ),
          ),
        );
      },
    ),
  );

  /// Toucher : cocher ; crayon : corriger le texte.
  Widget _ligne(BuildContext context, LignePenseBete l) => ListTile(
    key: Key('ligne-${l.id}'),
    contentPadding: const EdgeInsets.only(left: 4, right: 4),
    horizontalTitleGap: 4,
    leading: Checkbox(
      value: l.fait,
      activeColor: vertOdv,
      onChanged: (_) => _c.basculerLigne(_id, l.id),
    ),
    title: Text(
      l.texte,
      style: l.fait
          ? TextStyle(
              decoration: TextDecoration.lineThrough,
              color: PaletteOdv.de(context).texteSecondaire,
            )
          : null,
    ),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Modifier',
          icon: const Icon(Icons.edit_outlined, size: 20),
          onPressed: () => _renommer(l),
        ),
        IconButton(
          tooltip: 'Retirer',
          icon: const Icon(Icons.close, size: 20),
          onPressed: () => _c.supprimerLigne(_id, l.id),
        ),
      ],
    ),
    onTap: () => _c.basculerLigne(_id, l.id),
  );
}

class _DialogueLigne extends StatefulWidget {
  const _DialogueLigne({required this.texte});

  final String texte;

  @override
  State<_DialogueLigne> createState() => _DialogueLigneState();
}

class _DialogueLigneState extends State<_DialogueLigne> {
  late final _champ = TextEditingController(text: widget.texte);

  @override
  void dispose() {
    _champ.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    content: TextField(
      key: const Key('pense-renommer'),
      controller: _champ,
      autofocus: true,
      textCapitalization: TextCapitalization.sentences,
      onSubmitted: (t) => Navigator.pop(context, t),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(
        key: const Key('valider-ligne'),
        onPressed: () => Navigator.pop(context, _champ.text),
        child: const Text('Enregistrer'),
      ),
    ],
  );
}
