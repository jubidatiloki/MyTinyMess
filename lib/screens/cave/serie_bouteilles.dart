import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../data/recherche_produit.dart';
import '../../models/bouteille.dart';
import '../../models/lieu.dart';
import '../../models/scan_serie.dart';
import '../../state/cave_controller.dart';
import '../../state/lieux_controller.dart';
import '../../state/types_bouteille_controller.dart';
import '../scan_serie_screen.dart';
import 'formulaire_bouteille_screen.dart';

/// Scan de bouteilles à la chaîne. Une bouteille déjà connue compte une de
/// plus.
class SerieBouteilles implements SerieScan {
  SerieBouteilles({
    required this.controller,
    required this.lieux,
    required this.types,
    required this.recherche,
    required this.formulaire,
  });

  final CaveController controller;
  final TypesBouteilleController types;
  final RechercheProduit recherche;
  @override
  final LieuxController lieux;

  /// Fiche d'une bouteille, ou d'une nouvelle à partir d'un modèle.
  final FormulaireBouteilleScreen Function({
    Bouteille? bouteille,
    Bouteille? modele,
    String? lieuId,
  })
  formulaire;

  @override
  TypeLieu get type => TypeLieu.cave;
  @override
  String get titre => 'Scanner plusieurs bouteilles';
  @override
  String get consigne =>
      'Passez les bouteilles une par une devant l\'appareil photo';
  @override
  Listenable get source => controller;
  @override
  String get codeInvalide =>
      'Code non reconnu : ce n\'est pas un code-barres de produit';
  @override
  String get inconnu => 'Code non reconnu : bouteille introuvable en ligne';
  @override
  bool get plusieursFois => true;
  @override
  String ajoutes(int n) =>
      '$n bouteille${n > 1 ? 's' : ''} ajoutée${n > 1 ? 's' : ''}';

  @override
  Future<ResultatScan> traiter(String code, String? lieuId) async {
    if (!estCodeProduit(code)) {
      return const ResultatScan(EtatScan.invalide);
    }
    Future<ResultatScan?> connue() async {
      final b = await controller.ajouterScannee(code, lieuId);
      return b == null ? null : ResultatScan(EtatScan.ajoute, elementId: b.id);
    }

    final dejaLa = await connue();
    if (dejaLa != null) {
      return dejaLa;
    }
    final infos = await recherche.chercher(code);
    if (infos == null) {
      return const ResultatScan(EtatScan.inconnu);
    }
    // La même bouteille a pu être ajoutée pendant la recherche.
    final entreTemps = await connue();
    if (entreTemps != null) {
      return entreTemps;
    }
    final b = Bouteille(
      id: const Uuid().v4(),
      nom: infos.nom,
      producteur: infos.marque,
      typeId: types.deviner(infos.nom),
      codeBarres: code,
      emplacement: Emplacement(lieuId: lieuId),
    ).ajouter(1, commentaire: CaveController.scannee);
    await controller.enregistrer(b);
    return ResultatScan(EtatScan.ajoute, elementId: b.id);
  }

  @override
  String? nomDe(String id) => controller.parId(id)?.nom;

  @override
  String detailDe(String id) {
    final b = controller.parId(id);
    if (b == null) {
      return '';
    }
    final ou = controller.emplacementDe(b);
    return [
      types.nomDe(b.typeId),
      '${b.quantite} en stock',
      ou.isEmpty ? 'Sans emplacement' : ou,
    ].join(' · ');
  }

  @override
  Future<void> ouvrir(BuildContext context, String id) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => formulaire(bouteille: controller.parId(id)),
    ),
  );

  @override
  Future<String?> completer(
    BuildContext context,
    String code,
    String? lieuId,
  ) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => formulaire(
          modele: Bouteille(
            id: '',
            nom: '',
            typeId: types.deviner(''),
            codeBarres: code,
          ),
          lieuId: lieuId,
        ),
      ),
    );
    return controller.parCodeBarres(code)?.id;
  }

  @override
  Future<void> annuler(String id) => controller.annulerScan(id);
}
