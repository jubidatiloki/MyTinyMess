import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../models/lieu.dart';
import '../models/scan_serie.dart';
import '../state/lieux_controller.dart';
import '../theme.dart';
import '../widgets/lieux.dart';
import '../widgets/page.dart';

/// Appareil photo qui reste ouvert et signale chaque code lu. Remplaçable
/// dans les tests.
typedef VueScanner = Widget Function(ValueChanged<String> onCode);

Widget vueScannerCamera(ValueChanged<String> onCode) =>
    _VueCamera(onCode: onCode);

/// Bouton « Scanner » d'une liste : un seul élément, ou plusieurs à la suite.
class BoutonScan extends StatelessWidget {
  const BoutonScan({
    super.key,
    required this.un,
    required this.plusieurs,
    this.onUn,
    this.onPlusieurs,
  });

  final String un;
  final String plusieurs;
  final VoidCallback? onUn;
  final VoidCallback? onPlusieurs;

  @override
  Widget build(BuildContext context) => PopupMenuButton<VoidCallback>(
    key: const Key('scanner'),
    tooltip: 'Scanner',
    icon: const Icon(Icons.qr_code_scanner),
    onSelected: (action) => action(),
    itemBuilder: (_) => [
      if (onUn != null)
        PopupMenuItem(
          key: const Key('scanner-un'),
          value: onUn,
          child: ListTile(
            leading: const Icon(Icons.qr_code_scanner),
            title: Text(un),
          ),
        ),
      if (onPlusieurs != null)
        PopupMenuItem(
          key: const Key('scanner-plusieurs'),
          value: onPlusieurs,
          child: ListTile(
            leading: const Icon(Icons.playlist_add),
            title: Text(plusieurs),
          ),
        ),
    ],
  );
}

/// Ce qui change entre les livres et les bouteilles.
abstract class SerieScan {
  LieuxController get lieux;
  TypeLieu get type;
  String get titre;
  String get consigne;

  /// À écouter pour garder les lignes à jour.
  Listenable get source;

  /// Message d'un code du mauvais genre.
  String get codeInvalide;

  /// « Livre introuvable en ligne ».
  String get inconnu;

  /// « 3 livres ajoutés »
  String ajoutes(int n);

  /// Le même code peut être ajouté plusieurs fois (bouteilles identiques).
  bool get plusieursFois;

  /// Cherche le code et ajoute l'élément dans [lieuId].
  Future<ResultatScan> traiter(String code, String? lieuId);

  /// Nom de l'élément (null s'il n'existe plus) et ce qu'on en dit.
  String? nomDe(String id);
  String detailDe(String id);

  /// Ouvre la fiche de l'élément.
  Future<void> ouvrir(BuildContext context, String id);

  /// Fiche à remplir pour un code inconnu ; l'élément créé, ou null.
  Future<String?> completer(BuildContext context, String code, String? lieuId);

  Future<void> annuler(String id);
}

class _Ligne {
  _Ligne(this.code, this.lieuId);

  final String code;
  final String? lieuId;
  ResultatScan resultat = const ResultatScan(EtatScan.enCours);
}

/// Scan à la chaîne : on choisit un emplacement, puis chaque code lu est
/// cherché et ajouté tout seul. La liste dit ce qu'il est advenu de chacun.
class ScanSerieScreen extends StatefulWidget {
  const ScanSerieScreen({
    super.key,
    required this.serie,
    this.vueScanner,
    this.lieuParDefaut,
  });

  final SerieScan serie;

  /// null : pas d'appareil photo (codes saisis ou lus par une douchette).
  final VueScanner? vueScanner;
  final String? lieuParDefaut;

  @override
  State<ScanSerieScreen> createState() => _ScanSerieScreenState();
}

class _ScanSerieScreenState extends State<ScanSerieScreen> {
  final _saisie = TextEditingController();
  final _focus = FocusNode();

