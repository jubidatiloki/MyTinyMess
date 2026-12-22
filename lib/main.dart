import 'package:app_links/app_links.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'data/cles.dart';
import 'data/base/ouvrir_base.dart';
import 'data/depot.dart';
import 'data/compte.dart';
import 'data/depot_base.dart';
import 'data/depot_synchronise.dart';
import 'data/distant_firestore.dart';
import 'data/foyer.dart';
import 'data/foyer_firestore.dart';
import 'data/firebase_compte.dart';
import 'firebase_options.dart';

export 'data/cles.dart';
import 'data/fusion_lieux.dart';
import 'state/nouveautes_lancement.dart';
import 'state/preferences_controller.dart';
import 'state/synchro_controller.dart';

/// Compte Firebase sur Android et le web ; ailleurs (Windows), ou sans
/// réseau au démarrage, pas de compte : tout reste sur l'appareil.
Future<ServiceCompte> preparerCompte() async {
  if (!kIsWeb && defaultTargetPlatform != TargetPlatform.android) {
    return const AucunCompte();
  }
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    ).timeout(const Duration(seconds: 8));
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
    );
    return FirebaseServiceCompte();
  } catch (e) {
    debugPrint('Compte indisponible : $e');
    return const AucunCompte();
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final depot = DepotBase(await ouvrirBase());
  // Données saisies avant la base de données (versions ≤ 0.4) : reprises
  // une seule fois. L'ancien stockage n'est pas effacé (copie de secours).
  await depot.reprendreDepuis(
    DepotPreferences(await SharedPreferences.getInstance()),
    clesDonnees,
  );
  // Emplacements des versions précédentes : listes réunies (≤ 0.5) et
  // type livres / cave attribué selon le contenu (0.6).
  await fusionnerAnciensLieux(depot);
  await typerLieux(depot);
  // Chargées avant l'affichage : l'appli s'ouvre directement dans le bon
  // thème et sur le bon écran.
  final preferences = PreferencesController(depot);
  await preferences.charger();
  final nouveautes = await nouveautesAuLancement(depot, preferences);
  final synchronise = DepotSynchronise(depot, cles: clesSynchronisees);
  final compte = await preparerCompte();
  final synchro = SynchroController(
    compte: compte,
    depot: synchronise,
    distantPour: DistantFirestore.new,
    foyer: compte.disponible ? FoyerFirestore() : const AucunFoyer(),
  )..demarrer();
  runApp(
    MyTinyMessApp(
      depot: synchronise,
      synchro: synchro,
      preferences: preferences,
      nouveautes: nouveautes,
      // Adresses partagées : les liens n'ouvrent que l'application Android.
      liensRecus: !kIsWeb && defaultTargetPlatform == TargetPlatform.android
          ? AppLinks().uriLinkStream
          : null,
    ),
  );
}
