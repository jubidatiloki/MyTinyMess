import 'package:flutter/material.dart';

import '../state/collection_controller.dart';

/// Icône et couleur d'une catégorie d'aliments.
typedef StyleCategorie = ({IconData icone, Color couleur});

const _frigo = (icone: Icons.kitchen_outlined, couleur: Color(0xFF8A9690));

/// Icône et couleur d'une catégorie d'aliments, d'après les mots de son nom :
/// marche aussi pour les catégories créées par l'utilisateur (« Légumes du
/// jardin »…). Sans correspondance : le frigo, en gris.
StyleCategorie styleCategorie(String? categorie) {
  final n = normaliser(categorie ?? '');
  bool a(List<String> mots) => mots.any(n.contains);
  // « œ » devient « o » une fois normalisé : on lit aussi le nom brut.
  final brut = (categorie ?? '').toLowerCase();
  if (n.isEmpty) {
    return _frigo;
  }
  if (a(['surgel', 'congel', 'glace'])) {
    return (icone: Icons.ac_unit, couleur: const Color(0xFF5BB8E8));
  }
  if (a(['fromage'])) {
    return (icone: Icons.pie_chart_outline, couleur: const Color(0xFFF2C14E));
  }
  if (a(['lait', 'yaourt', 'creme', 'beurre'])) {
    return (
      icone: Icons.local_drink_outlined,
      couleur: const Color(0xFF9FC5E8),
    );
  }
  if (a(['oeuf']) || (brut.contains('œuf') && !brut.contains('bœuf'))) {
    return (icone: Icons.egg_outlined, couleur: const Color(0xFFE8C07D));
  }
  if (a(['poisson', 'fruits de mer', 'crustace', 'mer'])) {
    return (icone: Icons.set_meal_outlined, couleur: const Color(0xFF4FA3B8));
  }
  if (a(['viande', 'charcut', 'volaille', 'boucher'])) {
    return (
      icone: Icons.kebab_dining_outlined,
      couleur: const Color(0xFFD9645A),
    );
  }
  if (a(['fruit', 'legume', 'salade', 'herbe'])) {
    return (icone: Icons.eco_outlined, couleur: const Color(0xFF6CBF5F));
  }
  if (a(['boisson', 'jus', 'vin', 'biere', 'soda', 'eau'])) {
    return (icone: Icons.local_bar_outlined, couleur: const Color(0xFFB07CD8));
  }
  if (a(['sucre', 'gateau', 'biscuit', 'dessert', 'chocolat', 'confiserie'])) {
    return (icone: Icons.cookie_outlined, couleur: const Color(0xFFE88FB0));
  }
  if (a(['condiment', 'sauce', 'epice', 'aromate'])) {
    return (
      icone: Icons.soup_kitchen_outlined,
      couleur: const Color(0xFFE5913A),
    );
  }
  if (a(['epicerie', 'feculent', 'pate', 'riz', 'cereale', 'conserve'])) {
    return (icone: Icons.rice_bowl_outlined, couleur: const Color(0xFFC9A26B));
  }
  if (a(['pain', 'boulang', 'viennois'])) {
    return (
      icone: Icons.bakery_dining_outlined,
      couleur: const Color(0xFFCF9A5C),
    );
  }
  return _frigo;
}

/// Icône seule (sans la couleur).
IconData iconeCategorie(String? categorie) => styleCategorie(categorie).icone;
