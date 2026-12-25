# My Tiny Mess — avancement et reprise du projet

Mis à jour le 25/12/2026. À lire en premier pour reprendre le projet, surtout depuis un autre PC.
Le détail technique est dans `CLAUDE.md` (lu automatiquement par Claude Code), la présentation de l'application dans `README.md`.

## 1. Où on en est

- **Version en préparation : 0.34.0** (`0.34.0+38` dans `pubspec.yaml`), sur GitHub (code), pas encore publiée.
- **Dernière version publiée : 0.33.0**, partout le 22/12/2026 :
  - code : https://github.com/jubidatiloki/MyTinyMess, branche `main` ;
  - Android et ordinateur : https://github.com/jubidatiloki/MyTinyMess/releases ;
  - iPhone et navigateur : https://my-tiny-mess-app.web.app.
- 274 tests, tous verts.
- Reste à faire pour la 0.34.0 : la publier. Ce PC n'a pas encore les outils nécessaires (au 25/12/2026, voir §2 b et f) : Node.js et Firebase CLI pour le site, Android Studio et JDK 17 pour l'APK (jamais encore construit avec le composant photo), `gh` pour la release GitHub.

### À essayer sur de vrais téléphones
Vérifié par les tests ou dans le navigateur du PC, mais pas sur téléphone :
- [ ] la fenêtre « Application mise à jour » après une mise à jour (Android et iPhone) : elle doit apparaître une seule fois ;
- [ ] le scan à la suite de plusieurs livres ou bouteilles avec l'appareil photo ;
- [ ] (0.34.0) prendre une photo de recette avec l'appareil photo et en choisir une dans la galerie ;
- [ ] (0.34.0) recevoir plusieurs rappels pour un même rendez-vous (Android).

## 2. Reprendre sur un autre PC

### a. Avant de quitter l'ancien PC : copier la clé de signature
**C'est le seul fichier indispensable qui n'est pas sur GitHub.** Copier sur une clé USB ou un espace en ligne privé :

`C:\Users\benja\.android\debug.keystore`

(Le fichier `D:\claude\ODV\signature\odyssee_vagabonds.keystore` est une copie identique : les deux applications ont la même clé.)

Sans cette clé, Android refuse d'installer les nouveaux APK par-dessus l'ancienne version. Il faudrait désinstaller l'application, ce qui **efface les données du téléphone** qui ne sont pas synchronisées avec un compte. La connexion Google et les liens d'annuaire sur Android dépendent aussi de cette clé.

Ne jamais mettre ce fichier sur GitHub : le dépôt est public.

### b. Installer les outils
| Outil | Version utilisée | Sert à |
|---|---|---|
| Git | 2.33 | récupérer et envoyer le code |
| Flutter | **3.38.5** (stable) | tout le projet |
| Google Chrome | — | essayer l'application |
| Android Studio (SDK Android) | SDK 36, build-tools 35, NDK 28.2 | construire l'APK |
| JDK Temurin | **17** (17.0.18) | construire l'APK (Java 25 ne convient pas) |
| Node.js | 26 | Firebase et l'aperçu |
| Firebase CLI | 15.34 (`npm install -g firebase-tools`) | mettre le site en ligne |
| GitHub CLI (`gh`) | 2.103 | publier les versions |

Pour seulement modifier et essayer l'application, **Git, Flutter et Chrome suffisent**. Le reste sert à publier.

### c. Récupérer le projet
Dans PowerShell, depuis le dossier choisi (par exemple `D:\claude`) :

```powershell
git clone https://github.com/jubidatiloki/MyTinyMess.git
cd MyTinyMess
git config core.hooksPath outils
flutter pub get
```

Si `flutter pub get` parle de « Developer Mode », activer le Mode développeur de Windows (`start ms-settings:developers`), puis relancer la commande.

La troisième ligne active la vérification automatique avant chaque commit ; elle est à refaire sur chaque PC.

