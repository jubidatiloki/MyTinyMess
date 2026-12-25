import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/photos.dart';
import '../../models/recette.dart';
import '../../state/recettes_controller.dart';
import 'actions_repas.dart';

typedef _Dessin = ({IconData icone, Color clair, Color fonce});

const _boisson = (
  icone: Icons.local_drink,
  clair: Color(0xFF3F8FA8),
  fonce: Color(0xFF153B48),
);
const _dessert = (
  icone: Icons.cake,
  clair: Color(0xFFB5677F),
  fonce: Color(0xFF482130),
);
const _legumes = (
  icone: Icons.eco,
  clair: Color(0xFF5E9B55),
  fonce: Color(0xFF203C1D),
);
const _plat = (
  icone: Icons.restaurant,
  clair: Color(0xFFB07A45),
  fonce: Color(0xFF452C14),
);

/// Dessin selon le nom de la recette, du plus précis au plus général.
const _dessins = <(String, _Dessin)>[
  (
    'gateau crepe tarte+pomme clafoutis mousse perdu fruit yaourt+coupe '
        'riz+lait compote biscuit cookie brownie flan glace creme+brulee cake '
        'dessert muffin',
    _dessert,
  ),
  (
    'soupe veloute gaspacho potage bouillon soup',
    (
      icone: Icons.soup_kitchen,
      clair: Color(0xFFC9803A),
      fonce: Color(0xFF4F2C0F),
    ),
  ),
  (
    'pizza quiche tarte',
    (
      icone: Icons.local_pizza,
      clair: Color(0xFFC0603F),
      fonce: Color(0xFF4A1F12),
    ),
  ),
  (
    'burger croque sandwich fajitas wrap',
    (
      icone: Icons.lunch_dining,
      clair: Color(0xFFB98A3A),
      fonce: Color(0xFF473210),
    ),
  ),
  (
    'pate spaghetti lasagne nouille wok crozet croziflette pasta noodle',
    (
      icone: Icons.ramen_dining,
      clair: Color(0xFFC79A45),
      fonce: Color(0xFF4C3812),
    ),
  ),
  (
    'saumon cabillaud thon poisson moule crevette fish salmon prawn',
    (icone: Icons.set_meal, clair: Color(0xFF4C84A6), fonce: Color(0xFF183244)),
  ),
  (
    'riz risotto curry taboule couscous bol rice',
    (
      icone: Icons.rice_bowl,
      clair: Color(0xFF8B8F4A),
      fonce: Color(0xFF343617),
    ),
  ),
  (
    'oeuf omelette egg',
    (icone: Icons.egg_alt, clair: Color(0xFFCFA03C), fonce: Color(0xFF4F3A0F)),
  ),
  (
    'poulet boeuf veau filet tajine moussaka hachis blanquette chicken beef '
        'pork lamb',
    (
      icone: Icons.outdoor_grill,
      clair: Color(0xFFA8553F),
      fonce: Color(0xFF3F1C13),
    ),
  ),
  ('salade legume ratatouille salad', _legumes),
];

final _motsDessins = [
  for (final (mots, dessin) in _dessins)
    (
      [for (final m in mots.split(' ')) motsCles(m.replaceAll('+', ' '))],
      dessin,
    ),
];

_Dessin _dessinDe(Recette r) {
  if (r.styles.contains(StyleRecette.boisson)) {
    return _boisson;
  }
  final mots = motsCles(r.nom);
  for (final (listes, dessin) in _motsDessins) {
    if (listes.any((l) => l.every(mots.contains))) {
      return dessin;
    }
  }
  if (r.styles.contains(StyleRecette.aperitif)) {
    return (icone: Icons.tapas, clair: _plat.clair, fonce: _plat.fonce);
  }
  return r.styles.contains(StyleRecette.vegetarien) ? _legumes : _plat;
}

/// Image d'une recette : photo ajoutée, sinon photo en ligne, sinon un
/// dessin selon le type de plat. Remplit la place disponible.
class ImageRecette extends StatelessWidget {
  const ImageRecette({
    super.key,
    required this.recette,
    this.octets,
    this.petite = false,
  });

  final Recette recette;

  /// Photo ajoutée par l'utilisateur.
  final Uint8List? octets;

  /// Vignette de liste : image en petite taille.
  final bool petite;

