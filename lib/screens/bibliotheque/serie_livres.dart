import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../data/recherche_isbn.dart';
import '../../models/genre.dart';
import '../../models/isbn.dart';
import '../../models/lieu.dart';
import '../../models/livre.dart';
import '../../models/scan_serie.dart';
import '../../state/bibliotheque_controller.dart';
import '../../state/lieux_controller.dart';
import '../scan_serie_screen.dart';
import 'formulaire_livre_screen.dart';

/// Scan de livres à la chaîne, par ISBN.
class SerieLivres implements SerieScan {
  SerieLivres({
    required this.controller,
    required this.lieux,
    required this.recherche,
  });

  final BibliothequeController controller;
  final RechercheIsbn recherche;
  @override
  final LieuxController lieux;

  /// Livres de la liste de souhaits avant leur ajout (pour annuler).
  final _souhaits = <String, Livre>{};

  @override
  TypeLieu get type => TypeLieu.livres;
  @override
  String get titre => 'Scanner plusieurs livres';
  @override
  String get consigne =>
      'Passez les livres un par un : code-barres au dos du livre';
  @override
  Listenable get source => controller;
  @override
  String get codeInvalide =>
      'Code non reconnu : ce n\'est pas un ISBN (978 ou 979)';
  @override
  String get inconnu => 'Code non reconnu : livre introuvable en ligne';
  @override
  bool get plusieursFois => false;
  @override
  String ajoutes(int n) =>
      '$n livre${n > 1 ? 's' : ''} ajouté${n > 1 ? 's' : ''}';

  /// Déjà présent, ou souhait à transformer ; null s'il faut le créer.
  Future<ResultatScan?> _connu(String isbn, String? lieuId) async {
    final l = controller.parIsbn(isbn);
    if (l == null) {
      return null;
    }
    if (!l.estSouhait) {
      return ResultatScan(EtatScan.dejaPresent, elementId: l.id);
    }
    _souhaits[l.id] = l;
    await controller.enregistrer(l.recu(lieuId));
    return ResultatScan(
      EtatScan.ajoute,
      elementId: l.id,
      precision: 'Il était dans votre liste de souhaits',
    );
  }

  @override
  Future<ResultatScan> traiter(String code, String? lieuId) async {
    final isbn = normaliserIsbn(code);
    if (isbn == null || (isbn.length == 13 && !estCodeBarresLivre(isbn))) {
      return const ResultatScan(EtatScan.invalide);
    }
    final connu = await _connu(isbn, lieuId);
    if (connu != null) {
      return connu;
    }
    final infos = await recherche.chercher(isbn);
    if (infos == null) {
      return const ResultatScan(EtatScan.inconnu);
    }
    // Le même livre a pu être ajouté pendant la recherche.
    final entreTemps = await _connu(isbn, lieuId);
    if (entreTemps != null) {
      return entreTemps;
    }
    final livre = Livre(
      id: const Uuid().v4(),
      titre: infos.titre,
      auteur: infos.auteur,
      annee: infos.annee,
      isbn: isbn,
      genre: genreDepuis(infos.genre),
      serie: infos.serie,
      tome: infos.tome,
      lieuId: lieuId,
    );
    await controller.enregistrer(livre);
    return ResultatScan(EtatScan.ajoute, elementId: livre.id);
  }

  @override
  String? nomDe(String id) => controller.parId(id)?.titre;

  @override
  String detailDe(String id) {
    final l = controller.parId(id);
    return l == null
        ? ''
        : [
            if (l.auteur.isNotEmpty) l.auteur,
            controller.emplacementDe(l) ?? 'Sans emplacement',
          ].join(' · ');
  }

  @override
  Future<void> ouvrir(BuildContext context, String id) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => FormulaireLivreScreen(
        controller: controller,
        lieux: lieux,
        livre: controller.parId(id),
        recherche: recherche,
      ),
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
        builder: (_) => FormulaireLivreScreen(
          controller: controller,
          lieux: lieux,
          lieuParDefaut: lieuId,
          recherche: recherche,
          isbnInitial: code,
        ),
      ),
    );
    return controller.parIsbn(code)?.id;
  }

  @override
  Future<void> annuler(String id) async {
    final souhait = _souhaits.remove(id);
    if (souhait != null) {
      await controller.enregistrer(souhait);
    } else {
      await controller.supprimer(id);
    }
  }
}
