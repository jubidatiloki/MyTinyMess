/// Copie d'un texte dans le presse-papiers, selon la plateforme : sur le
/// web, avec une méthode de secours quand le navigateur refuse la copie
/// moderne (cas de la version web autonome).
library;

export 'presse_papier_io.dart'
    if (dart.library.js_interop) 'presse_papier_web.dart';
