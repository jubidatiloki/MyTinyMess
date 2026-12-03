import 'package:flutter/services.dart';

/// Copie [texte] ; false si l'appareil a refusé.
Future<bool> copierDansPressePapier(String texte) async {
  try {
    await Clipboard.setData(ClipboardData(text: texte));
    return true;
  } catch (_) {
    return false;
  }
}
