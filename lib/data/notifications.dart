import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:home_widget/home_widget.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../state/rappels.dart';
import 'plateforme.dart';

/// Programme les notifications de rappel. Remplaçable dans les tests.
abstract class Notifieur {
  /// Demande l'autorisation d'afficher des notifications.
  Future<bool> autoriser();

  /// Remplace toutes les notifications prévues par [rappels] (liste vide :
  /// tout annuler).
  Future<void> programmer(List<Rappel> rappels);
}

/// Notifications et widget n'existent que dans l'application Android.
bool get telephoneAndroid => estVraiAndroid;

/// Notifications locales Android : rien ne passe par Internet.
class NotifieurAndroid implements Notifieur {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _pret;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'rappels',
      'Rappels',
      channelDescription:
          'Aliments à consommer, agenda, rendez-vous et anniversaires',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    ),
  );

  Future<void> _initialiser() async {
    tz.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Europe/Paris'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
  }

  Future<void> _prete() => _pret ??= _initialiser();

  @override
  Future<bool> autoriser() async {
    await _prete();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? true;
  }

  @override
  Future<void> programmer(List<Rappel> rappels) async {
    await _prete();
    await _plugin.cancelAll();
    for (final r in rappels) {
      await _plugin.zonedSchedule(
        id: r.id,
        title: r.titre,
        body: r.texte,
        scheduledDate: tz.TZDateTime.from(r.quand, tz.local),
        notificationDetails: _details,
        // Heure approximative : pas besoin de l'autorisation « alarmes ».
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}

/// Met à jour le widget de l'écran d'accueil avec ce texte.
typedef MettreAJourWidget = Future<void> Function(String texte);

/// Widget Android « My Tiny Mess · Aujourd'hui » (voir ResumeWidget.kt).
Future<void> mettreAJourWidgetAndroid(String texte) async {
  try {
    await HomeWidget.saveWidgetData<String>('resume', texte);
    await HomeWidget.updateWidget(
      qualifiedAndroidName: 'fr.mytinymess.my_tiny_mess.ResumeWidget',
    );
  } catch (_) {
    // Pas de widget posé : rien à faire.
  }
}
