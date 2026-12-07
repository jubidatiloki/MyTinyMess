import 'package:flutter/material.dart';

import '../data/foyer.dart';
import '../data/liens.dart';
import '../state/synchro_controller.dart';
import '../theme.dart';
import '../widgets/communs.dart';
import '../widgets/page.dart';
import 'modifications_screen.dart';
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
      if (s.foyer.disponible) ..._foyer(context, s),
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

  List<Widget> _foyer(BuildContext context, SynchroController s) => [
    const TitreSection('Foyer partagé'),
    CarteGroupe(
      enfants: [
        ListTile(
          key: const Key('etat-foyer'),
          leading: const IconeCarree(Icons.family_restroom_outlined),
          title: Text(
            s.dansUnFoyer
                ? 'Vous partagez le foyer de ${s.membres.isEmpty ? 'quelqu\'un' : s.membres.first.nom}'
                : s.membres.isEmpty
                ? 'Vos données ne sont qu\'à vous'
                : 'Votre foyer est partagé',
          ),
          subtitle: Text(
            s.membres.isEmpty
                ? 'Invitez les personnes de votre foyer : vous verrez et '
                      'modifierez les mêmes livres, courses, recettes, agenda…'
                : 'Membres : ${s.membres.map((m) => m.nom).join(', ')}',
          ),
        ),
        ListTile(
          key: const Key('inviter-foyer'),
          leading: const IconeCarree(Icons.person_add_alt_outlined),
          title: const Text('Inviter quelqu\'un'),
          subtitle: const Text('Un code à lui donner, valable 48 heures'),
          enabled: !_occupe && s.etat == EtatSynchro.synchronise,
          onTap: () => _inviter(s),
        ),
        if (s.dansUnFoyer)
          ListTile(
            key: const Key('quitter-foyer'),
            leading: const IconeCarree(Icons.logout),
            title: const Text('Quitter ce foyer'),
            subtitle: const Text('Retrouver vos données personnelles'),
            enabled: !_occupe,
            onTap: () => _quitter(s),
          )
        else
          ListTile(
            key: const Key('rejoindre-foyer'),
            leading: const IconeCarree(Icons.group_add_outlined),
            title: const Text('Rejoindre un foyer'),
            subtitle: const Text('Avec le code reçu d\'un membre'),
            enabled: !_occupe && s.etat == EtatSynchro.synchronise,
            onTap: () => _rejoindre(s),
          ),
        ListTile(
          key: const Key('dernieres-modifications'),
          leading: const IconeCarree(Icons.history),
          title: const Text('Dernières modifications'),
          subtitle: const Text('Qui a ajouté ou modifié quoi'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => ModificationsScreen(depot: s.depot),
            ),
          ),
        ),
      ],
    ),
  ];

  Future<void> _inviter(SynchroController s) async {
    setState(() {
      _occupe = true;
      _erreur = null;
    });
    Invitation? invitation;
    try {
      invitation = await s.inviter();
    } on ErreurFoyer catch (e) {
      _erreur = e.message;
    } catch (e) {
      _erreur = 'Erreur : $e';
    }
    if (!mounted) {
      return;
    }
    setState(() => _occupe = false);
    final i = invitation;
    if (i == null) {
      return;
    }
    final e = i.expire.toLocal();
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Code d\'invitation'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Donnez ce code à la personne à inviter. Elle l\'entre dans '
              '« Compte et synchronisation » › « Rejoindre un foyer ».',
            ),
            const SizedBox(height: 16),
            SelectableText(
              i.code,
              key: const Key('code-invitation'),
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                letterSpacing: 6,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Valable jusqu\'au ${deuxChiffres(e.day)}/${deuxChiffres(e.month)} '
              'à ${deuxChiffres(e.hour)}:${deuxChiffres(e.minute)}.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _rejoindre(SynchroController s) async {
    final code = await showDialog<String>(
      context: context,
      builder: (_) => const _DialogueRejoindre(),
    );
    if (code == null || nettoyerCode(code).isEmpty) {
      return;
    }
    await _faire(
      () => s.rejoindre(code),
      reussite:
          'Bienvenue dans le foyer ! Vos données sont maintenant '
          'partagées.',
    );
  }

  Future<void> _quitter(SynchroController s) async {
    if (!await confirmer(
      context,
      'Quitter ce foyer ? Vous retrouverez vos données personnelles telles '
      'qu\'elles étaient avant de le rejoindre. Les données du foyer restent '
      'aux autres membres.',
    )) {
      return;
    }
    await _faire(s.quitter, reussite: 'Vous avez quitté le foyer.');
  }
}

/// Saisie du code reçu (le champ vit avec la fenêtre).
class _DialogueRejoindre extends StatefulWidget {
  const _DialogueRejoindre();

  @override
  State<_DialogueRejoindre> createState() => _DialogueRejoindreState();
}

class _DialogueRejoindreState extends State<_DialogueRejoindre> {
  final _champ = TextEditingController();

  @override
  void dispose() {
    _champ.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Rejoindre un foyer'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('champ-code'),
            controller: _champ,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'Code reçu'),
          ),
          const SizedBox(height: 12),
          const Text(
            'Les données de cet appareil seront ajoutées à celles du foyer, '
            'et tous les membres pourront les voir et les modifier.',
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(
        key: const Key('valider-code'),
        onPressed: () => Navigator.pop(context, _champ.text),
        child: const Text('Rejoindre'),
      ),
    ],
  );
}