  @override
  Widget build(BuildContext context) {
    final d = _dessinDe(recette);
    final dessin = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [d.clair, d.fonce],
        ),
      ),
      child: Center(
        child: Icon(
          d.icone,
          size: petite ? 22 : 96,
          color: petite ? Colors.white : Colors.white30,
        ),
      ),
    );
    final photo = octets;
    if (photo != null) {
      return Image.memory(
        photo,
        key: Key('photo-${recette.id}'),
        fit: BoxFit.cover,
        gaplessPlayback: true,
        cacheWidth: petite ? 160 : null,
        semanticLabel: 'Photo : ${recette.nom}',
        errorBuilder: (_, _, _) => dessin,
      );
    }
    final adresse = recette.image;
    if (adresse != null && adresse.startsWith('https://')) {
      return Image.network(
        petite && adresse.contains('themealdb.com')
            ? '$adresse/small'
            : adresse,
        fit: BoxFit.cover,
        semanticLabel: 'Photo : ${recette.nom}',
        loadingBuilder: (_, image, progres) => progres == null ? image : dessin,
        errorBuilder: (_, _, _) => dessin,
      );
    }
    return dessin;
  }
}

/// Petite image carrée au début d'une ligne de liste.
class VignetteRecette extends StatelessWidget {
  const VignetteRecette({
    super.key,
    required this.recettes,
    required this.recette,
  });

  final RecettesController recettes;
  final Recette recette;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(10),
    child: SizedBox(
      width: 44,
      height: 44,
      child: ImageRecette(
        recette: recette,
        octets: recettes.photo(recette.id),
        petite: true,
      ),
    ),
  );
}

/// Grande image en haut d'une fiche ou d'un formulaire, avec le bouton pour
/// ajouter ou changer la photo ([onModifier] null : pas de bouton).
class GrandePhotoRecette extends StatelessWidget {
  const GrandePhotoRecette({
    super.key,
    required this.recette,
    required this.octets,
    this.onModifier,
  });

  final Recette recette;
  final Uint8List? octets;
  final VoidCallback? onModifier;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: SizedBox(
      height: 220,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ImageRecette(recette: recette, octets: octets),
          if (onModifier != null)
            Positioned(
              right: 10,
              bottom: 10,
              child: FilledButton.icon(
                key: const Key('photo-recette'),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.black54,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                label: Text(
                  octets == null ? 'Ajouter une photo' : 'Changer la photo',
                ),
                onPressed: onModifier,
              ),
            ),
        ],
      ),
    ),
  );
}

enum _Choix { appareil, galerie, retirer }

/// Demande une photo (appareil ou galerie), ou de la retirer. [onPhoto]
/// reçoit la nouvelle photo, ou null pour la retirer ; il n'est pas appelé si
/// l'utilisateur annule.
Future<void> demanderPhoto(
  BuildContext context, {
  required ChoisirPhoto choisir,
  required bool dejaPhoto,
  required ValueChanged<Uint8List?> onPhoto,
}) async {
  final choix = await showModalBottomSheet<_Choix>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (appareilPhotoDisponible)
            ListTile(
              key: const Key('photo-appareil'),
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Prendre une photo'),
              onTap: () => Navigator.pop(context, _Choix.appareil),
            ),
          ListTile(
            key: const Key('photo-galerie'),
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choisir dans la galerie'),
            onTap: () => Navigator.pop(context, _Choix.galerie),
          ),
          if (dejaPhoto)
            ListTile(
              key: const Key('photo-retirer'),
              leading: const Icon(Icons.delete_outline),
              title: const Text('Retirer la photo'),
              onTap: () => Navigator.pop(context, _Choix.retirer),
            ),
        ],
      ),
    ),
  );
  if (choix == null) {
    return;
  }
  if (choix == _Choix.retirer) {
    onPhoto(null);
    return;
  }
  String? erreur;
  try {
    final octets = await choisir(
      choix == _Choix.appareil ? SourcePhoto.appareil : SourcePhoto.galerie,
    );
    if (octets != null) {
      onPhoto(octets);
    }
  } on PhotoIllisible {
    erreur = 'Cette image ne peut pas être lue. Essayez-en une autre.';
  } on PlatformException catch (e) {
    erreur = e.code.contains('denied')
        ? 'L\'accès à l\'appareil photo est refusé. Vous pouvez l\'autoriser '
              'dans les réglages du téléphone (Applications › My Tiny Mess).'
        : 'La photo n\'a pas pu être ouverte.';
  }
  if (erreur != null && context.mounted) {
    await informer(context, erreur);
  }
}
