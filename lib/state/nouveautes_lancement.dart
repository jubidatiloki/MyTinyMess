import '../data/changelog.dart';
import '../data/cles.dart';
import '../data/depot.dart';
import '../version.dart';
import 'preferences_controller.dart';

/// Dernière version publiée avant la fenêtre des nouveautés : supposée être
/// celle d'un appareil déjà utilisé qui n'a pas encore retenu de version.
const _derniereSansFenetre = '0.31.0';

/// Compare « 0.9.1 » et « 0.10.0 » nombre par nombre.
int comparerVersions(String a, String b) {
  List<int> nombres(String v) => [
    for (final n in v.split('.')) int.tryParse(n) ?? 0,
  ];
  final x = nombres(a);
  final y = nombres(b);
  for (var i = 0; i < x.length || i < y.length; i++) {
    final c = (i < x.length ? x[i] : 0).compareTo(i < y.length ? y[i] : 0);
    if (c != 0) {
      return c;
    }
  }
  return 0;
}

/// Versions à présenter au lancement : celles sorties depuis la dernière
/// utilisée sur cet appareil. Vide si rien n'a changé, ou si l'application
/// vient d'être installée.
///
/// À appeler avant que les autres listes soient chargées : la première
/// ouverture enregistre des valeurs de départ (types de bouteilles…).
Future<List<VersionApp>> nouveautesAuLancement(
  Depot depot,
  PreferencesController preferences, {
  String version = kVersionApp,
  List<VersionApp> historique = historiqueVersions,
}) async {
  var vue = preferences.versionVue;
  if (vue == version) {
    return const [];
  }
  if (vue == null && await _dejaUtilisee(depot)) {
    vue = _derniereSansFenetre;
  }
  final nouvelles = [
    if (vue != null)
      for (final v in historique)
        if (comparerVersions(v.version, vue) > 0 &&
            comparerVersions(v.version, version) <= 0)
          v,
  ];
  // Rien à montrer : on retient tout de suite. Sinon, à la fermeture de la
  // fenêtre.
  if (nouvelles.isEmpty) {
    await preferences.retenirVersion(version);
  }
  return nouvelles;
}

Future<bool> _dejaUtilisee(Depot depot) async {
  for (final cle in clesDonnees) {
    if ((await depot.lire(cle)).isNotEmpty) {
      return true;
    }
  }
  return false;
}
