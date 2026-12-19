import 'package:xml/xml.dart';

import '../models/genre.dart';
import 'recherche_isbn.dart';

/// Lit une réponse du catalogue de la BnF (format UNIMARC) : la première
/// notice qui a un titre, null s'il n'y en a pas.
///
/// Zones utiles : 200 titre, 210 / 214 édition, 461 série, 105 codes,
/// 608 forme, 676 Dewey, 700 à 702 personnes, 101 langues.
InfosLivre? lireNoticeBnf(String xml, String isbn) {
  for (final notice in XmlDocument.parse(
    xml,
  ).findAllElements('record', namespace: '*')) {
    final infos = _Notice(notice).infos(isbn);
    if (infos != null) {
      return infos;
    }
  }
  return null;
}

class _Notice {
  _Notice(this._notice);

  final XmlElement _notice;

  Iterable<XmlElement> _zones(Set<String> codes) => _notice
      .findAllElements('datafield', namespace: '*')
      .where((z) => codes.contains(z.getAttribute('tag')));

  static List<String> _valeurs(XmlElement zone, String code) => [
    for (final s in zone.findElements('subfield', namespace: '*'))
      if (s.getAttribute('code') == code && _propre(s.innerText).isNotEmpty)
        _propre(s.innerText),
  ];

  /// Premier sous-champ [code] des zones [zones].
  String? _premier(Set<String> zones, String code) =>
      _zones(zones).expand((z) => _valeurs(z, code)).firstOrNull;

  /// Sans les caractères invisibles (qui entourent les articles pour le
  /// classement) ni le point final de « Blacksad. » (gardé
  /// après une initiale : « J. K. »).
  static String _propre(String t) => t
      .replaceAll(RegExp('[\u0080-\u009F]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .replaceFirst(RegExp(r'(?<!\.|\b[A-Z])\.$'), '');

  static int? _nombre(String? t) =>
      int.tryParse(RegExp(r'\d+').firstMatch(t ?? '')?[0] ?? '');

  InfosLivre? infos(String isbn) {
    final principal = _premier({'200'}, 'a');
    if (principal == null) {
      return null;
    }
    final volume = _premier({'200'}, 'h');
    final suite = _premier({'200'}, 'i');
    final sousTitre = _premier({'200'}, 'e');
    final tome = _nombre(_premier({'461'}, 'v')) ?? _nombre(volume);
    final bd = _estBd;
    return InfosLivre(
      isbn: isbn,
      titre: [
        volume == null
            ? principal
            : '$principal, ${_nombre(volume) == null ? volume : 'tome $volume'}',
        ?suite,
        ?sousTitre,
      ].join(' : '),
      auteur: _auteurs(bd),
      annee: anneeDans(_premier({'210', '214'}, 'd')),
      genre: _genre(bd),
      serie: _premier({'461'}, 't') ?? (tome == null ? null : principal),
      tome: tome,
    );
  }

  /// Auteurs, plus les dessinateurs pour une bande dessinée ; ni les
  /// traducteurs ni les préfaciers.
  String _auteurs(bool bd) {
    final noms = <String>{};
    for (final z in _zones({'700', '701', '702'})) {
      final role = _valeurs(z, '4');
      final retenu =
          z.getAttribute('tag') == '700' ||
          role.contains('070') ||
          (bd && role.contains('440'));
      final nom = [
        ..._valeurs(z, 'b').take(1),
        ..._valeurs(z, 'a').take(1),
      ].join(' ');
      if (retenu && nom.isNotEmpty) {
        noms.add(nom);
      }
    }
    return noms.isEmpty ? _premier({'200'}, 'f') ?? '' : noms.join(', ');
  }

  /// Zone 105, codée par position : 4 à 7 = nature du contenu (« t » : bande
  /// dessinée), 11 = genre littéraire (« a » : roman…).
  String get _codes => _zones({'105'})
      .expand((z) => z.findElements('subfield', namespace: '*'))
      .map((s) => s.innerText)
      .firstWhere((t) => t.length >= 12, orElse: () => ' ' * 12);

  bool get _estBd =>
      _codes.substring(4, 8).contains('t') ||
      (_premier({'676'}, 'a') ?? '').startsWith('741.5') ||
      _zones({'608'})
          .expand((z) => _valeurs(z, 'a'))
          .any((f) => f.toLowerCase().startsWith('bandes dessin'));

  String? _genre(bool bd) {
    if (bd) {
      final japonais = _zones({'101'})
          .expand((z) => [..._valeurs(z, 'a'), ..._valeurs(z, 'c')])
          .contains('jpn');
      return japonais ? 'Manga' : 'Bande dessinée';
    }
    for (final forme in _zones({'608'}).expand((z) => _valeurs(z, 'a'))) {
      final genre = genreDepuis(forme);
      if (genre != null && genre != genreAutre) {
        return genre;
      }
    }
    return switch (_codes[11]) {
      'a' || 'f' => 'Roman', // f : nouvelles
      'b' => 'Théâtre',
      'c' => 'Essai',
      'g' => 'Poésie',
      _ => null,
    };
  }
}
