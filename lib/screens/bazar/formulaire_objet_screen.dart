import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../models/lieu.dart';
import '../../models/objet.dart';
import '../../state/bazar_controller.dart';
import '../../state/lieux_controller.dart';
import '../../widgets/communs.dart';
import '../../widgets/lieux.dart';
import '../../widgets/page.dart';
import 'liste_objets_screen.dart';

/// Ajout (objet == null) ou modification d'un objet du bazar.
class FormulaireObjetScreen extends StatefulWidget {
  const FormulaireObjetScreen({
    super.key,
    required this.controller,
    required this.lieux,
    this.objet,
    this.lieuParDefaut,
    this.categorieParDefaut,
  });

  final BazarController controller;
  final LieuxController lieux;
  final Objet? objet;

  /// Proposés pour un nouvel objet (filtres de la liste).
  final String? lieuParDefaut;
  final CategorieObjet? categorieParDefaut;

  @override
  State<FormulaireObjetScreen> createState() => _FormulaireObjetScreenState();
}

class _FormulaireObjetScreenState extends State<FormulaireObjetScreen> {
  final _form = GlobalKey<FormState>();
  late final Objet? _o = widget.objet;
  late final _nom = TextEditingController(text: _o?.nom);
  late final _quantite = TextEditingController(text: '${_o?.quantite ?? 1}');
  late final _pretA = TextEditingController(text: _o?.pretA);
  late final _notes = TextEditingController(text: _o?.notes);
  late CategorieObjet _categorie =
      _o?.categorie ?? widget.categorieParDefaut ?? CategorieObjet.autre;
  late String? _lieu = _o != null
      ? _o.lieuId
      : widget.lieuParDefaut ?? widget.lieux.seulLieu(TypeLieu.bazar);
  late DateTime? _achat = _o?.dateAchat;
  late DateTime? _garantie = _o?.finGarantie;

  bool get _modification => _o != null;

