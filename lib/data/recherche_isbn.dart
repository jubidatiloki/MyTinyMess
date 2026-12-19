import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/isbn.dart';
import 'notice_bnf.dart';

/// Ce que l'on retrouve d'un livre à partir de son ISBN.
class InfosLivre {
  const InfosLivre({
    required this.isbn,
    required this.titre,
    this.auteur = '',
    this.annee,
    this.genre,
    this.serie,
    this.tome,
  });

  final String isbn;
  final String titre;
  final String auteur;
  final int? annee;
  final String? genre;
  final String? serie;
  final int? tome;
}

/// Première année à 4 chiffres trouvée dans « 2005-03-01 », « DL 2007 »…
int? anneeDans(String? date) {
  final m = RegExp(r'\b(\d{4})\b').firstMatch(date ?? '');
  return m == null ? null : int.parse(m.group(1)!);
}

/// Retrouve titre, auteur… d'un livre à partir de son ISBN.
abstract class RechercheIsbn {
  /// null si l'ISBN est invalide ou le livre introuvable.
  /// Lève une exception si le service ne répond pas (pas d'Internet…).
  Future<InfosLivre?> chercher(String isbn);
}

/// Recherche en ligne, une source après l'autre jusqu'à trouver :
/// catalogue de la BnF (dépôt légal : presque tout ce qui paraît en France,
/// mangas compris), Inventaire, Open Library, puis Google Books (qui refuse
/// souvent les demandes sans clé). Seul l'ISBN est envoyé.
class RechercheIsbnEnLigne implements RechercheIsbn {
  RechercheIsbnEnLigne({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;
  static const _delai = Duration(seconds: 8);

  @override
  Future<InfosLivre?> chercher(String isbn) async {
    final propre = normaliserIsbn(isbn);
    if (propre == null) {
      return null;
    }
    final sources = [_bnf, _inventaire, _openLibrary, _googleBooks];
    Object? erreur;
    var echecs = 0;
    for (final source in sources) {
      try {
        final infos = await source(propre);
        if (infos != null) {
          return infos;
        }
      } catch (e) {
        erreur = e; // on essaie la source suivante
        echecs++;
      }
    }
    // Une source en panne n'empêche pas de conclure « introuvable » : il n'y
    // a un problème de connexion que si aucune n'a répondu.
    if (erreur != null && echecs == sources.length) {
      throw erreur;
    }
    return null;
  }

  Future<String?> _texte(Uri adresse) async {
    final reponse = await _client.get(adresse).timeout(_delai);
    if (reponse.statusCode == 404) {
      return null;
    }
    if (reponse.statusCode != 200) {
      throw http.ClientException('Réponse ${reponse.statusCode}', adresse);
    }
    return utf8.decode(reponse.bodyBytes);
  }

  Future<Map<String, dynamic>?> _json(Uri adresse) async {
    final texte = await _texte(adresse);
    return texte == null ? null : jsonDecode(texte) as Map<String, dynamic>;
  }

  Future<InfosLivre?> _bnf(String isbn) async {
    // Les livres d'avant 2007 n'y sont souvent qu'avec leur ISBN-10.
    final formes = {isbn, versIsbn13(isbn), ?versIsbn10(isbn)};
    final xml = await _texte(
      Uri.https('catalogue.bnf.fr', '/api/SRU', {
        'version': '1.2',
        'operation': 'searchRetrieve',
        'recordSchema': 'unimarcXchange',
        'maximumRecords': '5',
        'query': formes.map((f) => 'bib.isbn adj "$f"').join(' or '),
      }),
    );
    return xml == null ? null : lireNoticeBnf(xml, isbn);
  }

  /// Inventaire (inventaire.io) : édition → œuvre → auteurs et série.
  Future<InfosLivre?> _inventaire(String isbn) async {
    final json = await _json(
      Uri.https('inventaire.io', '/api/entities/by-uris', {
        'uris': 'isbn:${versIsbn13(isbn)}',
        'relatives': 'wdt:P629|wdt:P50|wdt:P179',
        'attributes': 'labels|claims',
      }),
    );
    final entites = (json?['entities'] as Map?) ?? const {};
    Map? entite(Object? uri) => entites[uri] as Map?;
    List valeurs(Map? e, String propriete) =>
        ((e?['claims'] as Map?)?[propriete] as List?) ?? const [];
    String? nom(Map? e) {
      final noms = (e?['labels'] as Map?) ?? const {};
      return (noms['fr'] ??
              noms['en'] ??
              noms['mul'] ??
              noms.values.firstOrNull)
          as String?;
    }

    final edition = entites.values
        .whereType<Map>()
        .where((e) => valeurs(e, 'wdt:P629').isNotEmpty)
        .firstOrNull;
    final titre = valeurs(edition, 'wdt:P1476').firstOrNull as String?;
    if (titre == null || titre.isEmpty) {
      return null;
    }
    final oeuvre = entite(valeurs(edition, 'wdt:P629').first);
    final serie = entite(valeurs(oeuvre, 'wdt:P179').firstOrNull);
    var auteurs = valeurs(oeuvre, 'wdt:P50');
    if (auteurs.isEmpty) {
      auteurs = valeurs(serie, 'wdt:P50');
    }
    const manga = {'wd:Q8274', 'wd:Q21198342'};
    final estManga = [
      for (final e in [oeuvre, serie]) ...[
        ...valeurs(e, 'wdt:P31'),
        ...valeurs(e, 'wdt:P136'),
      ],
    ].any(manga.contains);
    return InfosLivre(
      isbn: isbn,
      titre: titre,
      auteur: [for (final a in auteurs) ?nom(entite(a))].join(', '),
      annee: anneeDans(valeurs(edition, 'wdt:P577').firstOrNull as String?),
      genre: estManga ? 'Manga' : null,
      serie: nom(serie),
      tome: int.tryParse('${valeurs(oeuvre, 'wdt:P1545').firstOrNull}'),
    );
  }

  Future<InfosLivre?> _googleBooks(String isbn) async {
    final json = await _json(
      Uri.https('www.googleapis.com', '/books/v1/volumes', {'q': 'isbn:$isbn'}),
    );
    final items = json?['items'] as List?;
    if (items == null || items.isEmpty) {
      return null;
    }
    final v = (items.first as Map)['volumeInfo'] as Map? ?? {};
    final titre = [
      v['title'] as String? ?? '',
      if (v['subtitle'] != null) v['subtitle'] as String,
    ].where((t) => t.isNotEmpty).join(' : ');
    if (titre.isEmpty) {
      return null;
    }
    return InfosLivre(
      isbn: isbn,
      titre: titre,
      auteur: ((v['authors'] as List?) ?? const []).join(', '),
      annee: anneeDans(v['publishedDate'] as String?),
      genre: ((v['categories'] as List?) ?? const []).firstOrNull as String?,
    );
  }

  Future<InfosLivre?> _openLibrary(String isbn) async {
    final cle = 'ISBN:$isbn';
    final json = await _json(
      Uri.https('openlibrary.org', '/api/books', {
        'bibkeys': cle,
        'format': 'json',
        'jscmd': 'data',
      }),
    );
    final livre = json?[cle] as Map?;
    final titre = livre?['title'] as String?;
    if (livre == null || titre == null || titre.isEmpty) {
      return null;
    }
    final auteurs = [
      for (final a in (livre['authors'] as List?) ?? const [])
        (a as Map)['name'] as String? ?? '',
    ].where((a) => a.isNotEmpty);
    final sujets = (livre['subjects'] as List?) ?? const [];
    return InfosLivre(
      isbn: isbn,
      titre: titre,
      auteur: auteurs.join(', '),
      annee: anneeDans(livre['publish_date'] as String?),
      genre: sujets.isEmpty ? null : (sujets.first as Map)['name'] as String?,
    );
  }
}
