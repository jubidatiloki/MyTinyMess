import 'plateforme_web.dart' if (dart.library.io) 'plateforme_io.dart' as p;

/// Vraie application Android (et non le navigateur ou les tests, où la
/// plateforme « Android » n'est que simulée).
bool get estVraiAndroid => p.estAndroid;
