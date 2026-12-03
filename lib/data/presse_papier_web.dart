import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Copie [texte] ; false si le navigateur a refusé.
///
/// D'abord l'ancienne méthode (zone de texte cachée + « copier »), qui
/// fonctionne dans plus de navigateurs et n'a besoin d'aucune autorisation ;
/// puis, si elle échoue, l'API moderne du presse-papiers. (Flutter n'essaie
/// que la seconde, souvent refusée : « Write permission denied ».)
Future<bool> copierDansPressePapier(String texte) async {
  if (_copieAncienne(texte)) {
    return true;
  }
  try {
    await web.window.navigator.clipboard.writeText(texte).toDart;
    return true;
  } catch (_) {
    return false;
  }
}

bool _copieAncienne(String texte) {
  final corps = web.document.body;
  if (corps == null) {
    return false;
  }
  final actif = web.document.activeElement;
  final zone = web.HTMLTextAreaElement()
    ..value = texte
    ..readOnly = true;
  zone.style
    ..position = 'fixed'
    ..top = '0'
    ..left = '0'
    ..opacity = '0';
  corps.append(zone);
  try {
    zone
      ..focus()
      ..select();
    return web.document.execCommand('copy');
  } catch (_) {
    return false;
  } finally {
    zone.remove();
    // Le focus revient où il était (champ de saisie de Flutter).
    if (actif != null) {
      (actif as web.HTMLElement).focus();
    }
  }
}
