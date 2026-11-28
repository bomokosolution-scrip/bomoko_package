# Bomoko Package

Gestionnaire d'applications Android rapide, fluide et animé — Flutter + Kotlin.
`com.bomoko.package` · Développeur : **Bomoko Solution** · WhatsApp : +243 89 198 90 36

## Fonctions
- Liste de toutes les applications (utilisateur / système), recherche instantanée, tri (nom, taille, dates)
- Détails : version, SDK, chemins, installateur, certificat SHA-256, permissions (accordées/refusées), activités, services, récepteurs, fournisseurs
- Ouvrir, paramètres système, désinstaller, **exporter l'APK** (les apps split sont exportées en `.apks`) vers `Download/Bomoko Package`
- **Signature** (apps installées et fichiers à installer) : signée / non signée, alias (CN), organisation, unité, ville, région, pays, dates de validité et d'expiration (jours restants), schémas v1/v2/v3, algorithme, série, SHA-256/SHA-1/MD5
- **Explorateur d'APK** : arborescence, recherche, visionneuse texte/image/hex, `AndroidManifest.xml` et XML binaires décodés, extraction vers `Download/Bomoko Package`
- Sélection multiple + export par lot + **désinstallation par lot**
- **Mode root** (Réglages) : installation/désinstallation silencieuses, désactiver/activer, vider les données, forcer l'arrêt
- Installateur : `.apk`, `.apks`, `.xapk`, `.apkm` (PackageInstaller, sessions split)
- Thème Auto / Clair / Sombre, Français / English
- Icône adaptive + ronde + monochrome (Android 13) dans tous les `mipmap`

## Compiler avec GitHub Actions
1. Créez un dépôt GitHub et poussez **tout** le contenu de ce dossier (y compris `android/` et `.github/`).
2. Onglet **Actions** → « Build Bomoko Package APK » (se lance au push, ou *Run workflow*).
3. Téléchargez l'artefact **BomokoPackage-apk** (APK universel + arm64-v8a, armeabi-v7a, x86_64).

Le workflow exécute `flutter create` pour générer les fichiers Gradle, conserve nos fichiers
(manifeste, Kotlin, icônes), force `applicationId = com.bomoko.package`, analyse et compile.

## En local
```bash
flutter create --platforms=android --org com.bomoko --project-name bomoko_package --no-pub .
git checkout -- android pubspec.yaml   # si flutter create a écrasé vos fichiers
python3 tools/set_application_id.py
flutter run
```

## Régénérer l'icône
```bash
pip install pillow numpy && python3 tools/generate_icon.py
```

## Signature de production
Par défaut l'APK release est signé avec la clé de debug (installable directement). Pour une
clé de production, ajoutez un `key.properties` + keystore et configurez `signingConfigs` dans `android/app/build.gradle*`.

## Limites actuelles
- Le mode Shizuku et l'édition d'APK avec re-signature ne sont pas inclus.
- L'alias du keystore n'est pas stocké dans l'APK : l'application affiche le nom (CN) du certificat.