  @override
  void dispose() {
    for (final c in [_nom, _quantite, _pretA, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _enregistrer() async {
    if (!_form.currentState!.validate()) {
      return;
    }
    final pretA = texteOuNull(_pretA.text);
    final objet = Objet(
      id: _o?.id ?? const Uuid().v4(),
      nom: _nom.text.trim(),
      categorie: _categorie,
      lieuId: _lieu,
      quantite: entierOuNull(_quantite.text) ?? 1,
      dateAchat: _achat,
      finGarantie: _garantie,
      pretA: pretA,
      // Date du prêt gardée tant qu'il est prêté à la même personne.
      datePret: pretA == null
          ? null
          : (pretA == _o?.pretA ? _o?.datePret : null) ?? DateTime.now(),
      notes: _notes.text.trim(),
    );
    await widget.controller.enregistrer(objet);
    if (mounted) {
      Navigator.pop(context);
    }
  }

  Future<void> _supprimer() async {
    if (!await confirmer(context, 'Supprimer « ${_o!.nom} » du bazar ?')) {
      return;
    }
    await widget.controller.supprimer(_o.id);
    if (mounted) {
      Navigator.pop(context);
    }
  }

  Future<DateTime?> _choisirDate(DateTime? actuelle, DateTime proposee) {
    final maintenant = DateTime.now();
    return showDatePicker(
      context: context,
      initialDate: actuelle ?? proposee,
      firstDate: DateTime(maintenant.year - 40),
      lastDate: DateTime(maintenant.year + 15),
    );
  }

  /// Bouton « date » avec une croix pour l'effacer.
  Widget _champDate({
    required Key key,
    required String vide,
    required String Function(DateTime) libelle,
    required DateTime? valeur,
    required DateTime proposee,
    required ValueChanged<DateTime?> onChanged,
  }) => Row(
    children: [
      Expanded(
        child: OutlinedButton.icon(
          key: key,
          icon: const Icon(Icons.event_outlined),
          label: Text(valeur == null ? vide : libelle(valeur)),
          onPressed: () async {
            final d = await _choisirDate(valeur, proposee);
            if (d != null) {
              onChanged(d);
            }
          },
        ),
      ),
      if (valeur != null)
        IconButton(
          tooltip: 'Effacer la date',
          icon: const Icon(Icons.close),
          onPressed: () => onChanged(null),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    const espace = SizedBox(height: 18);
    final titres = Theme.of(context).textTheme.titleSmall;
    final aujourdhui = DateTime.now();
    final achat = _achat;
    return Scaffold(
      appBar: AppBar(
        title: Text(_modification ? 'Modifier l\'objet' : 'Nouvel objet'),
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
        libelle: 'Enregistrer l\'objet',
        onPressed: _enregistrer,
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: margesCentrees(context),
          children: [
            TextFormField(
              key: const Key('champ-objet-nom'),
              controller: _nom,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Nom *'),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Le nom est obligatoire'
                  : null,
            ),
            espace,
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<CategorieObjet>(
                    key: const Key('champ-objet-categorie'),
                    isExpanded: true,
                    initialValue: _categorie,
                    decoration: const InputDecoration(labelText: 'Catégorie'),
                    items: [
                      for (final c in CategorieObjet.values)
                        DropdownMenuItem(
                          value: c,
                          child: Row(
                            children: [
                              Icon(iconeCategorieObjet(c), size: 18),
                              const SizedBox(width: 8),
                              Flexible(child: TexteAjuste(c.libelle)),
                            ],
                          ),
                        ),
                    ],
                    onChanged: (c) =>
                        setState(() => _categorie = c ?? CategorieObjet.autre),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    key: const Key('champ-objet-quantite'),
                    controller: _quantite,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Nombre'),
                    validator: (v) {
                      final n = entierOuNull(v ?? '');
                      return (n == null || n < 1) ? '1 ou plus' : null;
                    },
                  ),
                ),
              ],
            ),
            espace,
            ChampLieu(
              key: const Key('champ-objet-lieu'),
              type: TypeLieu.bazar,
              lieux: widget.lieux,
              valeur: _lieu,
              libelle: 'Rangé où ?',
              onChanged: (v) => setState(() => _lieu = v),
            ),
            const SizedBox(height: 24),
            Text('Achat et garantie', style: titres),
            const SizedBox(height: 8),
            _champDate(
              key: const Key('champ-objet-achat'),
              vide: 'Date d\'achat',
              libelle: (d) => 'Acheté le ${formaterDate(d)}',
              valeur: _achat,
              proposee: aujourdhui,
              onChanged: (d) => setState(() => _achat = d),
            ),
            const SizedBox(height: 8),
            _champDate(
              key: const Key('champ-objet-garantie'),
              vide: 'Fin de la garantie',
              libelle: (d) => 'Garanti jusqu\'au ${formaterDate(d)}',
              valeur: _garantie,
              proposee: DateTime(
                (achat ?? aujourdhui).year + 2,
                (achat ?? aujourdhui).month,
                (achat ?? aujourdhui).day,
              ),
              onChanged: (d) => setState(() => _garantie = d),
            ),
            if (achat != null && _garantie == null)
              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (final ans in const [1, 2, 3])
                      ActionChip(
                        key: Key('garantie-$ans-ans'),
                        label: Text('$ans an${ans > 1 ? 's' : ''}'),
                        onPressed: () => setState(
                          () => _garantie = DateTime(
                            achat.year + ans,
                            achat.month,
                            achat.day,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 24),
            Text('Prêt', style: titres),
            const SizedBox(height: 8),
            TextFormField(
              key: const Key('champ-objet-pret'),
              controller: _pretA,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: 'Prêté à',
                hintText: 'Vide = à la maison',
                prefixIcon: const Icon(Icons.handshake_outlined),
                helperText: _o?.datePret != null && _o?.pretA != null
                    ? 'Depuis le ${formaterDate(_o!.datePret!)}'
                    : null,
              ),
            ),
            espace,
            TextFormField(
              controller: _notes,
              minLines: 3,
              maxLines: 10,
              decoration: const InputDecoration(
                labelText: 'Notes (marque, modèle, n° de série…)',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
