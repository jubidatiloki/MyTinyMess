import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/agenda.dart';
import '../../theme.dart';

const _heure = 60;
const _jour = Evenement.minutesParJour;
const _semaine = 7 * _jour;

String _pluriel(int n, String unite) => '$n $unite${n > 1 ? 's' : ''}';

/// « 09:05 ».
String heureEnTexte(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:'
    '${t.minute.toString().padLeft(2, '0')}';

/// Événement qui a une heure : « 1 h 30 avant », « La veille », « 1 semaine
/// avant »…
String libelleRappel(int minutes) {
  if (minutes == 0) {
    return 'À l\'heure du début';
  }
  if (minutes == _jour) {
    return 'La veille';
  }
  if (minutes % _semaine == 0) {
    return '${_pluriel(minutes ~/ _semaine, 'semaine')} avant';
  }
  final j = minutes ~/ _jour;
  final h = minutes % _jour ~/ _heure;
  final m = minutes % _heure;
  return [
    if (j > 0) _pluriel(j, 'jour'),
    if (h > 0) m == 0 ? '$h h' : '$h h ${m.toString().padLeft(2, '0')}',
    if (h == 0 && m > 0) '$m min',
    'avant',
  ].join(' ');
}

/// Rappel d'un événement sans heure (minutes avant 8 h) : nombre de jours
/// avant, et heure ce jour-là.
({int jours, TimeOfDay heure}) _jourEtHeure(int minutes) {
  final moment = Evenement.minuteMatin - minutes;
  final m = moment % _jour;
  return (
    jours: (m - moment) ~/ _jour,
    heure: TimeOfDay(hour: m ~/ _heure, minute: m % _heure),
  );
}

/// Événement sans heure : « La veille à 18:30 », « Le jour même à 09:00 »…
String libelleRappelJour(int minutes) {
  final (:jours, :heure) = _jourEtHeure(minutes);
  final jour = switch (jours) {
    0 => 'Le jour même',
    1 => 'La veille',
    _ when jours % 7 == 0 => '${_pluriel(jours ~/ 7, 'semaine')} avant',
    _ => '$jours jours avant',
  };
  return '$jour à ${heureEnTexte(heure)}';
}

/// Rappels d'un événement : autant qu'on veut, à ajouter, à modifier (en
/// les touchant) et à retirer un par un.
class ChampRappels extends StatelessWidget {
  const ChampRappels({
    super.key,
    required this.rappels,
    required this.avecHeure,
    required this.onChanged,
  });

  /// Voir [Evenement.rappels].
  final List<int> rappels;

  /// L'événement a-t-il une heure ? Sinon, on choisit le jour et l'heure du
  /// rappel.
  final bool avecHeure;
  final ValueChanged<List<int>> onChanged;

  static const _proposes = [
    0,
    10,
    15,
    30,
    _heure,
    2 * _heure,
    _jour,
    2 * _jour,
    _semaine,
  ];

  String _libelle(int r) => avecHeure ? libelleRappel(r) : libelleRappelJour(r);

  /// Ajoute un rappel au choix, ou remplace [ancien].
  Future<void> _regler(BuildContext context, {int? ancien}) async {
    final r = await showDialog<int>(
      context: context,
      builder: (_) => _ReglageRappel(avecHeure: avecHeure, initial: ancien),
    );
    if (r != null) {
      _remplacer(ancien, r);
    }
  }

  void _remplacer(int? ancien, int nouveau) => onChanged(
    {
      for (final x in rappels)
        if (x != ancien) x,
      nouveau,
    }.toList()..sort(),
  );

  @override
  Widget build(BuildContext context) {
    final p = PaletteOdv.de(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.notifications_outlined, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                rappels.isEmpty
                    ? 'Aucun rappel'
                    : _pluriel(rappels.length, 'rappel'),
                key: const Key('nombre-rappels'),
              ),
            ),
            PopupMenuButton<int?>(
              key: const Key('ajouter-rappel'),
              tooltip: 'Ajouter un rappel',
              icon: const Icon(Icons.add_alert_outlined),
              onSelected: (r) => _remplacer(null, r!),
              itemBuilder: (_) => [
                PopupMenuItem(
                  key: const Key('rappel-autre'),
                  onTap: () => _regler(context),
                  child: Text(
                    avecHeure
                        ? 'Choisir (heures, minutes)…'
                        : 'Choisir le jour et l\'heure…',
                  ),
                ),
                for (final r in _proposes)
                  if ((avecHeure || r >= _jour) && !rappels.contains(r))
                    PopupMenuItem(
                      key: Key('rappel-$r'),
                      value: r,
                      child: Text(_libelle(r)),
                    ),
              ],
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final r in rappels)
              InputChip(
                key: Key('rappel-choisi-$r'),
                label: Text(_libelle(r)),
                tooltip: 'Modifier ce rappel',
                onPressed: () => _regler(context, ancien: r),
                deleteButtonTooltipMessage: 'Retirer ce rappel',
                onDeleted: () => onChanged([
                  for (final x in rappels)
                    if (x != r) x,
                ]),
              ),
          ],
        ),
        Text(
          'Notifications sur téléphone Android, si elles sont activées dans '
          'les préférences.',
          style: TextStyle(fontSize: 12, color: p.texteSecondaire),
        ),
      ],
    );
  }
}

