import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../models/adresse.dart';
import '../../models/agenda.dart';
import '../../models/dates_annuelles.dart';
import '../../models/recette.dart';
import '../../state/annuaire_controller.dart';
import '../../state/cuisine.dart';
import '../../state/preferences_controller.dart';
import '../../theme.dart';
import '../../widgets/communs.dart';
import '../../widgets/page.dart';
import '../repas/actions_repas.dart';
import '../repas/contraintes_screen.dart';
import '../repas/photo_recette.dart';
import '../repas/recette_detail_screen.dart';
import '../repas/recettes_screen.dart';
import 'calendrier.dart';
import 'champ_rappels.dart';
import 'recap_menu_screen.dart';

/// Icône et couleur de chaque sorte d'événement.
IconData iconeTypeEvenement(TypeEvenement t) => switch (t) {
  TypeEvenement.rendezVous => Icons.schedule,
  TypeEvenement.activite => Icons.directions_run,
  TypeEvenement.aFaire => Icons.check_box_outlined,
  TypeEvenement.evenement => Icons.celebration_outlined,
};

/// Couleur des anniversaires et des jours fériés.
const couleurAnniversaire = Color(0xFFE0708A);
const couleurFerie = Color(0xFFD9534F);

/// Personnes de l'annuaire dont c'est l'anniversaire ce jour-là.
List<Adresse> anniversairesDu(AnnuaireController? annuaire, DateTime jour) => [
  for (final a in annuaire?.elements ?? const <Adresse>[])
    if (a.anniversaire != null && a.anniversaire!.en(jour.year) == jourDe(jour))
      a,
];

/// Anniversaires des [jours] prochains jours (sans aujourd'hui), le plus
/// proche d'abord.
List<({Adresse adresse, int dans})> anniversairesProches(
  AnnuaireController? annuaire,
  DateTime jour, {
  int jours = 7,
}) => [
  for (var n = 1; n <= jours; n++)
    for (final a in anniversairesDu(
      annuaire,
      DateTime(jour.year, jour.month, jour.day + n),
    ))
      (adresse: a, dans: n),
];

Color couleurTypeEvenement(TypeEvenement t) => switch (t) {
  TypeEvenement.rendezVous => const Color(0xFF5B9BE0),
  TypeEvenement.activite => const Color(0xFF4FB286),
  TypeEvenement.aFaire => const Color(0xFFE5A23A),
  TypeEvenement.evenement => const Color(0xFFC77DD1),
};

/// Rubrique « Agenda » : une semaine, avec pour chaque jour les événements
/// et les repas du midi et du soir.
class AgendaScreen extends StatefulWidget {
  const AgendaScreen({
    super.key,
    required this.cuisine,
    required this.preferences,
    this.annuaire,
    this.ouvrirAdresse,
    this.menu,
  });

  final Cuisine cuisine;

  /// Anniversaires des personnes de l'annuaire.
  final AnnuaireController? annuaire;
  final void Function(BuildContext context, Adresse adresse)? ouvrirAdresse;

  /// Mémorise la vue choisie (semaine ou calendrier).
  final PreferencesController preferences;
  final Widget? menu;

  @override
  State<AgendaScreen> createState() => _AgendaScreenState();
}

class _AgendaScreenState extends State<AgendaScreen> {
  /// Jour choisi : il fixe la semaine ou le mois affiché.
  late DateTime _jour = jourDe(DateTime.now());
  FiltreAgenda _filtre = FiltreAgenda.tout;

  /// Sorte proposée pour un ajout : celle du filtre, sinon un rendez-vous.
  TypeEvenement get _typeAjout => _filtre.type ?? TypeEvenement.rendezVous;

  DateTime get _lundi => debutSemaine(_jour);
  bool get _calendrier => widget.preferences.agendaCalendrier;

  /// Semaine ou mois précédent (-1) / suivant (1).
  void _avancer(int sens) => setState(() {
    if (!_calendrier) {
      _jour = plusJours(_jour, 7 * sens);
      return;
    }
    // Le 31 devient le dernier jour d'un mois plus court.
    final dernier = DateTime(_jour.year, _jour.month + sens + 1, 0).day;
    _jour = DateTime(
      _jour.year,
      _jour.month + sens,
      _jour.day > dernier ? dernier : _jour.day,
    );
  });

