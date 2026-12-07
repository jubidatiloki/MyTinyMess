import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../models/aliment.dart';
import '../../models/lieu.dart';
import '../../models/unite.dart';
import '../../state/categories_controller.dart';
import '../../state/frigo_controller.dart';
import '../../state/lieux_controller.dart';
import '../../widgets/communs.dart';
import '../../widgets/icones_aliments.dart';
import '../../widgets/lieux.dart';
import '../../widgets/page.dart';
import 'quantite.dart';

/// Ajout (aliment == null) ou modification d'un aliment du frigo.
class FormulaireAlimentScreen extends StatefulWidget {
  const FormulaireAlimentScreen({
    super.key,
    required this.controller,
    required this.lieux,
    this.aliment,
    this.modele,
    this.lieuParDefaut,
  });

  final FrigoController controller;
  final LieuxController lieux;
  final Aliment? aliment;

  /// Nouvel aliment pré-rempli (produit scanné).
  final Aliment? modele;

  /// Emplacement proposé pour un nouvel aliment (filtre de la liste).
  final String? lieuParDefaut;

  @override
  State<FormulaireAlimentScreen> createState() =>
      _FormulaireAlimentScreenState();
}

class _FormulaireAlimentScreenState extends State<FormulaireAlimentScreen> {
  final _form = GlobalKey<FormState>();
  late final Aliment? _a = widget.aliment;

  /// Valeurs de départ : l'aliment modifié, ou le produit scanné.
  late final Aliment? _m = widget.aliment ?? widget.modele;
  late final _nom = TextEditingController(text: _m?.nom);
  late String? _categorie = _m?.categorie != null || _a != null
      ? _m?.categorie
      : _seule(widget.controller.categories?.elements.map((c) => c.nom));
  late int? _niveau = _a?.niveau;
  late final _quantite = TextEditingController(text: '${_a?.quantite ?? 1}');
  late final _variante = TextEditingController(text: _m?.variante);
  late final _unite = TextEditingController(text: _m?.unite);
  late final _contenance = TextEditingController(text: _m?.contenance);
  late final _notes = TextEditingController(text: _m?.notes);
  late DateTime? _peremption = _a?.datePeremption;
  late String? _lieu = _a != null
      ? _a.lieuId
      : widget.lieuParDefaut ?? widget.lieux.seulLieu(TypeLieu.frigo);

  /// Le seul choix possible, sinon null.
  static String? _seule(Iterable<String>? choix) =>
      choix != null && choix.length == 1 ? choix.single : null;

  bool get _modification => _a != null;

