import 'package:uuid/uuid.dart';

import '../data/depot.dart';
import '../models/pense_bete.dart';
import 'collection_controller.dart';

/// Pense-bêtes : notes et listes à cocher (clé `penseBetes`).
class PenseBetesController extends CollectionController<PenseBete> {
  PenseBetesController(Depot depot, {DateTime Function()? maintenant})
    : _maintenant = maintenant ?? DateTime.now,
      super(depot, cle);

  static const cle = 'penseBetes';
  final DateTime Function() _maintenant;

  @override
  PenseBete depuisJson(Map<String, dynamic> json) => PenseBete.fromJson(json);
  @override
  Map<String, dynamic> versJson(PenseBete element) => element.toJson();
  @override
  String idDe(PenseBete element) => element.id;

  /// Nouveau pense-bête, pas encore enregistré.
  PenseBete nouveau(TypePenseBete type) =>
      PenseBete(id: const Uuid().v4(), type: type, modifieLe: _maintenant());

  /// Épinglés d'abord, puis les derniers modifiés.
  List<PenseBete> rechercher({String texte = '', TypePenseBete? type}) {
    final t = normaliser(texte.trim());
    return elements
        .where(
          (p) =>
              (type == null || p.type == type) &&
              (t.isEmpty ||
                  normaliser(
                    [
                      p.titre,
                      p.texte,
                      for (final l in p.lignes) l.texte,
                    ].join(' '),
                  ).contains(t)),
        )
        .toList()
      ..sort(
        (a, b) => a.epingle != b.epingle
            ? (a.epingle ? -1 : 1)
            : b.modifieLe.compareTo(a.modifieLe),
      );
  }

  List<PenseBete> get epingles => [
    for (final p in rechercher())
      if (p.epingle) p,
  ];

  /// Applique un changement à la version enregistrée (un autre appareil a pu
  /// la modifier entre-temps).
  Future<void> modifier(String id, PenseBete Function(PenseBete) action) async {
    final p = parId(id);
    if (p != null) {
      await enregistrer(action(p).avec(modifieLe: _maintenant()));
    }
  }

  /// Épingler ne compte pas comme une modification du contenu.
  Future<void> epingler(String id, bool epingle) async {
    final p = parId(id);
    if (p != null) {
      await enregistrer(p.avec(epingle: epingle));
    }
  }

  Future<void> ajouterLigne(String id, String texte) async {
    if (texte.trim().isEmpty) {
      return;
    }
    await modifier(
      id,
      (p) => p.avec(
        lignes: [
          ...p.lignes,
          LignePenseBete(id: const Uuid().v4(), texte: texte.trim()),
        ],
      ),
    );
  }

  Future<void> _ligne(
    String id,
    String ligneId,
    LignePenseBete Function(LignePenseBete) action,
  ) => modifier(
    id,
    (p) => p.avec(
      lignes: [for (final l in p.lignes) l.id == ligneId ? action(l) : l],
    ),
  );

  Future<void> basculerLigne(String id, String ligneId) =>
      _ligne(id, ligneId, (l) => l.avec(fait: !l.fait));

  Future<void> renommerLigne(String id, String ligneId, String texte) =>
      _ligne(id, ligneId, (l) => l.avec(texte: texte.trim()));

  Future<void> supprimerLigne(String id, String ligneId) => modifier(
    id,
    (p) => p.avec(
      lignes: [
        for (final l in p.lignes)
          if (l.id != ligneId) l,
      ],
    ),
  );

  /// Pour resservir d'une liste (« Valise »…).
  Future<void> toutDecocher(String id) => modifier(
    id,
    (p) => p.avec(lignes: [for (final l in p.lignes) l.avec(fait: false)]),
  );
}
