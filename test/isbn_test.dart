import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:my_tiny_mess/data/recherche_isbn.dart';
import 'package:my_tiny_mess/models/isbn.dart';

/// Réponse « aucun livre » de chaque service.
http.Response _rien(http.BaseRequest r) =>
    r.url.host == 'catalogue.bnf.fr' ? _bnf('') : http.Response('{}', 200);

http.Response _bnf(String zones) => http.Response.bytes(
  utf8.encode(
    '<srw:searchRetrieveResponse xmlns:srw="http://www.loc.gov/zing/srw/" '
    'xmlns:mxc="info:lc/xmlns/marcxchange-v2"><srw:records>'
    '${zones.isEmpty ? '' : '<srw:record><srw:recordData><mxc:record>$zones'
              '</mxc:record></srw:recordData></srw:record>'}'
    '</srw:records></srw:searchRetrieveResponse>',
  ),
  200,
);

/// Zone UNIMARC : _zone('200', 'aNaruto|h1').
String _zone(String code, String champs) =>
    '<mxc:datafield tag="$code">'
    '${[for (final c in champs.split('|')) '<mxc:subfield code="${c[0]}">${c.substring(1)}</mxc:subfield>'].join()}'
    '</mxc:datafield>';

void main() {
  group('ISBN', () {
    test('normalisation et clé de contrôle', () {
      expect(normaliserIsbn('978-0-306-40615-7'), '9780306406157');
      expect(normaliserIsbn(' 9780306406157 '), '9780306406157');
      expect(normaliserIsbn('9780306406158'), isNull); // mauvaise clé
      expect(normaliserIsbn('0-306-40615-2'), '0306406152');
      expect(normaliserIsbn('080442957x'), '080442957X');
      expect(normaliserIsbn('12345'), isNull);
    });

    test('ISBN-10 vers ISBN-13 et code-barres de livre', () {
      expect(versIsbn13('0306406152'), '9780306406157');
      expect(versIsbn13('9780306406157'), '9780306406157');
      expect(estCodeBarresLivre('9780306406157'), isTrue);
      expect(versIsbn10('9782070360024'), '2070360024');
      expect(versIsbn10('9780804429573'), '080442957X');
      expect(versIsbn10('9791032702055'), isNull);
      // Code-barres valide mais pas un livre (ne commence pas par 978/979).
      expect(estCodeBarresLivre('4006381333931'), isFalse);
    });
  });

  group('Recherche en ligne', () {
    http.Response json(Object corps) => http.Response.bytes(
      utf8.encode(jsonEncode(corps)),
      200,
      headers: {'content-type': 'application/json'},
    );

    Future<InfosLivre?> parBnf(String isbn, List<String> zones) =>
        RechercheIsbnEnLigne(
          client: MockClient((r) async => _bnf(zones.join())),
        ).chercher(isbn);

    test('BnF : manga avec série et tome, cherché aussi en ISBN-10', () async {
      final appels = <Uri>[];
      final infos = await RechercheIsbnEnLigne(
        client: MockClient((r) async {
          appels.add(r.url);
          return _bnf(
            [
              _zone('101', 'afre|cjpn'),
              _zone('200', 'aNaruto|bTexte imprimé|h1|fMasashi Kishimoto'),
              _zone('210', 'aBruxelles|cKana|d2002'),
              _zone('461', 'tNaruto|v1'),
              _zone('608', 'aBandes dessinées'),
              _zone('700', 'aKishimoto|bMasashi|4070'),
              _zone('702', 'aChollet|bSylvain|4730'),
            ].join(),
          );
        }),
      ).chercher('9782871294146');
      expect(infos!.titre, 'Naruto, tome 1');
      expect(infos.auteur, 'Masashi Kishimoto'); // pas le traducteur
      expect(infos.annee, 2002);
      expect(infos.genre, 'Manga');
      expect(infos.serie, 'Naruto');
      expect(infos.tome, 1);
      expect(
        appels.single.queryParameters['query'],
        'bib.isbn adj "9782871294146" or bib.isbn adj "2871294143"',
      );
    });

    test('BnF : bande dessinée, dessinateur compris', () async {
      final infos = await parBnf('9782205049657', [
        _zone('101', 'afre'),
        _zone('200', 'aQuelque part entre les ombres'),
        _zone('461', 'tBlacksad.|v1'),
        _zone('105', 'a    t   00 a '),
        _zone('700', 'aDíaz Canales|bJuan|4070'),
        _zone('702', 'aGuarnido|bJuanjo|4440'),
      ]);
      expect(infos!.titre, 'Quelque part entre les ombres');
      expect(infos.auteur, 'Juan Díaz Canales, Juanjo Guarnido');
      expect(infos.genre, 'Bande dessinée');
      expect(infos.serie, 'Blacksad');
      expect(infos.tome, 1);
    });

    test('BnF : roman sans série, sous-titre et caractères cachés', () async {
      final infos = await parBnf('9782070360024', [
        _zone('200', 'a\u0098L\'\u009cÉtranger|eroman'),
        _zone('214', 'dDL 2018'),
        _zone('105', 'a    z   00 a '),
        _zone('700', 'aCamus|bAlbert|4070'),
      ]);
      expect(infos!.titre, 'L\'Étranger : roman');
      expect(infos.annee, 2018);
      expect(infos.genre, 'Roman');
      expect(infos.serie, isNull);
      expect(infos.tome, isNull);
    });

    test('Inventaire : auteur et série liés au livre', () async {
      final infos = await RechercheIsbnEnLigne(
        client: MockClient((r) async {
          if (r.url.host != 'inventaire.io') {
            return _rien(r);
          }
          expect(r.url.queryParameters['uris'], 'isbn:9782820338433');
          return json({
            'entities': {
              'inv:1': {
                'claims': {
                  'wdt:P1476': ['We Never Learn Tome 13'],
                  'wdt:P577': ['2020'],
                  'wdt:P629': ['inv:2'],
                },
              },
              'inv:2': {
                'claims': {
                  'wdt:P179': ['wd:S'],
                  'wdt:P1545': ['13'],
                },
              },
              'wd:S': {
                'labels': {'fr': 'We Never Learn'},
                'claims': {
                  'wdt:P31': ['wd:Q21198342'],
                  'wdt:P50': ['wd:A'],
                },
              },
              'wd:A': {
                'labels': {'ja': '筒井大志', 'fr': 'Taishi Tsutsui'},
              },
            },
          });
        }),
      ).chercher('9782820338433');
      expect(infos!.titre, 'We Never Learn Tome 13');
      expect(infos.auteur, 'Taishi Tsutsui');
      expect(infos.annee, 2020);
      expect(infos.genre, 'Manga');
      expect(infos.serie, 'We Never Learn');
      expect(infos.tome, 13);
    });

    test('une source en panne : « introuvable », pas une erreur', () async {
      final recherche = RechercheIsbnEnLigne(
        client: MockClient(
          (r) async => r.url.host == 'www.googleapis.com'
              ? http.Response('quota', 429)
              : _rien(r),
        ),
      );
      expect(await recherche.chercher('9780306406157'), isNull);
    });

    test('Google Books trouve le livre', () async {
      final appels = <Uri>[];
      final recherche = RechercheIsbnEnLigne(
        client: MockClient((r) async {
          if (r.url.host != 'www.googleapis.com') {
            return _rien(r);
          }
          appels.add(r.url);
          return json({
            'items': [
              {
                'volumeInfo': {
                  'title': 'Le Petit Prince',
                  'authors': ['Antoine de Saint-Exupéry'],
                  'publishedDate': '1999-01-04',
                  'categories': ['Fiction'],
                },
              },
            ],
          });
        }),
      );
      final infos = await recherche.chercher('978-0-306-40615-7');
      expect(infos!.titre, 'Le Petit Prince');
      expect(infos.auteur, 'Antoine de Saint-Exupéry');
      expect(infos.annee, 1999);
      expect(infos.genre, 'Fiction');
      expect(appels.single.host, 'www.googleapis.com');
      expect(appels.single.queryParameters['q'], 'isbn:9780306406157');
    });

    test('rien à la BnF ni chez Inventaire : Open Library', () async {
      final recherche = RechercheIsbnEnLigne(
        client: MockClient((r) async {
          if (r.url.host != 'openlibrary.org') {
            return _rien(r);
          }
          return json({
            'ISBN:9780306406157': {
              'title': 'Dune',
              'authors': [
                {'name': 'Frank Herbert'},
              ],
              'publish_date': 'mars 1965',
            },
          });
        }),
      );
      final infos = await recherche.chercher('9780306406157');
      expect(infos!.titre, 'Dune');
      expect(infos.auteur, 'Frank Herbert');
      expect(infos.annee, 1965);
    });

    test('introuvable partout : null ; ISBN invalide : aucun appel', () async {
      var appels = 0;
      final recherche = RechercheIsbnEnLigne(
        client: MockClient((r) async {
          appels++;
          return _rien(r);
        }),
      );
      expect(await recherche.chercher('9780306406157'), isNull);
      expect(appels, 4);
      expect(await recherche.chercher('123'), isNull);
      expect(appels, 4);
    });

    test('pas de connexion : erreur signalée', () async {
      final recherche = RechercheIsbnEnLigne(
        client: MockClient(
          (r) async => throw http.ClientException('hors ligne'),
        ),
      );
      expect(recherche.chercher('9780306406157'), throwsA(isA<Exception>()));
    });
  });
}
