import 'package:flutter/material.dart';

import '../data/liens.dart';
import '../state/synchro_controller.dart';
import '../theme.dart';
import '../widgets/communs.dart';
import '../widgets/page.dart';
import 'repas/actions_repas.dart';

/// Page des règles de confidentialité (site des liens de partage).
final lienConfidentialite = Uri.parse(
  'https://jubidatiloki.github.io/mytinymess/confidentialite.html',
);

/// « Compte et synchronisation » : se connecter pour retrouver ses données
/// sur tous ses appareils.
class CompteScreen extends StatefulWidget {
  const CompteScreen({super.key, required this.synchro, this.ouvrirLien});

  final SynchroController synchro;
  final OuvrirLien? ouvrirLien;

  @override
  State<CompteScreen> createState() => _CompteScreenState();
}

class _CompteScreenState extends State<CompteScreen> {
  final _email = TextEditingController();
  final _motDePasse = TextEditingController();
  bool _occupe = false;
  String? _erreur;

  @override
  void dispose() {
    _email.dispose();
    _motDePasse.dispose();
    super.dispose();
  }

  Future<void> _faire(
    Future<String?> Function() action, {
    String? reussite,
  }) async {
    setState(() {
      _occupe = true;
      _erreur = null;
    });
    final erreur = await action();
    if (!mounted) {
      return;
    }
    setState(() {
      _occupe = false;
      _erreur = erreur;
    });
    if (erreur == null && reussite != null) {
      await informer(context, reussite);
    }
  }

  bool _champsValables() {
    final email = _email.text.trim();
    if (!RegExp(r'^\S+@\S+\.\S+$').hasMatch(email)) {
      setState(() => _erreur = 'Adresse e-mail invalide.');
      return false;
    }
    if (_motDePasse.text.length < 6) {
      setState(
        () => _erreur = 'Mot de passe trop court (6 caractères au minimum).',
      );
      return false;
    }
    return true;
  }

  Future<void> _supprimer() async {
    if (!await confirmer(
      context,
      'Supprimer votre compte et toutes vos données en ligne ? Les données '
      'de cet appareil sont gardées, mais vos autres appareils ne seront '
      'plus synchronisés. C\'est définitif.',
    )) {
      return;
    }
    await _faire(
      widget.synchro.supprimerCompte,
      reussite: 'Compte et données en ligne supprimés.',
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const TitreLong('Compte et synchronisation')),
    body: ListenableBuilder(
      listenable: widget.synchro,
      builder: (context, _) {
        final s = widget.synchro;
        final u = s.utilisateur;
        return ListView(
          padding: margesCentrees(context),
          children: [
            if (!s.disponible)
              const Card(
                child: ListTile(
                  leading: Icon(Icons.cloud_off),
                  title: Text('Pas de compte sur cet appareil'),
                  subtitle: Text(
                    'La synchronisation fonctionne sur Android et dans le '
                    'navigateur. Ici, vos données restent sur l\'appareil.',
                  ),
                ),
              )
            else if (u == null)
              ..._connexion(context)
            else
              ..._connecte(context, s),
            if (_erreur != null) ...[
              const SizedBox(height: 12),
              Text(
                _erreur!,
                key: const Key('erreur-compte'),
                style: const TextStyle(color: Color(0xFFE05A4F)),
              ),
            ],
            if (_occupe) ...[
              const SizedBox(height: 16),
              const Center(child: CircularProgressIndicator()),
            ],
            const SizedBox(height: 24),
            if (widget.ouvrirLien != null)
              TextButton.icon(
                icon: const Icon(Icons.privacy_tip_outlined),
                label: const Text('Confidentialité : ce qui est enregistré'),
                key: const Key('lien-confidentialite'),
                onPressed: () async {
                  if (!await widget.ouvrirLien!(lienConfidentialite) &&
                      context.mounted) {
                    await informer(
                      context,
                      'Impossible d\'ouvrir la page. Adresse : '
                      '$lienConfidentialite',
                    );
                  }
                },
              ),
          ],
        );
      },
    ),
  );