  /// La plus récente d'abord.
  final _lignes = <_Ligne>[];
  late String? _lieu =
      widget.lieuParDefaut ?? widget.serie.lieux.seulLieu(widget.serie.type);

  SerieScan get _serie => widget.serie;

  @override
  void dispose() {
    _saisie.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _lire(String brut) async {
    final code = brut.trim();
    if (code.isEmpty || !mounted) {
      return;
    }
    final ligne = _Ligne(code, _lieu);
    setState(() {
      // Un code déjà signalé remonte en tête au lieu de se répéter.
      _lignes
        ..removeWhere(
          (l) =>
              l.code == code &&
              l.resultat.etat != EtatScan.ajoute &&
              l.resultat.etat != EtatScan.enCours,
        )
        ..insert(0, ligne);
    });
    await _chercher(ligne);
  }

  Future<void> _chercher(_Ligne ligne) async {
    ResultatScan r;
    try {
      r = await _serie.traiter(ligne.code, ligne.lieuId);
    } catch (_) {
      r = const ResultatScan(EtatScan.horsLigne);
    }
    if (!mounted) {
      return;
    }
    // Un signal différent selon que c'est ajouté ou non : pas besoin de
    // regarder l'écran entre deux livres.
    if (r.etat == EtatScan.ajoute) {
      HapticFeedback.lightImpact();
    } else {
      HapticFeedback.vibrate();
    }
    setState(() => ligne.resultat = r);
  }

  void _valider() {
    final code = _saisie.text;
    _saisie.clear();
    _focus.requestFocus();
    _lire(code);
  }

  Future<void> _reessayer(_Ligne l) async {
    setState(() => l.resultat = const ResultatScan(EtatScan.enCours));
    await _chercher(l);
  }

  Future<void> _completer(_Ligne l) async {
    final id = await _serie.completer(context, l.code, l.lieuId);
    if (id != null && mounted) {
      setState(() => l.resultat = ResultatScan(EtatScan.ajoute, elementId: id));
    }
  }

  Future<void> _annuler(_Ligne l) async {
    await _serie.annuler(l.resultat.elementId!);
    if (mounted) {
      setState(() => _lignes.remove(l));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: TexteAjuste(_serie.titre)),
    body: ListenableBuilder(
      listenable: Listenable.merge([_serie.source, _serie.lieux]),
      builder: (context, _) => SingleChildScrollView(
        padding: margesCentrees(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ChampLieu(
              lieux: _serie.lieux,
              type: _serie.type,
              valeur: _lieu,
              libelle: 'Ranger dans',
              onChanged: (v) => setState(() => _lieu = v),
            ),
            const SizedBox(height: 12),
            if (widget.vueScanner != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(height: 200, child: widget.vueScanner!(_lire)),
              ),
              const SizedBox(height: 6),
              Text(
                _serie.consigne,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              key: const Key('saisie-code'),
              controller: _saisie,
              focusNode: _focus,
              keyboardType: TextInputType.number,
              onSubmitted: (_) => _valider(),
              decoration: InputDecoration(
                hintText: 'Ou taper le code-barres',
                prefixIcon: const Icon(Icons.qr_code_2),
                suffixIcon: IconButton(
                  key: const Key('valider-code'),
                  tooltip: 'Ajouter ce code',
                  icon: const Icon(Icons.add),
                  onPressed: _valider,
                ),
              ),
            ),
            if (_lignes.isNotEmpty) TitreSection(_bilan()),
            for (final l in _lignes) _carte(context, l),
          ],
        ),
      ),
    ),
  );

  /// « 3 livres ajoutés · 1 déjà présent · 1 non reconnu »
  String _bilan() {
    int n(List<EtatScan> etats) =>
        _lignes.where((l) => etats.contains(l.resultat.etat)).length;
    final deja = n([EtatScan.dejaPresent]);
    final non = n([EtatScan.inconnu, EtatScan.invalide, EtatScan.horsLigne]);
    return [
      _serie.ajoutes(n([EtatScan.ajoute])),
      if (deja > 0) '$deja déjà présent${deja > 1 ? 's' : ''}',
      if (non > 0) '$non non reconnu${non > 1 ? 's' : ''}',
    ].join(' · ');
  }

