import 'package:flutter/foundation.dart';
import 'package:flutter_contacts/flutter_contacts.dart';

import '../models/dates_annuelles.dart';

/// Ce que l'on reprend d'un contact du téléphone pour l'annuaire.
class ContactChoisi {
  const ContactChoisi({
    required this.nom,
    this.telephone,
    this.email,
    this.lieu,
    this.anniversaire,
  });

  final String nom;
  final String? telephone;
  final String? email;

  /// Adresse postale, sur une ligne.
  final String? lieu;
  final Anniversaire? anniversaire;
}

/// L'accès aux contacts a été refusé.
class AccesContactsRefuse implements Exception {
  const AccesContactsRefuse();
}

/// Ouvre la liste des contacts du téléphone et renvoie celui choisi (null
/// si on abandonne). Remplaçable dans les tests.
typedef ChoisirContact = Future<ContactChoisi?> Function();

/// Les contacts ne sont accessibles que dans l'application Android.
bool get contactsDisponibles =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// Choix réel d'un contact (Android) : demande l'autorisation de lire les
/// contacts, puis ouvre le sélecteur du téléphone. Rien n'est envoyé
/// ailleurs : seul le contact choisi est repris.
Future<ContactChoisi?> choisirContactTelephone() async {
  final statut = await FlutterContacts.permissions.request(PermissionType.read);
  if (statut != PermissionStatus.granted &&
      statut != PermissionStatus.limited) {
    throw const AccesContactsRefuse();
  }
  final c = await FlutterContacts.native.showPicker(
    properties: {
      ContactProperty.name,
      ContactProperty.phone,
      ContactProperty.email,
      ContactProperty.address,
      ContactProperty.event,
    },
  );
  if (c == null) {
    return null;
  }
  final naissance = c.events
      .where((e) => e.label.label == EventLabel.birthday)
      .firstOrNull;
  final adresse = c.addresses.firstOrNull;
  final lieu =
      adresse?.formatted ??
      [
        adresse?.street,
        adresse?.postalCode,
        adresse?.city,
      ].whereType<String>().where((t) => t.trim().isNotEmpty).join(' ');
  return ContactChoisi(
    nom: (c.displayName ?? '').trim(),
    telephone: c.phones.firstOrNull?.number,
    email: c.emails.firstOrNull?.address,
    lieu: lieu.trim().isEmpty ? null : lieu.replaceAll('\n', ', ').trim(),
    anniversaire: naissance == null
        ? null
        : Anniversaire(naissance.day, naissance.month, naissance.year),
  );
}