/// Réglage libre d'un rappel : jours, heures et minutes avant le début ; ou,
/// pour un événement sans heure, le jour et l'heure du rappel.
class _ReglageRappel extends StatefulWidget {
  const _ReglageRappel({required this.avecHeure, this.initial});

  final bool avecHeure;
  final int? initial;

  @override
  State<_ReglageRappel> createState() => _ReglageRappelState();
}

class _ReglageRappelState extends State<_ReglageRappel> {
  final _jours = TextEditingController();
  final _heures = TextEditingController();
  final _minutes = TextEditingController();
  TimeOfDay _moment = const TimeOfDay(hour: 8, minute: 0);
  String? _erreur;

  @override
  void initState() {
    super.initState();
    final r = widget.initial;
    if (!widget.avecHeure) {
      final (:jours, :heure) = _jourEtHeure(r ?? _jour);
      _jours.text = '$jours';
      _moment = heure;
    } else if (r != null) {
      _jours.text = '${r ~/ _jour}';
      _heures.text = '${r % _jour ~/ _heure}';
      _minutes.text = '${r % _heure}';
    }
  }

  @override
  void dispose() {
    _jours.dispose();
    _heures.dispose();
    _minutes.dispose();
    super.dispose();
  }

  void _valider() {
    final champs = widget.avecHeure ? [_jours, _heures, _minutes] : [_jours];
    if (champs.every((c) => c.text.isEmpty)) {
      setState(() => _erreur = 'Indiquez un délai');
      return;
    }
    int lire(TextEditingController c) => int.tryParse(c.text) ?? 0;
    final jours = lire(_jours) * _jour;
    final r = widget.avecHeure
        ? jours + lire(_heures) * _heure + lire(_minutes)
        : jours +
              Evenement.minuteMatin -
              _moment.hour * _heure -
              _moment.minute;
    if (r > 366 * _jour) {
      setState(() => _erreur = 'Un an au maximum');
    } else {
      Navigator.pop(context, r);
    }
  }

  Widget _champ(String cle, String libelle, TextEditingController c) =>
      TextField(
        key: Key('delai-$cle'),
        controller: c,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(4),
        ],
        decoration: InputDecoration(labelText: libelle),
        onSubmitted: (_) => _valider(),
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(widget.avecHeure ? 'Me prévenir avant' : 'Me prévenir'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.avecHeure)
          Row(
            children: [
              Expanded(child: _champ('jours', 'Jours', _jours)),
              const SizedBox(width: 8),
              Expanded(child: _champ('heures', 'Heures', _heures)),
              const SizedBox(width: 8),
              Expanded(child: _champ('minutes', 'Minutes', _minutes)),
            ],
          )
        else ...[
          _champ('jours', 'Jours avant (0 : le jour même)', _jours),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('heure-rappel'),
            icon: const Icon(Icons.schedule),
            label: Text('À ${heureEnTexte(_moment)}'),
            onPressed: () async {
              final t = await showTimePicker(
                context: context,
                initialTime: _moment,
              );
              if (t != null && mounted) {
                setState(() => _moment = t);
              }
            },
          ),
        ],
        if (_erreur != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _erreur!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(
        key: const Key('valider-delai'),
        onPressed: _valider,
        child: Text(widget.initial == null ? 'Ajouter' : 'Valider'),
      ),
    ],
  );
}
