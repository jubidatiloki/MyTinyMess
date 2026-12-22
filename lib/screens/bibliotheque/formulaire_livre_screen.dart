import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../data/recherche_isbn.dart';
import '../../models/isbn.dart';
import '../../models/lieu.dart';
import '../../models/genre.dart';
import '../../models/livre.dart';
import '../../state/bibliotheque_controller.dart';
import '../../state/collection_controller.dart';
import '../../state/lieux_controller.dart';
import '../../widgets/communs.dart';
import '../../widgets/lieux.dart';
import '../../widgets/page.dart';
import 'scanner_isbn_screen.dart';

/// Ajout (livre == null) ou modification d'un livre.
class FormulaireLivreScreen extends StatefulWidget {
  const FormulaireLivreScreen({
    super.key,
    required this.controller,
    required this.lieux,
    this.livre,
    this.lieuParDefaut,
    this.recherche,
    this.scanner,
    this.isbnInitial,
  });

  final BibliothequeController controller;
  final LieuxController lieux;
  final Livre? livre;

  /// Emplacement proposé pour un nouveau livre (filtre de la liste).
  final String? lieuParDefaut;

  /// Retrouve titre, auteur… à partir de l'ISBN (null = pas de recherche).
  final RechercheIsbn? recherche;

  /// Scanner de code-barres (null = pas d'appareil photo, ex. Windows).
  final ScannerIsbn? scanner;

  /// ISBN déjà scanné : le formulaire s'ouvre et lance la recherche.
  final String? isbnInitial;

  @override
  State<FormulaireLivreScreen> createState() => _FormulaireLivreScreenState();
}

class _FormulaireLivreScreenState extends State<FormulaireLivreScreen> {
  final _form = GlobalKey<FormState>();
  late final _titre = TextEditingController(text: widget.livre?.titre);
  late final _auteur = TextEditingController(text: widget.livre?.auteur);
  late final _annee = TextEditingController(
    text: widget.livre?.annee?.toString(),
  );
  late final _isbn = TextEditingController(
    text: widget.livre?.isbn ?? widget.isbnInitial,
  );

  /// Résultat de la dernière recherche par ISBN (affiché sous le champ).
  String? _messageIsbn;
  bool _messageIsbnAlerte = false;
  bool _rechercheEnCours = false;
  late String? _genre = widget.livre?.genre;
  late final _personne = TextEditingController(text: widget.livre?.personne);
  late final _notes = TextEditingController(text: widget.livre?.notes);
  late final _serie = TextEditingController(text: widget.livre?.serie);
  final _focusSerie = FocusNode();
  late final _tome = TextEditingController(
    text: widget.livre?.tome?.toString(),
  );
  late DateTime? _dateRetour = widget.livre?.dateRetour;
  late StatutLecture _statut = widget.livre?.statut ?? StatutLecture.aLire;
  late Possession _possession = widget.livre?.possession ?? Possession.possede;
  late int? _note = widget.livre?.note;
  late String? _lieu = widget.livre != null
      ? widget.livre!.lieuId
      : widget.lieuParDefaut ?? widget.lieux.seulLieu(TypeLieu.livres);

  bool get _modification => widget.livre != null;

  bool get _souhait => _statut == StatutLecture.souhait;

  @override
  void initState() {
    super.initState();
    if (widget.isbnInitial != null) {
      // Livre scanné : on cherche ses infos dès l'ouverture.
      WidgetsBinding.instance.addPostFrameCallback((_) => _rechercher());
    }
  }

  void _message(String texte, {bool alerte = false}) => setState(() {
    _messageIsbn = texte;
    _messageIsbnAlerte = alerte;
  });

  /// Même ISBN déjà dans la bibliothèque (autre livre que celui-ci) ?
  Livre? _doublon(String isbn) {
    for (final l in widget.controller.elements) {
      final autre = normaliserIsbn(l.isbn ?? '');
      if (l.id != widget.livre?.id &&
          autre != null &&
          versIsbn13(autre) == versIsbn13(isbn)) {
        return l;
      }
    }
    return null;
  }

