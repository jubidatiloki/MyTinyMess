import 'package:uuid/uuid.dart';

import '../data/depot.dart';
import '../models/courses_faites.dart';
import 'collection_controller.dart';

/// Les dernières courses rangées (clé `historiqueCourses`).
class HistoriqueCoursesController extends CollectionController<CoursesFaites> {
  HistoriqueCoursesController(Depot depot, {DateTime Function()? maintenant})
    : _maintenant = maintenant ?? DateTime.now,
      super(depot, cle);

  static const cle = 'historiqueCourses';

  /// Nombre de courses gardées.
  static const nombreGarde = 2;

  /// Rangements rapprochés : ce sont les mêmes courses, rangées en
  /// plusieurs fois.
  static const memesCourses = Duration(hours: 2);

  final DateTime Function() _maintenant;

  @override
  CoursesFaites depuisJson(Map<String, dynamic> json) =>
      CoursesFaites.fromJson(json);
  @override
  Map<String, dynamic> versJson(CoursesFaites element) => element.toJson();
  @override
  String idDe(CoursesFaites element) => element.id;

  /// Les plus récentes d'abord, [nombreGarde] au plus.
  List<CoursesFaites> get dernieres => ([
    ...elements,
  ]..sort((a, b) => b.date.compareTo(a.date))).take(nombreGarde).toList();

  /// Retient ce qui vient d'être rangé et oublie les courses plus anciennes.
  Future<void> retenir(List<AchatRange> achats) async {
    if (achats.isEmpty) {
      return;
    }
    final maintenant = _maintenant();
    final derniere = dernieres.firstOrNull;
    final suite =
        derniere != null &&
        maintenant.difference(derniere.date).abs() < memesCourses;
    await enregistrer(
      CoursesFaites(
        id: suite ? derniere.id : const Uuid().v4(),
        date: maintenant,
        achats: [if (suite) ...derniere.achats, ...achats],
      ),
    );
    final gardees = {for (final c in dernieres) c.id};
    for (final c in elements.toList()) {
      if (!gardees.contains(c.id)) {
        await supprimer(c.id);
      }
    }
  }
}
