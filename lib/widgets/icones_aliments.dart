import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../state/collection_controller.dart';

/// Icônes dessinées (absentes des icônes Material).
enum DessinAliment { fromage, poisson }

/// Icône et couleur d'une catégorie d'aliments. [dessin] : icône dessinée à
/// la place de [icone] (gardée pour les endroits qui n'acceptent qu'une
/// icône Material).
typedef StyleCategorie = ({
  IconData icone,
  Color couleur,
  DessinAliment? dessin,
});

const _frigo = (
  icone: Icons.kitchen_outlined,
  couleur: Color(0xFF8A9690),
  dessin: null,
);

StyleCategorie _s(IconData icone, int couleur, [DessinAliment? dessin]) =>
    (icone: icone, couleur: Color(couleur), dessin: dessin);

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
  if (a(['plat', 'prepar', 'batch', 'boite', 'tupperware'])) {
    return _s(Icons.takeout_dining_outlined, 0xFFD98C5F);
  }
  if (a(['surgel', 'congel', 'glace'])) {
    return _s(Icons.ac_unit, 0xFF5BB8E8);
  }
  if (a(['fromage'])) {
    return _s(Icons.pie_chart_outline, 0xFFF2C14E, DessinAliment.fromage);
  }
  if (a(['lait', 'yaourt', 'creme', 'beurre'])) {
    return _s(Icons.local_drink_outlined, 0xFF9FC5E8);
  }
  if (a(['oeuf']) || (brut.contains('œuf') && !brut.contains('bœuf'))) {
    return _s(Icons.egg_outlined, 0xFFE8C07D);
  }
  if (a(['poisson', 'fruits de mer', 'crustace', 'mer'])) {
    return _s(Icons.set_meal_outlined, 0xFF4FA3B8, DessinAliment.poisson);
  }
  if (a(['viande', 'charcut', 'volaille', 'boucher'])) {
    return _s(Icons.kebab_dining_outlined, 0xFFD9645A);
  }
  if (a(['fruit', 'legume', 'salade', 'herbe'])) {
    return _s(Icons.eco_outlined, 0xFF6CBF5F);
  }
  if (a(['boisson', 'jus', 'vin', 'biere', 'soda', 'eau'])) {
    return _s(Icons.local_bar_outlined, 0xFFB07CD8);
  }
  if (a(['sucre', 'gateau', 'biscuit', 'dessert', 'chocolat', 'confiserie'])) {
    return _s(Icons.cookie_outlined, 0xFFE88FB0);
  }
  if (a(['condiment', 'sauce', 'epice', 'aromate'])) {
    return _s(Icons.soup_kitchen_outlined, 0xFFE5913A);
  }
  if (a(['epicerie', 'feculent', 'pate', 'riz', 'cereale', 'conserve'])) {
    return _s(Icons.rice_bowl_outlined, 0xFFC9A26B);
  }
  if (a(['pain', 'boulang', 'viennois'])) {
    return _s(Icons.bakery_dining_outlined, 0xFFCF9A5C);
  }
  return _frigo;
}

/// Icône seule (sans la couleur).
IconData iconeCategorie(String? categorie) => styleCategorie(categorie).icone;

/// Icône d'une catégorie d'aliments (dessinée pour le fromage et le
/// poisson).
class IconeCategorie extends StatelessWidget {
  const IconeCategorie(this.categorie, {super.key, this.size, this.color});

  final String? categorie;
  final double? size;

  /// Couleur ; par défaut, celle de la catégorie.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = styleCategorie(categorie);
    final taille = size ?? IconTheme.of(context).size ?? 24;
    final couleur = color ?? style.couleur;
    final dessin = style.dessin;
    if (dessin == null) {
      return Icon(style.icone, size: taille, color: couleur);
    }
    return SizedBox.square(
      dimension: taille,
      child: CustomPaint(
        key: Key('dessin-${dessin.name}'),
        painter: _PeintreAliment(dessin, couleur),
      ),
    );
  }
}

/// Dessins sur une grille de 24 × 24, au trait (comme les icônes
/// « outlined »).
class _PeintreAliment extends CustomPainter {
  const _PeintreAliment(this.dessin, this.couleur);

  final DessinAliment dessin;
  final Color couleur;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final trait = Paint()
      ..color = couleur
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final plein = Paint()
      ..color = couleur
      ..style = PaintingStyle.fill;
    switch (dessin) {
      case DessinAliment.fromage:
        // Part de fromage : dessus en pointe, face avant trouée.
        canvas.drawPath(
          Path()
            ..moveTo(2.5, 12)
            ..lineTo(16, 5.5)
            ..lineTo(21.5, 9)
            ..lineTo(21.5, 18.5)
            ..lineTo(2.5, 18.5)
            ..close(),
          trait,
        );
        canvas.drawLine(const Offset(2.5, 12), const Offset(21.5, 9), trait);
        canvas.drawCircle(const Offset(8.5, 15), 1.4, plein);
        canvas.drawCircle(const Offset(14.5, 13.2), 1.1, plein);
        canvas.drawCircle(const Offset(17.5, 16.3), 1, plein);
      case DessinAliment.poisson:
        // Poisson de profil, tourné vers la gauche.
        canvas.drawPath(
          Path()
            ..moveTo(2, 12)
            ..cubicTo(5, 6.5, 12, 5.5, 16, 10)
            ..lineTo(21.5, 6.5)
            ..lineTo(21.5, 17.5)
            ..lineTo(16, 14)
            ..cubicTo(12, 18.5, 5, 17.5, 2, 12)
            ..close(),
          trait,
        );
        canvas.drawCircle(const Offset(7, 11), 1.2, plein);
        canvas.drawArc(
          const Rect.fromLTWH(9, 8.5, 5, 7),
          -math.pi / 3,
          2 * math.pi / 3,
          false,
          trait..strokeWidth = 1.5,
        );
    }
  }

  @override
  bool shouldRepaint(_PeintreAliment old) =>
      old.dessin != dessin || old.couleur != couleur;
}