  Future<void> _scanner() async {
    final lu = await widget.scanner!(context);
    if (lu == null || !mounted) {
      return;
    }
    _isbn.text = lu;
    await _rechercher();
  }

  /// Cherche le livre en ligne et remplit les champs encore vides.
  Future<void> _rechercher() async {
    final isbn = normaliserIsbn(_isbn.text);
    if (isbn == null) {
      _message('ISBN invalide : vérifiez les chiffres.', alerte: true);
      return;
    }
    _isbn.text = isbn;
    final doublon = _doublon(isbn);
    final recherche = widget.recherche;
    if (recherche == null) {
      if (doublon != null) {
        _message(
          'Déjà dans votre bibliothèque : « ${doublon.titre} »',
          alerte: true,
        );
      }
      return;
    }
    setState(() => _rechercheEnCours = true);
    try {
      final infos = await recherche.chercher(isbn);
      if (!mounted) {
        return;
      }
      if (infos == null) {
        _message('Livre introuvable en ligne : complétez à la main.');
      } else {
        void remplir(TextEditingController c, String? valeur) {
          if (c.text.trim().isEmpty && valeur != null && valeur.isNotEmpty) {
            c.text = valeur;
          }
        }

        remplir(_titre, infos.titre);
        remplir(_auteur, infos.auteur);
        remplir(_annee, infos.annee?.toString());
        // Série et tome ensemble : ne pas mélanger avec une saisie.
        if (_serie.text.trim().isEmpty && _tome.text.trim().isEmpty) {
          remplir(_serie, infos.serie);
          remplir(_tome, infos.tome?.toString());
        }
        // Genre trouvé en ligne (souvent en anglais) → genre de la liste.
        if (_genre == null) {
          setState(() => _genre = genreDepuis(infos.genre));
        }
        _message('Trouvé : « ${infos.titre} »');
      }
      if (doublon != null) {
        _message(
          'Déjà dans votre bibliothèque : « ${doublon.titre} »',
          alerte: true,
        );
      }
    } catch (_) {
      if (mounted) {
        _message(
          'Recherche impossible (pas de connexion ?). '
          'Complétez à la main.',
          alerte: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _rechercheEnCours = false);
      }
    }
  }

  @override
  void dispose() {
    for (final c in [
      _titre,
      _auteur,
      _annee,
      _isbn,
      _personne,
      _notes,
      _serie,
      _tome,
    ]) {
      c.dispose();
    }
    _focusSerie.dispose();
    super.dispose();
  }

  Future<void> _enregistrer() async {
    if (!_form.currentState!.validate()) {
      return;
    }
    final ancien = widget.livre;
    final souhait = _souhait;
    final possession = souhait ? Possession.possede : _possession;
    final chezMoi = possession == Possession.possede;
    // On garde la date du prêt si le prêt ne change pas.
    final memePret =
        ancien != null &&
        ancien.possession == possession &&
        ancien.personne == texteOuNull(_personne.text);
    final livre = Livre(
      id: ancien?.id ?? const Uuid().v4(),
      titre: _titre.text.trim(),
      auteur: _auteur.text.trim(),
      annee: entierOuNull(_annee.text),
      isbn: texteOuNull(_isbn.text),
      genre: _genre,
      statut: _statut,
      note: _note,
      notes: _notes.text.trim(),
      possession: possession,
      personne: chezMoi ? null : texteOuNull(_personne.text),
      datePret: chezMoi
          ? null
          : (memePret ? ancien.datePret : null) ?? DateTime.now(),
      lieuId: souhait ? null : _lieu,
      dateRetour: chezMoi ? null : _dateRetour,
      // Passé à « Lu » : le jour est retenu (gardé s'il l'était déjà).
      dateLu: _statut != StatutLecture.lu
          ? null
          : ancien?.statut == StatutLecture.lu
          ? ancien!.dateLu
          : DateTime.now(),
      serie: texteOuNull(_serie.text),
      tome: entierOuNull(_tome.text),
    );
    await widget.controller.enregistrer(livre);
    if (mounted) {
      Navigator.pop(context);
    }
  }