  @override
  void dispose() {
    for (final c in [_nom, _variante, _quantite, _unite, _contenance, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _choisirDate() async {
    final aujourdhui = widget.controller.aujourdhui;
    final choisie = await showDatePicker(
      context: context,
      initialDate: _peremption ?? aujourdhui,
      firstDate: DateTime(aujourdhui.year - 2),
      lastDate: DateTime(aujourdhui.year + 10),
      helpText: 'Date de péremption',
    );
    if (choisie != null) {
      setState(() => _peremption = choisie);
    }
  }

  Future<void> _enregistrer() async {
    if (!_form.currentState!.validate()) {
      return;
    }
    await widget.controller.enregistrer(
      Aliment(
        id: _a?.id ?? const Uuid().v4(),
        nom: _nom.text.trim(),
        categorie: _categorie,
        quantite: entierOuNull(_quantite.text) ?? 1,
        unite: lireUnite(_unite.text),
        niveau: _niveau,
        contenance: texteOuNull(_contenance.text),
        datePeremption: _peremption,
        dateAjout: _a?.dateAjout ?? widget.controller.aujourdhui,
        lieuId: _lieu,
        notes: _notes.text.trim(),
        variante: texteOuNull(_variante.text),
        codeBarres: _m?.codeBarres,
      ),
    );
    if (mounted) {
      Navigator.pop(context);
    }
  }

  Future<void> _supprimer() async {
    if (!await confirmer(context, 'Supprimer « ${_a!.nom} » du frigo ?')) {
      return;
    }
    await widget.controller.supprimer(_a.id);
    if (mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    const espace = SizedBox(height: 18);
    const ecart = SizedBox(width: 12);
    final date = _peremption;
    return Scaffold(
      appBar: AppBar(
        title: Text(_modification ? 'Modifier l\'aliment' : 'Nouvel aliment'),
        actions: [
          if (_modification)
            IconButton(
              tooltip: 'Supprimer',
              icon: const Icon(Icons.delete_outline),
              onPressed: _supprimer,
            ),
        ],
      ),
      bottomNavigationBar: BarreEnregistrer(
        libelle: 'Enregistrer l\'aliment',
        onPressed: _enregistrer,
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: margesCentrees(context),
          children: [
            TextFormField(
              key: const Key('champ-nom-aliment'),
              controller: _nom,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Nom *'),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Le nom est obligatoire'
                  : null,
              onChanged: (_) => setState(() {}),
            ),
            espace,
            TextFormField(
              key: const Key('champ-variante'),
              controller: _variante,
              decoration: InputDecoration(
                labelText: 'Variante',
                hintText: 'grenailles, demi-sel, bio…',
                suffixIcon: widget.controller.variantesDe(_nom.text).isEmpty
                    ? null
                    : PopupMenuButton<String>(
                        key: const Key('choix-variante'),
                        tooltip: 'Variantes déjà saisies',
                        icon: const Icon(Icons.arrow_drop_down),
                        onSelected: (v) => _variante.text = v,
                        itemBuilder: (_) => [
                          for (final v in widget.controller.variantesDe(
                            _nom.text,
                          ))
                            PopupMenuItem(value: v, child: Text(v)),
                        ],
                      ),
              ),
            ),
            espace,
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    key: const Key('champ-quantite-aliment'),
                    controller: _quantite,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Quantité'),
                    validator: (v) {
                      final n = entierOuNull(v ?? '');
                      return (n == null || n < 0)
                          ? 'Nombre positif attendu'
                          : null;
                    },
                  ),
                ),
                ecart,
                Expanded(
                  child: TextFormField(
                    key: const Key('champ-unite'),
                    controller: _unite,
                    decoration: InputDecoration(
                      labelText: 'Unité',
                      hintText: 'tranche…',
                      suffixIcon: PopupMenuButton<String>(
                        key: const Key('choix-unite'),
                        tooltip: 'Choisir une unité',
                        icon: const Icon(Icons.arrow_drop_down),
                        constraints: const BoxConstraints(maxHeight: 360),
                        onSelected: (u) => _unite.text = u,
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                            value: '',
                            child: Text('Sans unité'),
                          ),
                          for (final u in widget.controller.unites)
                            PopupMenuItem(value: u, child: Text(u)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            CurseurNiveau(
              niveau: _niveau,
              onChanged: (v) => setState(() => _niveau = v),
            ),
            espace,
            TextFormField(
              key: const Key('champ-contenance'),
              controller: _contenance,
              decoration: const InputDecoration(
                labelText: 'Contenance',
                hintText: '500 g, 1 L…',
              ),
            ),
            espace,
            InputDecorator(
              decoration: InputDecoration(
                labelText: 'Date de péremption',
                prefixIcon: const Icon(Icons.event_outlined),
                suffixIcon: date == null
                    ? null
                    : IconButton(
                        tooltip: 'Enlever la date',
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() => _peremption = null),
                      ),
              ),
              child: InkWell(
                key: const Key('champ-peremption'),
                onTap: _choisirDate,
                child: Text(
                  date == null ? 'Choisir une date' : formaterDate(date),
                ),
              ),
            ),
            espace,
            DropdownButtonFormField<String?>(
              key: const Key('champ-categorie'),
              initialValue: widget.controller.categories
                  ?.parNom(_categorie)
                  ?.nom,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Catégorie'),
              items: [
                const DropdownMenuItem(
                  value: null,
                  child: Text('Sans catégorie'),
                ),
                for (final c
                    in widget.controller.categories?.elements ??
                        const <CategorieAliment>[])
                  DropdownMenuItem(
                    value: c.nom,
                    child: Row(
                      children: [
                        Icon(
                          styleCategorie(c.nom).icone,
                          size: 20,
                          color: styleCategorie(c.nom).couleur,
                        ),
                        const SizedBox(width: 10),
                        Flexible(child: TexteAjuste(c.nom)),
                      ],
                    ),
                  ),
              ],
              onChanged: (c) => setState(() => _categorie = c),
            ),
            espace,
            ChampLieu(
              key: const Key('champ-lieu'),
              type: TypeLieu.frigo,
              lieux: widget.lieux,
              valeur: _lieu,
              libelle: 'Rangé où ?',
              onChanged: (v) => setState(() => _lieu = v),
            ),
            espace,
            TextFormField(
              controller: _notes,
              minLines: 2,
              maxLines: 6,
              decoration: const InputDecoration(
                labelText: 'Notes',
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
