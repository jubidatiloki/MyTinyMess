import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../version.dart';
import 'depot.dart';

/// Marque d'un fichier de sauvegarde de l'application.
const _application = 'My Tiny Mess';

/// Fichier de sauvegarde : toutes les listes de [cles], lisibles (JSON).
Future<Uint8List> exporterDonnees(
  Depot depot,
  List<String> cles, {
  DateTime? le,
}) async {
  final donnees = <String, Object>{};
  for (final c in cles) {
    final liste = await depot.lire(c);
    if (liste.isNotEmpty) {
      donnees[c] = liste;
    }
  }
  final texte = const JsonEncoder.withIndent('  ').convert({
    'application': _application,
    'version': kVersionApp,
    'date': (le ?? DateTime.now()).toIso8601String(),
    'donnees': donnees,
  });
  return Uint8List.fromList(utf8.encode(texte));
}

/// Fichier illisible ou d'une autre application.
class SauvegardeInvalide implements Exception {
  const SauvegardeInvalide(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Contenu d'un fichier de sauvegarde (vérifié, pas encore appliqué).
class ContenuSauvegarde {
  const ContenuSauvegarde({required this.date, required this.donnees});

  final DateTime? date;
  final Map<String, List<Map<String, dynamic>>> donnees;

  int get nombreElements => donnees.values.fold(0, (s, l) => s + l.length);
}

/// Lit un fichier de sauvegarde ; seules les clés connues ([cles]) sont
/// gardées.
ContenuSauvegarde lireSauvegarde(Uint8List octets, List<String> cles) {
  final Object? json;
  try {
    json = jsonDecode(utf8.decode(octets));
  } catch (_) {
    throw const SauvegardeInvalide('Ce fichier n\'est pas une sauvegarde.');
  }
  if (json is! Map ||
      json['application'] != _application ||
      json['donnees'] is! Map) {
    throw const SauvegardeInvalide(
      'Ce fichier n\'est pas une sauvegarde de My Tiny Mess.',
    );
  }
  final donnees = <String, List<Map<String, dynamic>>>{};
  final brut = json['donnees'] as Map;
  for (final c in cles) {
    final liste = brut[c];
    if (liste is List) {
      donnees[c] = [
        for (final e in liste)
          if (e is Map) e.cast<String, dynamic>(),
      ];
    }
  }
  return ContenuSauvegarde(
    date: DateTime.tryParse(json['date'] as String? ?? ''),
    donnees: donnees,
  );
}

/// Remplace les données de l'appareil par celles de la sauvegarde. Les
/// listes absentes du fichier sont vidées (le fichier fait foi).
Future<void> appliquerSauvegarde(
  Depot depot,
  ContenuSauvegarde contenu,
  List<String> cles,
) async {
  for (final c in cles) {
    await depot.ecrire(c, contenu.donnees[c] ?? const []);
  }
}

/// Enregistre des octets dans un fichier choisi par l'utilisateur
/// (téléchargement sur le web). Renvoie false si annulé.
typedef EnregistrerFichier =
    Future<bool> Function(String nom, Uint8List octets);

/// Fait choisir un fichier et renvoie son contenu (null si annulé).
typedef ChoisirFichier = Future<Uint8List?> Function();

Future<bool> enregistrerFichier(String nom, Uint8List octets) async {
  final uri = await FilePicker.saveFile(
    fileName: nom,
    bytes: octets,
    mimeType: 'application/json',
    dialogTitle: 'Enregistrer la sauvegarde',
  );
  return uri != null;
}

Future<Uint8List?> choisirFichier() async {
  final f = await FilePicker.pickFile(
    dialogTitle: 'Choisir une sauvegarde',
    type: FileType.custom,
    allowedExtensions: const ['json'],
  );
  return f?.readAsBytes();
}

/// Ce dont l'écran des préférences a besoin pour sauvegarder et restaurer.
class Sauvegarde {
  const Sauvegarde({
    required this.depot,
    required this.cles,
    required this.recharger,
    this.enregistrer = enregistrerFichier,
    this.choisir = choisirFichier,
  });

  final Depot depot;
  final List<String> cles;

  /// Relit toutes les listes après une restauration.
  final Future<void> Function() recharger;
  final EnregistrerFichier enregistrer;
  final ChoisirFichier choisir;
}
