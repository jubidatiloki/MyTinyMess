import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Ce que l'on retrouve d'un produit alimentaire à partir de son
/// code-barres.
class InfosProduit {
  const InfosProduit({
    required this.code,
    required this.nom,
    this.marque,
    this.contenance,
  });

  final String code;
  final String nom;
  final String? marque;

  /// « 1 L », « 500 g »…
  final String? contenance;
}

/// Code-barres de produit : 8, 12 ou 13 chiffres (EAN-8, UPC-A, EAN-13).
bool estCodeProduit(String code) =>
    RegExp(r'^(\d{8}|\d{12}|\d{13})$').hasMatch(code.trim());

/// Retrouve nom, marque… d'un produit à partir de son code-barres.
abstract class RechercheProduit {
  /// null si le produit est inconnu. Lève une exception si le service ne
  /// répond pas (pas d'Internet…).
  Future<InfosProduit?> chercher(String code);
}

/// Open Food Facts : base libre et gratuite de produits alimentaires.
/// Seul le code-barres est envoyé.
class RechercheProduitOpenFoodFacts implements RechercheProduit {
  RechercheProduitOpenFoodFacts({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;
  static const _delai = Duration(seconds: 10);

  @override
  Future<InfosProduit?> chercher(String code) async {
    final propre = code.trim();
    if (!estCodeProduit(propre)) {
      return null;
    }
    final reponse = await _client
        .get(
          Uri.https('world.openfoodfacts.org', '/api/v2/product/$propre.json', {
            'fields': 'product_name_fr,product_name,brands,quantity',
          }),
          // Le navigateur refuse qu'on change l'identité de l'application.
          headers: kIsWeb ? null : {'User-Agent': 'MyTinyMess/1.0 (Flutter)'},
        )
        .timeout(_delai);
    if (reponse.statusCode == 404) {
      return null;
    }
    if (reponse.statusCode != 200) {
      throw http.ClientException(
        'Réponse ${reponse.statusCode}',
        reponse.request?.url,
      );
    }
    return lireProduitOpenFoodFacts(
      propre,
      jsonDecode(utf8.decode(reponse.bodyBytes)) as Map<String, dynamic>,
    );
  }
}

/// Réponse d'Open Food Facts → produit (null si inconnu ou sans nom).
InfosProduit? lireProduitOpenFoodFacts(String code, Map<String, dynamic> json) {
  final produit = json['product'];
  if (json['status'] != 1 || produit is! Map) {
    return null;
  }
  String? texte(String cle) {
    final v = produit[cle];
    return v is String && v.trim().isNotEmpty ? v.trim() : null;
  }

  final nom = texte('product_name_fr') ?? texte('product_name');
  if (nom == null) {
    return null;
  }
  return InfosProduit(
    code: code,
    nom: nom,
    // « Lactel, Lactalis » : la première marque suffit.
    marque: texte('brands')?.split(',').first.trim(),
    contenance: texte('quantity'),
  );
}