  Future<void> _supprimer() async {
    if (!await confirmer(context, 'Supprimer « ${widget.livre!.titre} » ?')) {
      return;
    }
    await widget.controller.supprimer(widget.livre!.id);
    if (mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    const espace = SizedBox(height: 18);
    final datePret = widget.livre?.datePret;
    return Scaffold(
      appBar: AppBar(
        title: Text(_modification ? 'Modifier le livre' : 'Nouveau livre'),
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
        libelle: 'Enregistrer le livre',
        onPressed: _enregistrer,
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: margesCentrees(context),
          children: [
            // ISBN en premier : scanné ou saisi, il remplit le reste.
            TextFormField(
              key: const Key('champ-isbn'),
              controller: _isbn,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.search,
              onFieldSubmitted: (_) => _rechercher(),
              decoration: InputDecoration(
                labelText: 'ISBN',
                hintText: '978…',
                prefixIcon: const Icon(Icons.qr_code_2),
                helperText: _messageIsbn,
                helperMaxLines: 2,
                helperStyle: _messageIsbnAlerte
                    ? const TextStyle(color: Color(0xFFE5A23A))
                    : null,
                suffixIcon: _rechercheEnCours
                    ? const Padding(
                        padding: EdgeInsets.all(14),
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.scanner != null)
                            IconButton(
                              tooltip: 'Scanner le code-barres',
                              icon: const Icon(Icons.qr_code_scanner),
                              onPressed: _scanner,
                            ),
                          if (widget.recherche != null)
                            IconButton(
                              tooltip: 'Rechercher le livre',
                              icon: const Icon(Icons.search),
                              onPressed: _rechercher,
                            ),
                        ],
                      ),
              ),
            ),
            espace,
            TextFormField(
              key: const Key('champ-titre'),
              controller: _titre,
              decoration: const InputDecoration(labelText: 'Titre *'),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Le titre est obligatoire'
                  : null,
            ),
            espace,
            TextFormField(
              key: const Key('champ-auteur'),
              controller: _auteur,
              decoration: const InputDecoration(labelText: 'Auteur'),
            ),
            espace,
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _annee,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Année'),
                    validator: (v) =>
                        (v != null &&
                            v.trim().isNotEmpty &&
                            entierOuNull(v) == null)
                        ? 'Nombre attendu'
                        : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String?>(
                    key: ValueKey('champ-genre-$_genre'),
                    initialValue: _genre,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Genre'),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('Non précisé'),
                      ),
                      for (final g in [
                        ...genresLivre,
                        // Genre libre d'une version précédente : gardé.
                        if (_genre != null && !genresLivre.contains(_genre))
                          _genre!,
                      ])
                        DropdownMenuItem(value: g, child: TexteAjuste(g)),
                    ],
                    onChanged: (g) => setState(() => _genre = g),
                  ),
                ),
              ],
            ),
            espace,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: Autocomplete<String>(
                    textEditingController: _serie,
                    focusNode: _focusSerie,
                    optionsBuilder: (v) {
                      final t = normaliser(v.text.trim());
                      return t.isEmpty
                          ? const <String>[]
                          : widget.controller.series.where(
                              (s) => normaliser(s).contains(t),
                            );
                    },
                    onSelected: (_) => setState(() {}),
                    fieldViewBuilder: (context, controleur, focus, valider) {
                      return TextFormField(
                        key: const Key('champ-serie'),
                        controller: controleur,
                        focusNode: focus,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Saga ou série',
                          hintText: 'Astérix, Harry Potter…',
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    key: const Key('champ-tome'),
                    controller: _tome,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(labelText: 'Tome'),
                    validator: (v) =>
                        (v != null &&
                            v.trim().isNotEmpty &&
                            entierOuNull(v) == null)
                        ? 'Nombre'
                        : null,
                  ),
                ),
              ],
            ),
            if (_serie.text.trim().isNotEmpty)
              Builder(
                builder: (context) {
                  final t = widget.controller.tomes(_serie.text);
                  if (t.presents.isEmpty) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      [
                        'Tomes dans la bibliothèque : ${t.presents.join(', ')}',
                        if (t.manquants.isNotEmpty)
                          'manquants : ${t.manquants.join(', ')}',
                      ].join(' · '),
                      key: const Key('tomes-serie'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  );
                },
              ),
            espace,
            DropdownButtonFormField<StatutLecture>(
              key: const Key('champ-lecture'),
              initialValue: _statut,
              decoration: const InputDecoration(labelText: 'Lecture'),
              items: [
                for (final s in StatutLecture.values)
                  DropdownMenuItem(value: s, child: Text(s.libelle)),
              ],
              onChanged: (s) => setState(() => _statut = s!),
            ),
            // Un livre de la liste de souhaits n'est pas encore chez moi :
            // ni emplacement, ni prêt.
            if (!_souhait) ...[
              espace,
              ChampLieu(
                key: const Key('champ-lieu'),
                type: TypeLieu.livres,
                lieux: widget.lieux,
                valeur: _lieu,
                libelle: 'Rangé où ?',
                onChanged: (v) => setState(() => _lieu = v),
              ),
            ],
            espace,
            Text('Ma note', style: Theme.of(context).textTheme.labelLarge),
            Row(
              children: [
                for (var i = 1; i <= 5; i++)
                  IconButton(
                    tooltip: '$i sur 5',
                    icon: Icon(
                      (_note ?? 0) >= i ? Icons.star : Icons.star_border,
                    ),
                    // Retoucher la même étoile enlève la note.
                    onPressed: () =>
                        setState(() => _note = _note == i ? null : i),
                  ),
              ],
            ),
            if (!_souhait) ...[
              espace,
              DropdownButtonFormField<Possession>(
                key: const Key('champ-possession'),
                initialValue: _possession,
                decoration: const InputDecoration(
                  labelText: 'Où est le livre ?',
                ),
                items: [
                  for (final p in Possession.values)
                    DropdownMenuItem(value: p, child: Text(p.libelle)),
                ],
                onChanged: (p) => setState(() => _possession = p!),
              ),
              if (_possession != Possession.possede) ...[
                espace,
                TextFormField(
                  key: const Key('champ-personne'),
                  controller: _personne,
                  decoration: InputDecoration(
                    labelText: _possession == Possession.prete
                        ? 'Prêté à *'
                        : 'Emprunté à *',
                    helperText:
                        datePret != null &&
                            _possession == widget.livre?.possession
                        ? 'Depuis le ${formaterDate(datePret)}'
                        : null,
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Indiquez la personne'
                      : null,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('champ-date-retour'),
                        icon: const Icon(Icons.event_outlined),
                        label: Text(
                          _dateRetour == null
                              ? 'Date de retour prévue'
                              : 'À rendre le ${formaterDate(_dateRetour!)}',
                        ),
                        onPressed: () async {
                          final maintenant = DateTime.now();
                          final d = await showDatePicker(
                            context: context,
                            initialDate:
                                _dateRetour ??
                                DateTime(
                                  maintenant.year,
                                  maintenant.month,
                                  maintenant.day + 30,
                                ),
                            firstDate: DateTime(maintenant.year - 2),
                            lastDate: DateTime(maintenant.year + 5),
                          );
                          if (d != null) {
                            setState(() => _dateRetour = d);
                          }
                        },
                      ),
                    ),
                    if (_dateRetour != null)
                      IconButton(
                        tooltip: 'Pas de date de retour',
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() => _dateRetour = null),
                      ),
                  ],
                ),
              ],
            ],
            espace,
            TextFormField(
              key: const Key('champ-notes'),
              controller: _notes,
              minLines: 3,
              maxLines: 10,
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
