import '../data/depot.dart';
import '../models/agenda.dart';
import '../models/seance_cuisine.dart';
import 'collection_controller.dart';

/// Séances de batch cooking prévues (clé `seancesCuisine`). Une séance
/// terminée (plats rangés) est retirée.
class SeancesController extends CollectionController<SeanceCuisine> {
  SeancesController(Depot depot) : super(depot, cle);

  static const cle = 'seancesCuisine';

  @override
  SeanceCuisine depuisJson(Map<String, dynamic> json) =>
      SeanceCuisine.fromJson(json);
  @override
  Map<String, dynamic> versJson(SeanceCuisine element) => element.toJson();
  @override
  String idDe(SeanceCuisine element) => element.id;

  /// Par date, la plus proche d'abord.
  List<SeanceCuisine> get triees =>
      [...elements]..sort((a, b) => a.date.compareTo(b.date));

  /// Première séance à partir de [jour] (ou en retard : pas encore rangée),
  /// dans les [jours] qui viennent.
  SeanceCuisine? prochaine(DateTime jour, {int jours = 7}) {
    final j = jourDe(jour);
    final limite = DateTime(j.year, j.month, j.day + jours);
    for (final s in triees) {
      if (s.date.isBefore(limite)) {
        return s;
      }
    }
    return null;
  }
}