  List<Widget> _connexion(BuildContext context) => [
    const Card(
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Text(
          'Connectez-vous pour retrouver vos livres, votre cave, votre frigo, '
          'vos recettes, votre agenda et votre annuaire sur tous vos '
          'appareils. Les préférences (thème, menu) restent propres à chaque '
          'appareil.\n\nVos données sont enregistrées en Europe, dans un '
          'espace auquel vous seul avez accès.',
          style: TextStyle(height: 1.4),
        ),
      ),
    ),
    const SizedBox(height: 16),
    FilledButton.icon(
      key: const Key('connexion-google'),
      icon: const Icon(Icons.login),
      label: const Text('Continuer avec Google'),
      onPressed: _occupe ? null : () => _faire(widget.synchro.connexionGoogle),
    ),
    const TitreSection('Ou avec une adresse e-mail'),
    TextField(
      key: const Key('champ-email'),
      controller: _email,
      keyboardType: TextInputType.emailAddress,
      autocorrect: false,
      decoration: const InputDecoration(
        labelText: 'E-mail',
        prefixIcon: Icon(Icons.mail_outline),
      ),
    ),
    const SizedBox(height: 12),
    TextField(
      key: const Key('champ-mot-de-passe'),
      controller: _motDePasse,
      obscureText: true,
      decoration: const InputDecoration(
        labelText: 'Mot de passe (6 caractères au minimum)',
        prefixIcon: Icon(Icons.lock_outline),
      ),
    ),
    const SizedBox(height: 12),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        FilledButton.tonal(
          key: const Key('connexion-email'),
          onPressed: _occupe
              ? null
              : () {
                  if (_champsValables()) {
                    _faire(
                      () => widget.synchro.connexionEmail(
                        _email.text,
                        _motDePasse.text,
                      ),
                    );
                  }
                },
          child: const Text('Se connecter'),
        ),
        OutlinedButton(
          key: const Key('creer-compte'),
          onPressed: _occupe
              ? null
              : () {
                  if (_champsValables()) {
                    _faire(
                      () => widget.synchro.creerCompte(
                        _email.text,
                        _motDePasse.text,
                      ),
                    );
                  }
                },
          child: const Text('Créer un compte'),
        ),
        TextButton(
          onPressed: _occupe
              ? null
              : () {
                  if (!RegExp(r'^\S+@\S+\.\S+$').hasMatch(_email.text.trim())) {
                    setState(
                      () => _erreur = 'Indiquez d\'abord votre adresse e-mail.',
                    );
                    return;
                  }
                  _faire(
                    () => widget.synchro.motDePasseOublie(_email.text),
                    reussite:
                        'Un e-mail vous a été envoyé pour choisir un nouveau '
                        'mot de passe.',
                  );
                },
          child: const Text('Mot de passe oublié'),
        ),
      ],
    ),
  ];

  List<Widget> _connecte(BuildContext context, SynchroController s) {
    final u = s.utilisateur!;
    final p = PaletteOdv.de(context);
    final couleur = switch (s.etat) {
      EtatSynchro.synchronise => vertOdv,
      EtatSynchro.erreur => const Color(0xFFE05A4F),
      _ => p.texteSecondaire,
    };
    return [
      CarteGroupe(
        enfants: [
          ListTile(
            leading: const IconeCarree(Icons.account_circle_outlined),
            title: Text(u.nom ?? u.email ?? 'Compte connecté'),
            subtitle: u.nom == null || u.email == null ? null : Text(u.email!),
          ),
          ListTile(
            key: const Key('etat-synchro'),
            leading: IconeCarree(
              s.etat == EtatSynchro.synchronise
                  ? Icons.cloud_done_outlined
                  : s.etat == EtatSynchro.erreur
                  ? Icons.cloud_off
                  : Icons.cloud_sync_outlined,
              couleur: couleur,
            ),
            title: Text(s.etat.libelle),
            subtitle: Text(
              s.message ??
                  'Vos modifications sont envoyées en ligne et reçues de vos '
                      'autres appareils.',
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      OutlinedButton.icon(
        key: const Key('deconnexion'),
        icon: const Icon(Icons.logout),
        label: const Text('Se déconnecter'),
        onPressed: _occupe
            ? null
            : () => _faire(
                widget.synchro.deconnexion,
                reussite:
                    'Déconnecté. Vos données restent sur cet appareil, sans '
                    'synchronisation.',
              ),
      ),
      const SizedBox(height: 8),
      TextButton.icon(
        key: const Key('supprimer-compte'),
        icon: const Icon(Icons.delete_forever_outlined),
        label: const Text('Supprimer mon compte et mes données en ligne'),
        style: TextButton.styleFrom(foregroundColor: const Color(0xFFE05A4F)),
        onPressed: _occupe ? null : _supprimer,
      ),
    ];
  }
}