### d. Remettre la clé de signature
Copier le fichier sauvegardé dans `C:\Users\<nom de session>\.android\` sous le nom `debug.keystore`. Si un fichier du même nom existe déjà (Android en crée un tout seul), le renommer d'abord : il peut servir à d'autres projets de ce PC.

Pour vérifier que c'est la bonne clé :

```powershell
& "C:\Program Files\Eclipse Adoptium\jdk-17.0.18.8-hotspot\bin\keytool.exe" -list -v -keystore "$env:USERPROFILE\.android\debug.keystore" -storepass android
```

La ligne SHA 1 doit être `89:02:12:8F:0C:12:30:7D:0D:32:01:92:2D:85:6B:10:F5:2D:25:94`.

### e. Adapter les chemins si besoin
- **Flutter** : les scripts utilisent d'abord le Flutter du PATH de Windows. Le plus simple est donc d'ajouter le dossier `flutter\bin` au PATH. Sinon, corriger `C:\Users\benja\Documents\flutter` dans `lancer.bat`, `verifier.bat`, `livrer.bat`, `publier_web.bat`, `outils/pre-commit` et `outils/verifier_hook.sh`.
- **JDK 17** : son dossier exact est écrit dans `livrer.bat` (ligne `--jdk-dir`). À corriger si la version installée est différente.

### f. Se reconnecter (pour publier seulement)
```powershell
gh auth login
```
```powershell
firebase login
```
Utiliser le compte GitHub `jubidatiloki` et le compte Google propriétaire du projet Firebase `my-tiny-mess-app`.

### g. Vérifier que tout marche
1. `flutter doctor` : pas d'erreur pour Flutter et Chrome (et Android pour construire l'APK).
2. `verifier.bat` : doit finir par `[OK]`.
3. `lancer.bat` : l'application s'ouvre dans Chrome.

Ouvrir ensuite Claude Code sur le dossier `MyTinyMess` et lui demander de lire `AVANCEMENT.md`.

### Ce qui ne suit pas d'un PC à l'autre
- **Les données saisies dans l'application** : elles restent dans le navigateur ou l'appareil. Pour les retrouver, se connecter à son compte dans l'application, ou enregistrer une sauvegarde dans un fichier puis la reprendre.
- **Les conversations avec Claude** : ce qui est utile est noté ici et dans `CLAUDE.md`.
- **Le dossier `livraison/`** : inutile de le copier, les versions publiées sont dans les releases GitHub.

## 3. Habitudes de travail

1. Modifier, avec un test pour chaque nouveauté ; analyse et tests doivent être verts.
2. Augmenter la version dans `pubspec.yaml` (`X.Y.Z+N`, N toujours +1) **et** `lib/version.dart`.
3. Ajouter un bloc en tête de `lib/data/changelog.dart` : texte court et clair, les utilisateurs le lisent à chaque mise à jour.
4. Compléter `CLAUDE.md` (une ligne par version) et ce fichier (§1, §4 et §5).
5. Committer et envoyer sur GitHub **seulement quand l'utilisateur le demande**. Message en français : `Type · Écran : description`.
6. Publier **seulement quand l'utilisateur le demande** :
   - `livrer.bat` construit l'APK et le zip web dans `livraison/` ;
   - étiquette git `vX.Y.Z`, puis release GitHub avec ces deux fichiers ;
   - `publier_web.bat` met le site en ligne (pas en même temps que `livrer.bat`).

Services en ligne :
- **Firebase** `my-tiny-mess-app` : comptes, synchronisation et site, formule gratuite. Si `firestore.rules` change : `firebase deploy --only firestore:rules`, après accord.
- **Page des liens d'annuaire** : le dossier `site/` est recopié dans le dépôt `jubidatiloki.github.io` (identique au 24/12/2026).

## 4. Ce qui est fait

- [x] Bibliothèque : scan ISBN (BnF, Inventaire, Open Library, Google Books), prêts, souhaits, séries et sagas, objectif de lecture
- [x] Cave : stock, emplacement exact, niveau, dégustations, accords avec les recettes, scan
- [x] Frigo : quantités, péremption, catégories, scan des produits
- [x] Repas et recettes, menu de la semaine, batch cooking
- [x] Liste de courses par rayon, objets, produits habituels, deux dernières courses
- [x] Agenda : événements, répétitions, anniversaires, jours fériés, pense-bêtes
- [x] Annuaire avec partage par lien
- [x] Mon bazar : objets, garanties, prêts
- [x] Emplacements personnalisés, recherche globale, sauvegarde dans un fichier
- [x] Compte, synchronisation et foyer partagé
- [x] Rappels et widget Android
- [x] Version web installable sur iPhone (sans notifications ni widget)
- [x] Fenêtre des nouveautés après une mise à jour
- [x] Contraintes alimentaires et photos des recettes, événements sur plusieurs jours, rappels multiples (0.34.0, à publier)

## 5. Journal des dernières versions

| Version | Contenu | Publication |
|---|---|---|
| 0.34.0 | Plusieurs rappels, événements sur plusieurs jours, contraintes alimentaires, photos des recettes, pense-bêtes épinglés en haut | pas encore publiée |
| 0.33.0 | Fenêtre des nouveautés au lancement, seulement après une mise à jour | GitHub et site, 22/12/2026 |
| 0.32.0 | Bibliothèque : tri par tome et regroupement des sagas | incluse dans la 0.33.0 (pas de release séparée) |
| 0.31.0 | Objets dans les courses, scan à la suite, pense-bêtes, deux dernières courses | GitHub et site, 22/12/2026 |
| 0.30.0 | Batch cooking, plats préparés, accès rapide aux courses | GitHub, 21/12/2026 |

L'historique complet est dans `lib/data/changelog.dart` et dans l'écran « Nouveautés » de l'application.

## 6. Prochaines étapes

Noter ici les nouvelles idées au fur et à mesure :
- [ ] Vraies photos pour les 72 recettes du carnet fourni (pour l'instant : un dessin par type de plat)
