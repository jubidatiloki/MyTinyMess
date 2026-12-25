import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

/// D'où vient une photo.
enum SourcePhoto { galerie, appareil }

/// Fait choisir ou prendre une photo ; renvoie un JPEG déjà réduit (null si
/// annulé). Remplaçable dans les tests.
typedef ChoisirPhoto = Future<Uint8List?> Function(SourcePhoto source);

/// Image illisible (format inconnu, fichier abîmé…).
class PhotoIllisible implements Exception {
  const PhotoIllisible();
}

/// Appareil photo proposé seulement sur un téléphone ou une tablette (dans
/// l'application ou le navigateur) : un ordinateur ouvre ses fichiers.
bool get appareilPhotoDisponible =>
    defaultTargetPlatform == TargetPlatform.android ||
    defaultTargetPlatform == TargetPlatform.iOS;

/// Taille maximale d'une photo enregistrée. En ligne, un élément est limité à
/// 1 Mo, et la photo y prend un tiers de place en plus.
const poidsMaxPhoto = 400 * 1024;

Future<Uint8List?> choisirPhotoAppareil(SourcePhoto source) async {
  final fichier = await ImagePicker().pickImage(
    source: source == SourcePhoto.appareil
        ? ImageSource.camera
        : ImageSource.gallery,
    // Première réduction par l'appareil, plus rapide.
    maxWidth: 1600,
    maxHeight: 1600,
  );
  if (fichier == null) {
    return null;
  }
  return compute(reduirePhoto, await fichier.readAsBytes());
}

/// Photo remise à l'endroit, réduite à [poidsMaxPhoto] au plus, en JPEG et
/// sans les informations cachées (lieu, date, appareil).
Uint8List reduirePhoto(Uint8List octets) {
  img.Image? image;
  try {
    image = img.decodeImage(octets);
  } catch (_) {
    image = null;
  }
  if (image == null) {
    throw const PhotoIllisible();
  }
  image = img.bakeOrientation(image);
  for (final (cote, qualite) in const [
    (1200, 82),
    (1200, 65),
    (900, 60),
    (600, 50),
  ]) {
    final trop = image.width > cote || image.height > cote;
    final reduite = !trop
        ? img.Image.from(image)
        : image.width >= image.height
        ? img.copyResize(
            image,
            width: cote,
            interpolation: img.Interpolation.average,
          )
        : img.copyResize(
            image,
            height: cote,
            interpolation: img.Interpolation.average,
          );
    reduite.exif = img.ExifData();
    final jpeg = img.encodeJpg(reduite, quality: qualite);
    if (jpeg.length <= poidsMaxPhoto) {
      return jpeg;
    }
  }
  throw const PhotoIllisible();
}