  Cuisine get _c => widget.cuisine;

  /// Ajoute aux courses ce qui manque pour les repas prévus de la semaine.
  Future<void> _coursesDeLaSemaine() async {
    final noms = [
      for (final a in _c.frigo.elements)
        if (a.enStock) a.nom,
    ];
    var ajoutes = 0;
    var recettes = 0;
    for (final repas in _c.repas.entre(_lundi, 7)) {
      final r = _c.recettes.recette(repas.recetteId);
      if (r == null) {
        continue;
      }
      recettes++;
      ajoutes += await _c.courses.ajouterIngredients(
        _c.recettes.analyser(r, noms).manquants,
        origine: 'Repas : ${r.nom}',
      );
    }
    if (mounted) {
      await informer(
        context,
        recettes == 0
            ? 'Aucune recette prévue cette semaine.'
            : ajoutes == 0
            ? 'Rien à ajouter : tout est dans le frigo ou déjà sur la liste.'
            : '$ajoutes article${ajoutes > 1 ? 's' : ''} ajouté'
                  '${ajoutes > 1 ? 's' : ''} à la liste de courses.',
      );
    }
  }

  /// Remplit les repas libres de la semaine (à partir d'aujourd'hui) avec
  /// des recettes du carnet.
  Future<void> _proposerMenu() async {
    final aujourdhui = jourDe(DateTime.now());
    final jours = [
      for (var i = 0; i < 7; i++)
        if (!plusJours(_lundi, i).isBefore(aujourdhui)) plusJours(_lundi, i),
    ];
    final libres = _c.repas.libres(jours).length;
    if (libres == 0) {
      await informer(
        context,
        jours.isEmpty
            ? 'Cette semaine est passée.'
            : 'Tous les repas de la semaine sont déjà prévus.',
      );
      return;
    }
    final plan = _c.repas.planifierMenu(jours, _c.candidatsMenu(_lundi));
    if (plan.isEmpty) {
      await informer(
        context,
        'Aucune recette à proposer : ajoutez-en à votre carnet.',
      );
      return;
    }
    // Récapitulatif : repas proposés et courses, avant d'enregistrer.
    final resultat = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => RecapMenuScreen(cuisine: _c, plan: plan),
      ),
    );
    if (resultat != null && mounted) {
      await informer(context, resultat);
    }
  }

  Future<void> _choisirRepas(DateTime jour, MomentRepas moment) async {
    final choix = await Navigator.push<_ChoixRepas>(
      context,
      MaterialPageRoute(
        builder: (_) => _ChoixRepasScreen(
          cuisine: _c,
          titre: '${moment.libelle}, ${jourEnLettres(jour)}',
          dejaPrevu: _c.repas.du(jour, moment) != null,
        ),
      ),
    );
    if (choix == null) {
      return;
    }
    if (choix.supprimer) {
      final r = _c.repas.du(jour, moment);
      if (r != null) {
        await _c.repas.supprimer(r.id);
      }
      return;
    }
    await _c.repas.prevoir(
      jour,
      moment,
      recette: choix.recette,
      libelle: choix.libelle,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.preferences,
        _c.tout,
        ?widget.annuaire,
      ]),
      builder: (context, _) => _page(context),
    );
  }

  Widget _page(BuildContext context) {
    final dimanche = plusJours(_lundi, 6);
    return PageOdv(
      titre: 'Agenda',
      sousTitre: _calendrier
          ? jourEnLettres(_jour)
          : 'Du ${jourCourt(_lundi)} au ${jourCourt(dimanche)}',
      menu: widget.menu,
      actions: [
        IconButton(
          key: const Key('proposer-menu'),
          tooltip: 'Proposer le menu de la semaine',
          icon: const Icon(Icons.auto_awesome_outlined),
          onPressed: _proposerMenu,
        ),
        IconButton(
          tooltip: 'Courses de la semaine',
          icon: const Icon(Icons.add_shopping_cart),
          onPressed: _coursesDeLaSemaine,
        ),
      ],
      bouton: BoutonAjout(
        libelle: 'Ajouter à l\'agenda',
        onPressed: () {
          // Calendrier : le jour choisi. Semaine : aujourd'hui si on regarde
          // la semaine en cours, sinon le lundi.
          final aujourdhui = jourDe(DateTime.now());
          final cetteSemaine = debutSemaine(aujourdhui) == _lundi;
          editerEvenement(
            context,
            _c,
            type: _typeAjout,
            jour: _calendrier
                ? _jour
                : cetteSemaine
                ? aujourdhui
                : _lundi,
          );
        },
      ),
      corps: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        children: [
          SegmentedButton<bool>(
            key: const Key('vue-agenda'),
            segments: const [
              ButtonSegment(
                value: false,
                icon: Icon(Icons.view_agenda_outlined),
                label: Text('Semaine'),
              ),
              ButtonSegment(
                value: true,
                icon: Icon(Icons.calendar_month_outlined),
                label: Text('Calendrier'),
              ),
            ],
            selected: {_calendrier},
            onSelectionChanged: (s) =>
                widget.preferences.changerAgendaCalendrier(s.first),
          ),
          Row(
            children: [
              IconButton(
                tooltip: _calendrier ? 'Mois précédent' : 'Semaine précédente',
                icon: const Icon(Icons.chevron_left),
                onPressed: () => _avancer(-1),
              ),
              Expanded(
                child: Center(
                  child: TextButton(
                    onPressed: () =>
                        setState(() => _jour = jourDe(DateTime.now())),
                    child: Text(
                      _calendrier ? moisEnLettres(_jour) : 'Cette semaine',
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: _calendrier ? 'Mois suivant' : 'Semaine suivante',
                icon: const Icon(Icons.chevron_right),
                onPressed: () => _avancer(1),
              ),
            ],
          ),
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final f in FiltreAgenda.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      key: Key('filtre-agenda-${f.name}'),
                      label: Text(f.libelle),
                      selected: _filtre == f,
                      onSelected: (_) => setState(() => _filtre = f),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          if (_filtre == FiltreAgenda.tout || _filtre == FiltreAgenda.aFaire)
            _SansDate(cuisine: _c),
          if (_calendrier) ...[
            Calendrier(
              cuisine: _c,
              mois: _jour,
              choisi: _jour,
              filtre: _filtre,
              annuaire: widget.annuaire,
              joursFeries: widget.preferences.joursFeries,
              onChoisir: (j) => setState(() => _jour = j),
            ),
            const SizedBox(height: 12),
            _Jour(
              cuisine: _c,
              jour: _jour,
              filtre: _filtre,
              annuaire: widget.annuaire,
              ouvrirAdresse: widget.ouvrirAdresse,
              joursFeries: widget.preferences.joursFeries,
              onChoisirRepas: _choisirRepas,
            ),
          ] else
            for (var i = 0; i < 7; i++)
              _Jour(
                cuisine: _c,
                jour: plusJours(_lundi, i),
                filtre: _filtre,
                annuaire: widget.annuaire,
                ouvrirAdresse: widget.ouvrirAdresse,
                joursFeries: widget.preferences.joursFeries,
                onChoisirRepas: _choisirRepas,
              ),
        ],
      ),
    );
  }
}

class _Jour extends StatelessWidget {
  const _Jour({
    required this.cuisine,
    required this.jour,
    required this.onChoisirRepas,
    this.filtre = FiltreAgenda.tout,
    this.annuaire,
    this.ouvrirAdresse,
    this.joursFeries = true,
  });

  final Cuisine cuisine;
  final DateTime jour;
  final FiltreAgenda filtre;
  final AnnuaireController? annuaire;
  final void Function(BuildContext context, Adresse adresse)? ouvrirAdresse;
  final bool joursFeries;
  final Future<void> Function(DateTime, MomentRepas) onChoisirRepas;

  @override
  Widget build(BuildContext context) {
    final p = PaletteOdv.de(context);
    final aujourdhui = jourDe(DateTime.now()) == jourDe(jour);
    final evenements = cuisine.evenements.du(jour).where(filtre.garde);
    final titre = jourEnLettres(jour);
    final ferie = joursFeries ? jourFerie(jour) : null;
    final anniversaires = filtre.gardeAnniversaires
        ? anniversairesDu(annuaire, jour)
        : const <Adresse>[];
    return Padding(
      key: Key('jour-${jour.year}-${jour.month}-${jour.day}'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: aujourdhui
              ? const BorderSide(color: vertOdv, width: 2)
              : BorderSide.none,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${titre[0].toUpperCase()}${titre.substring(1)}'
                            '${aujourdhui ? ' · aujourd\'hui' : ''}',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: aujourdhui ? p.accentDoux : null,
                            ),
                          ),
                          if (ferie != null)
                            Row(
                              key: Key(
                                'ferie-${jour.year}-${jour.month}-${jour.day}',
                              ),
                              children: [
                                const Icon(
                                  Icons.flag_outlined,
                                  size: 16,
                                  color: couleurFerie,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    'Férié : $ferie',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: couleurFerie,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Ajouter à l\'agenda ce jour',
                      icon: const Icon(Icons.add, size: 20),
                      onPressed: () => editerEvenement(
                        context,
                        cuisine,
                        jour: jour,
                        type: filtre.type ?? TypeEvenement.rendezVous,
                      ),
                    ),
                  ],
                ),
              ),
              for (final a in anniversaires)
                ListTile(
                  key: Key('anniversaire-${a.id}'),
                  dense: true,
                  leading: const Icon(
                    Icons.cake_outlined,
                    color: couleurAnniversaire,
                  ),
                  title: Text('Anniversaire de ${a.nom}'),
                  subtitle: Text(switch (a.anniversaire!.ageEn(jour.year)) {
                    null => 'Anniversaire',
                    final age => 'Anniversaire · $age an${age > 1 ? 's' : ''}',
                  }),
                  trailing: const Text('Journée'),
                  onTap: ouvrirAdresse == null
                      ? null
                      : () => ouvrirAdresse!(context, a),
                ),
              for (final e in evenements)
                ListTile(
                  key: Key('evenement-${e.id}'),
                  dense: true,
                  leading: e.type == TypeEvenement.aFaire
                      ? Checkbox(
                          key: Key('fait-${e.id}'),
                          value: e.faitLe(jour),
                          activeColor: couleurTypeEvenement(e.type),
                          onChanged: (_) =>
                              cuisine.evenements.basculerFait(e.id, jour),
                        )
                      : Icon(
                          iconeTypeEvenement(e.type),
                          color: couleurTypeEvenement(e.type),
                        ),
                  title: Text(
                    e.titreLe(jour),
                    style: e.faitLe(jour)
                        ? TextStyle(
                            decoration: TextDecoration.lineThrough,
                            color: p.texteSecondaire,
                          )
                        : null,
                  ),
                  subtitle: Text(
                    [
                      e.type.libelle,
                      if (e.repetition != Repetition.aucune)
                        e.repetition.libelle,
                      if (e.notes.isNotEmpty) e.notes,
                    ].join(' · '),
                  ),
                  trailing: Text(
                    e.heureLe(jour) ??
                        (e.type == TypeEvenement.aFaire ? '' : 'Journée'),
                  ),
                  onTap: () => editerEvenement(context, cuisine, evenement: e),
                ),
              if (filtre.montreRepas)
                for (final m in MomentRepas.values)
                  _LigneRepas(
                    cuisine: cuisine,
                    jour: jour,
                    moment: m,
                    onChoisir: () => onChoisirRepas(jour, m),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Choses à faire sans date, au-dessus des jours.
class _SansDate extends StatelessWidget {
  const _SansDate({required this.cuisine});

  final Cuisine cuisine;

  @override
  Widget build(BuildContext context) {
    final p = PaletteOdv.de(context);
    final taches = cuisine.evenements.sansDate;
    if (taches.isEmpty) {
      return const SizedBox.shrink();
    }
    final couleur = couleurTypeEvenement(TypeEvenement.aFaire);
    return Padding(
      key: const Key('taches-sans-date'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: Text(
                  'À faire, sans date',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              for (final e in taches)
                ListTile(
                  key: Key('evenement-${e.id}'),
                  dense: true,
                  leading: Checkbox(
                    key: Key('fait-${e.id}'),
                    value: e.fait,
                    activeColor: couleur,
                    onChanged: (_) => cuisine.evenements.basculerFait(e.id),
                  ),
                  title: Text(
                    e.titre,
                    style: e.fait
                        ? TextStyle(
                            decoration: TextDecoration.lineThrough,
                            color: p.texteSecondaire,
                          )
                        : null,
                  ),
                  subtitle: e.notes.isEmpty ? null : Text(e.notes),
                  onTap: () => editerEvenement(context, cuisine, evenement: e),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LigneRepas extends StatelessWidget {
  const _LigneRepas({
    required this.cuisine,
    required this.jour,
    required this.moment,
    required this.onChoisir,
  });

  final Cuisine cuisine;
  final DateTime jour;
  final MomentRepas moment;
  final VoidCallback onChoisir;

  @override
  Widget build(BuildContext context) {
    final p = PaletteOdv.de(context);
    final repas = cuisine.repas.du(jour, moment);
    final recette = cuisine.recettes.recette(repas?.recetteId);
    final libelle = recette?.nom ?? repas?.libelle;
    return ListTile(
      dense: true,
      leading: Icon(
        moment == MomentRepas.midi
            ? Icons.wb_sunny_outlined
            : Icons.nightlight_outlined,
        color: p.texteSecondaire,
      ),
      title: Text(
        libelle ?? '${moment.libelle} : prévoir…',
        style: libelle == null ? TextStyle(color: p.texteSecondaire) : null,
      ),
      subtitle: libelle == null ? null : Text(moment.libelle),
      trailing: recette == null
          ? null
          : IconButton(
              tooltip: 'Voir la recette',
              icon: const Icon(Icons.menu_book_outlined),
              onPressed: () => ouvrirRecette(context, cuisine, recette),
            ),
      onTap: onChoisir,
    );
  }
}

/// Résultat du choix d'un repas.
class _ChoixRepas {
  const _ChoixRepas({this.recette, this.libelle, this.supprimer = false});

  final Recette? recette;
  final String? libelle;
  final bool supprimer;
}

/// Choix d'un repas : texte libre, propositions selon le frigo ou carnet.
class _ChoixRepasScreen extends StatefulWidget {
  const _ChoixRepasScreen({
    required this.cuisine,
    required this.titre,
    required this.dejaPrevu,
  });

  final Cuisine cuisine;
  final String titre;
  final bool dejaPrevu;

  @override
  State<_ChoixRepasScreen> createState() => _ChoixRepasScreenState();
}

class _ChoixRepasScreenState extends State<_ChoixRepasScreen> {
  final _libre = TextEditingController();
  String _texte = '';

  @override
  void dispose() {
    _libre.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.cuisine;
    final suggestions = c.recettes.suggestions(c.frigo.elements).take(5);
    // Une recette écartée par les contraintes reste trouvable par son nom.
    final carnet = [
      for (final r in c.recettes.rechercher(texte: _texte))
        if (_texte.trim().isNotEmpty || c.recettes.convient(r)) r,
    ];
    return Scaffold(
      appBar: AppBar(
        title: TitreLong(widget.titre),
        actions: [
          if (widget.dejaPrevu)
            IconButton(
              tooltip: 'Retirer ce repas',
              icon: const Icon(Icons.delete_outline),
              onPressed: () =>
                  Navigator.pop(context, const _ChoixRepas(supprimer: true)),
            ),
        ],
      ),
      body: ListView(
        padding: margesCentrees(context),
        children: [
          TextField(
            key: const Key('champ-repas-libre'),
            controller: _libre,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Repas libre',
              hintText: 'Restaurant, restes, pique-nique…',
              suffixIcon: IconButton(
                tooltip: 'Valider le repas libre',
                icon: const Icon(Icons.check),
                onPressed: () {
                  final t = _libre.text.trim();
                  if (t.isNotEmpty) {
                    Navigator.pop(context, _ChoixRepas(libelle: t));
                  }
                },
              ),
            ),
          ),
          if (suggestions.isNotEmpty) ...[
            const TitreSection('Avec ce qu\'il y a dans le frigo'),
            for (final s in suggestions)
              CarteLigne(
                leading: VignetteRecette(
                  recettes: c.recettes,
                  recette: s.recette,
                ),
                title: Text(s.recette.nom),
                subtitle: Text(resumeSuggestion(s)),
                onTap: () =>
                    Navigator.pop(context, _ChoixRepas(recette: s.recette)),
              ),
          ],
          const TitreSection('Carnet de recettes'),
          ChampRecherche(
            indice: 'Chercher une recette…',
            onChanged: (t) => setState(() => _texte = t),
          ),
          for (final r in carnet)
            CarteLigne(
              key: Key('choix-recette-${r.id}'),
              leading: VignetteRecette(recettes: c.recettes, recette: r),
              title: Text(r.nom),
              subtitle: switch (resumeConflits(c.recettes.conflits(r))) {
                null => null,
                final t => Text(t),
              },
              onTap: () => Navigator.pop(context, _ChoixRepas(recette: r)),
            ),
        ],
      ),
    );
  }
}

/// Fenêtre de création ([evenement] == null) ou de modification d'un
/// événement.
Future<void> editerEvenement(
  BuildContext context,
  Cuisine cuisine, {
  Evenement? evenement,
  DateTime? jour,
  TypeEvenement type = TypeEvenement.rendezVous,
}) => showDialog<void>(
  context: context,
  builder: (_) => _DialogueEvenement(
    cuisine: cuisine,
    evenement: evenement,
    jour: jour ?? DateTime.now(),
    type: type,
  ),
);

class _DialogueEvenement extends StatefulWidget {
  const _DialogueEvenement({
    required this.cuisine,
    required this.jour,
    this.evenement,
    this.type = TypeEvenement.rendezVous,
  });

  final Cuisine cuisine;
  final DateTime jour;
  final Evenement? evenement;
  final TypeEvenement type;

  @override
  State<_DialogueEvenement> createState() => _DialogueEvenementState();
}

class _DialogueEvenementState extends State<_DialogueEvenement> {
  late final _titre = TextEditingController(text: widget.evenement?.titre);
  late final _notes = TextEditingController(text: widget.evenement?.notes);
  late DateTime _date = widget.evenement?.date ?? jourDe(widget.jour);
  late String? _heure = widget.evenement?.heure;
  late TypeEvenement _type = widget.evenement?.type ?? widget.type;
  late Repetition _repetition =
      widget.evenement?.repetition ?? Repetition.aucune;
  late bool _sansDate = widget.evenement?.sansDate ?? false;

  /// Dernier jour (null : un seul jour).
  late DateTime? _dateFin = (widget.evenement?.nombreJours ?? 1) > 1
      ? widget.evenement!.dateFin
      : null;
  late List<int> _rappels =
      widget.evenement?.rappelsEffectifs ??
      (_heure == null ? const [] : Evenement.rappelsHabituels);

  /// « Sur plusieurs jours » : pas pour une chose à faire.
  bool get _plusieursJours => _dateFin != null && _type != TypeEvenement.aFaire;

  /// Rappels à enregistrer : null pour ceux qui sont mis d'office.
  List<int>? get _rappelsChoisis =>
      listEquals(
        _rappels,
        _heure == null ? const [] : Evenement.rappelsHabituels,
      )
      ? null
      : _rappels;

  /// Change l'heure (null : toute la journée). Les rappels ne se comptent
  /// pas pareil avec et sans heure : « la veille » reste la veille, les
  /// autres gardent leur moment, et le rappel habituel apparaît avec l'heure.
  void _changerHeure(String? heure) => setState(() {
    final avant = _heure;
    _heure = heure;
    if ((avant == null) == (heure == null)) {
      return;
    }
    final debut = Evenement(
      id: '',
      titre: '',
      date: _date,
      heure: heure ?? avant,
    ).debutLe(_date);
    final ecart = debut == null
        ? 0
        : debut.hour * 60 + debut.minute - Evenement.minuteMatin;
    final gardes = <int>{
      for (final r in _rappels)
        if (r > 0 && r % Evenement.minutesParJour == 0)
          r
        else if (heure != null && r + ecart >= 0)
          r + ecart,
    }.toList()..sort();
    _rappels = heure != null && gardes.isEmpty
        ? Evenement.rappelsHabituels
        : gardes;
  });

  /// Change le premier jour ; la durée reste la même.
  void _changerDate(DateTime d) => setState(() {
    final fin = _dateFin;
    if (fin != null) {
      final duree = Evenement(
        id: '',
        titre: '',
        date: _date,
        dateFin: fin,
      ).nombreJours;
      _dateFin = plusJours(d, duree - 1);
    }
    _date = d;
  });

  /// « Sans date » : seulement pour une chose à faire.
  bool get _vraimentSansDate => _sansDate && _type == TypeEvenement.aFaire;
  String? _erreur;

  @override
  void dispose() {
    _titre.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _valider() async {
    if (_titre.text.trim().isEmpty) {
      setState(() => _erreur = 'Donnez un titre');
      return;
    }
    await widget.cuisine.evenements.enregistrer(
      Evenement(
        id: widget.evenement?.id ?? const Uuid().v4(),
        titre: _titre.text.trim(),
        date: _date,
        heure: _vraimentSansDate ? null : _heure,
        notes: _notes.text.trim(),
        type: _type,
        fait: widget.evenement?.fait ?? false,
        repetition: _vraimentSansDate ? Repetition.aucune : _repetition,
        sansDate: _vraimentSansDate,
        faits: widget.evenement?.faits ?? const {},
        dateFin: _plusieursJours ? _dateFin : null,
        rappels: _vraimentSansDate ? null : _rappelsChoisis,
      ),
    );
    if (mounted) {
      Navigator.pop(context);
    }
  }

  Future<void> _supprimer() async {
    await widget.cuisine.evenements.supprimer(widget.evenement!.id);
    if (mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Téléphone : la fenêtre prend presque toute la largeur.
    final etroit = MediaQuery.sizeOf(context).width < 500;
    return AlertDialog(
      scrollable: true,
      insetPadding: etroit
          ? const EdgeInsets.symmetric(horizontal: 12, vertical: 24)
          : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      contentPadding: EdgeInsets.fromLTRB(
        etroit ? 16 : 24,
        16,
        etroit ? 16 : 24,
        0,
      ),
      titlePadding: EdgeInsets.fromLTRB(
        etroit ? 16 : 24,
        20,
        etroit ? 16 : 24,
        0,
      ),
      title: Text(
        widget.evenement == null
            ? 'Ajouter à l\'agenda'
            : 'Modifier : ${_type.libelle.toLowerCase()}',
      ),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Les 4 sortes en 2 × 2, de même largeur.
            for (final ligne in [
              TypeEvenement.values.sublist(0, 2),
              TypeEvenement.values.sublist(2),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    for (final (i, t) in ligne.indexed) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _ChoixType(
                          type: t,
                          choisi: _type == t,
                          onChoisir: () => setState(() => _type = t),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('champ-titre-evenement'),
              controller: _titre,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Titre',
                hintText: _type.exemples,
                errorText: _erreur,
              ),
            ),
            if (_type == TypeEvenement.aFaire)
              SwitchListTile(
                key: const Key('sans-date'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Sans date'),
                value: _sansDate,
                onChanged: (v) => setState(() => _sansDate = v),
              ),
            if (!_vraimentSansDate) ...[
              const SizedBox(height: 12),
              _BoutonChamp(
                key: const Key('date-evenement'),
                icone: Icons.event_outlined,
                texte: _plusieursJours
                    ? 'Du ${jourEnLettres(_date)}'
                    : jourEnLettres(_date),
                onPressed: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime(_date.year - 2),
                    lastDate: DateTime(_date.year + 5),
                  );
                  if (d != null) {
                    _changerDate(d);
                  }
                },
              ),
              if (_plusieursJours) ...[
                const SizedBox(height: 8),
                _BoutonChamp(
                  key: const Key('date-fin-evenement'),
                  icone: Icons.event_available_outlined,
                  texte: 'Au ${jourEnLettres(_dateFin!)}',
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: _dateFin!,
                      firstDate: plusJours(_date, 1),
                      lastDate: DateTime(_date.year + 2),
                    );
                    if (d != null) {
                      setState(() => _dateFin = d);
                    }
                  },
                ),
              ],
              if (_type != TypeEvenement.aFaire)
                SwitchListTile(
                  key: const Key('plusieurs-jours'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Sur plusieurs jours'),
                  value: _plusieursJours,
                  onChanged: (v) =>
                      setState(() => _dateFin = v ? plusJours(_date, 1) : null),
                )
              else
                const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _BoutonChamp(
                      key: const Key('heure-evenement'),
                      icone: Icons.schedule,
                      texte: _heure ?? 'Toute la journée',
                      onPressed: () async {
                        final debut = Evenement(
                          id: '',
                          titre: '',
                          date: _date,
                          heure: _heure,
                        ).debutLe(_date);
                        final t = await showTimePicker(
                          context: context,
                          initialTime: debut == null
                              ? const TimeOfDay(hour: 12, minute: 0)
                              : TimeOfDay.fromDateTime(debut),
                        );
                        if (t != null) {
                          _changerHeure(heureEnTexte(t));
                        }
                      },
                    ),
                  ),
                  if (_heure != null)
                    IconButton(
                      tooltip: 'Toute la journée',
                      icon: const Icon(Icons.close),
                      onPressed: () => _changerHeure(null),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<Repetition>(
                key: const Key('repetition-evenement'),
                initialValue: _repetition,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Répétition',
                  prefixIcon: Icon(Icons.repeat),
                ),
                items: [
                  for (final r in Repetition.values)
                    DropdownMenuItem(value: r, child: Text(r.libelle)),
                ],
                onChanged: (r) =>
                    setState(() => _repetition = r ?? _repetition),
              ),
              const SizedBox(height: 12),
              ChampRappels(
                rappels: _rappels,
                avecHeure: _heure != null,
                onChanged: (r) => setState(() => _rappels = r),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _notes,
              minLines: 1,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Notes'),
            ),
          ],
        ),
      ),
      actions: [
        if (widget.evenement != null)
          TextButton(onPressed: _supprimer, child: const Text('Supprimer')),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(
          key: const Key('valider-evenement'),
          onPressed: _valider,
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}

/// Case d'une sorte d'événement (rendez-vous, activité…) dans la fenêtre.
class _ChoixType extends StatelessWidget {
  const _ChoixType({
    required this.type,
    required this.choisi,
    required this.onChoisir,
  });

  final TypeEvenement type;
  final bool choisi;
  final VoidCallback onChoisir;

  @override
  Widget build(BuildContext context) {
    final couleur = couleurTypeEvenement(type);
    final p = PaletteOdv.de(context);
    return Material(
      key: Key('type-evenement-${type.name}'),
      color: choisi ? couleur.withValues(alpha: 0.18) : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: choisi ? couleur : p.texteSecondaire.withValues(alpha: 0.3),
          width: choisi ? 2 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onChoisir,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            children: [
              Icon(iconeTypeEvenement(type), size: 20, color: couleur),
              const SizedBox(width: 8),
              Expanded(
                child: TexteAjuste(
                  type.libelle,
                  style: TextStyle(
                    fontWeight: choisi ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bouton pleine largeur, texte à gauche sur une seule ligne (date, heure).
class _BoutonChamp extends StatelessWidget {
  const _BoutonChamp({
    super.key,
    required this.icone,
    required this.texte,
    required this.onPressed,
  });

  final IconData icone;
  final String texte;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    style: OutlinedButton.styleFrom(
      alignment: AlignmentDirectional.centerStart,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    onPressed: onPressed,
    child: Row(
      children: [
        Icon(icone, size: 20),
        const SizedBox(width: 10),
        Expanded(child: TexteAjuste(texte)),
      ],
    ),
  );
}