  Widget _carte(BuildContext context, _Ligne l) {
    const orange = Color(0xFFE5A23A);
    const rouge = Color(0xFFE05A4F);
    final r = l.resultat;
    final id = r.elementId;
    final nom = id == null ? null : _serie.nomDe(id);
    final (IconData icone, Color? couleur, String message) = switch (r.etat) {
      EtatScan.enCours => (Icons.search, null, 'Recherche…'),
      EtatScan.ajoute => (
        Icons.check_circle_outline,
        vertOdv,
        id == null || nom == null ? 'Supprimé depuis' : _serie.detailDe(id),
      ),
      EtatScan.dejaPresent => (
        Icons.library_add_check_outlined,
        orange,
        'Déjà présent · ${id == null ? '' : _serie.detailDe(id)}',
      ),
      EtatScan.inconnu => (Icons.help_outline, rouge, _serie.inconnu),
      EtatScan.invalide => (Icons.block, rouge, _serie.codeInvalide),
      EtatScan.horsLigne => (
        Icons.cloud_off_outlined,
        rouge,
        'Recherche impossible (pas d\'Internet ?)',
      ),
    };
    final ajoute = r.etat == EtatScan.ajoute && nom != null;
    return CarteLigne(
      key: ObjectKey(l),
      leading: r.etat == EtatScan.enCours
          ? const IconeCarree.avec(
              SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          : IconeCarree(icone, couleur: couleur),
      title: Text(nom ?? 'Code ${l.code}'),
      subtitle: Text(
        [message, ?r.precision].join('\n'),
        style: r.etat == EtatScan.ajoute || r.etat == EtatScan.enCours
            ? null
            : TextStyle(color: couleur),
      ),
      onTap: nom == null ? null : () => _serie.ouvrir(context, id!),
      trailing: !ajoute
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_serie.plusieursFois)
                  IconButton(
                    tooltip: 'Une de plus',
                    icon: const Icon(Icons.exposure_plus_1),
                    onPressed: () => _lire(l.code),
                  ),
                IconButton(
                  tooltip: 'Annuler cet ajout',
                  icon: const Icon(Icons.undo),
                  onPressed: () => _annuler(l),
                ),
              ],
            ),
      actions: switch (r.etat) {
        EtatScan.inconnu || EtatScan.horsLigne => [
          if (r.etat == EtatScan.horsLigne)
            TextButton(
              onPressed: () => _reessayer(l),
              child: const Text('Réessayer'),
            ),
          TextButton(
            onPressed: () => _completer(l),
            child: const Text('Compléter à la main'),
          ),
        ],
        _ => null,
      },
    );
  }
}

/// Appareil photo dans un cadre, qui continue après chaque code.
class _VueCamera extends StatefulWidget {
  const _VueCamera({required this.onCode});

  final ValueChanged<String> onCode;

  @override
  State<_VueCamera> createState() => _VueCameraState();
}

class _VueCameraState extends State<_VueCamera> {
  final _controleur = MobileScannerController(
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
    ],
  );
  final _antiRebond = AntiRebond();

  @override
  void dispose() {
    _controleur.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MobileScanner(
    controller: _controleur,
    onDetect: (capture) {
      for (final b in capture.barcodes) {
        final code = b.rawValue;
        if (code != null && _antiRebond.nouveau(code)) {
          widget.onCode(code);
        }
      }
    },
    errorBuilder: (context, _) => const ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Appareil photo indisponible : autorisez son accès, ou tapez les '
            'codes-barres ci-dessous.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white),
          ),
        ),
      ),
    ),
  );
}
