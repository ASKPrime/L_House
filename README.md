# L House

Application native (Flutter) pour piloter toute la maison depuis Windows, macOS, iPhone et Android, avec une interface inspirée des apps Apple.

## Nouveautés 0.3

- Page PC fixe : les écrans du PC dessinés à leur place (27" horizontal, 24" vertical) avec leur **image en direct**.
- Bouton blanc **Se connecter au PC** : bureau à distance plein écran (image en direct, souris, clavier, choix de l'écran). Toucher = clic, glisser = cliquer-glisser, appui long = clic droit.
- Thème sombre en dégradé, comptes en monochrome, icône L House.
- Plus d'onglet Maison : la barre du bas ne contient que les appareils du compte ; « Voir tous les appareils » est sur la page des comptes.

## Nouveautés 0.2

- **Comptes** : Alexis, Melanie, Solenne, Maman, Vivien. Choix « Qui es-tu ? » au premier lancement, changement depuis l'avatar de l'onglet Maison.
- **Barre du bas propre à chaque compte** : ses appareils principaux (Alexis : PC fixe, MacBook, TV) + l'onglet Maison. Modifiable dans la fiche de chaque appareil (« Dans la barre de … », 4 au maximum).
- **Fond noir**, interface épurée.
- **Agent Windows** (`agent/`, fichier `MaisonAgent.exe`) : liste des écrans du PC, activer/désactiver chaque écran, changer la résolution, verrouiller, veille, redémarrer, éteindre.
- **TV branchée au PC** : interrupteur « PC fixe sur la TV » qui active ou coupe l'écran TV côté Windows (et bascule la TV sur la bonne entrée HDMI) sans débrancher le câble.

### Agent du MacBook

Rien à installer : l'agent est intégré à l'app L House du Mac. L'agent tourne tant que l'app est ouverte. Le code agent est dans Réglages › Ce Mac, avec deux raccourcis pour autoriser L House une seule fois dans **Enregistrement de l'écran** et **Accessibilité**. macOS ne permet pas d'éteindre un écran : résolution, image en direct, souris/clavier et alimentation seulement.

### Agent du PC fixe

Il est inclus dans l'installateur Windows (pare-feu ouvert sur le port 47800). Il démarre avec l'app L House et s'arrête quand on la ferme. Sur le PC lui-même, rien à saisir. Sur les autres appareils, le **code** s'affiche dans L House sur le PC (Réglages › Ce PC) ; l'adresse du PC est retrouvée toute seule. La TV branchée au PC est reconnue automatiquement (nom ou diagonale lue dans l'EDID) et n'apparaît pas parmi les écrans du PC.

## Étape 1

- **Accueil, Pièces, TV, Éclairage, Ordinateurs, Réglages**, en style iOS (Cupertino).
- **Télévisions Google TV / Android TV** (TCL, boîtier Earda, décodeur Bbox TV) : télécommande complète via le protocole *Android TV Remote v2* (le même que l'app Google TV) : pavé directionnel, OK, retour, accueil, volume, muet, chaînes, sources HDMI, lecture/pause, lancement de Netflix, YouTube, Prime Video, Disney+, Spotify. Appairage une seule fois avec le code affiché sur la TV. Découverte automatique des TV (Bonjour/mDNS).
- **LED Govee** en local (API « LAN Control ») : marche/arrêt, intensité, couleurs, blancs chaud/neutre/froid, recherche automatique.
- **Ordinateurs** : allumage à distance (Wake-on-LAN) et état allumé/éteint.
- **État en direct** de chaque appareil, rafraîchi toutes les 20 secondes.
- Tout fonctionne **en local**, sans compte ni serveur.

## Préparer les appareils

| Appareil | À faire une fois |
| --- | --- |
| LED Govee | App Govee Home → l'appareil → réglages → activer **LAN Control** |
| TV | Rien : l'app affiche un code sur la TV au premier usage |
| PC Windows | BIOS Asus : activer *Power On By PCI-E* (Wake-on-LAN) ; Windows : Gestionnaire de périphériques → carte réseau → *Autoriser ce périphérique à sortir l'ordinateur de la veille* et désactiver le *démarrage rapide*. Noter l'adresse MAC (`ipconfig /all`) dans l'app. |

## Installer L House

Chaque envoi sur `main` publie la page **Releases → « L House – dernière version »** :

- **Windows** : `L House pour Windows.exe`, double-clic. Installe l'app et l'agent, crée le raccourci « L House » sur le Bureau. (Si Windows affiche « Windows a protégé votre ordinateur » : Informations complémentaires → Exécuter quand même.) Désinstallation : Paramètres → Applications.
- **Android** : `L House.apk` (autoriser les sources inconnues).
- **Mac** : `LHouse-Mac.dmg` dans les Releases. L'ouvrir, glisser L House dans Applications. Première ouverture : Réglages Système › Confidentialité et sécurité › « Ouvrir quand même ». Les mises à jour se font ensuite dans l'app.
- **iPhone sans câble vers le Mac** : `LHouse-iPhone.ipa` (Releases) à ouvrir avec AltStore/SideStore (installé une fois depuis le PC Windows).
- **iPhone** : iPhone branché en USB, double-clic sur `Installer sur l'iPhone.command`. La première fois, choisir son Apple ID dans Xcode (`ios/Runner.xcworkspace` → Signing & Capabilities → Team), puis faire confiance au profil sur l'iPhone. Compte gratuit : à refaire tous les 7 jours ; compte Apple Developer (99 €/an) : TestFlight pour toute la famille.

Pour une version figée, créer un tag `v1.0.0` : une Release du même nom est publiée.

## Développer

```bash
flutter pub get
flutter run            # sur l'appareil branché ou le bureau
flutter test           # tests (protocole TV simulé, certificats, Wake-on-LAN, écrans)
```

Structure :

- `lib/net/` : protocoles (Android TV Remote v2, Govee LAN, Wake-on-LAN, détection en ligne, découverte mDNS, certificat TLS).
- `lib/store.dart` : état de la maison, sauvegardé sur l'appareil.
- `lib/ui/` : écrans.

## Limites connues

- **iPhone** : la recherche automatique des LED Govee et le Wake-on-LAN passent par du multicast/broadcast, qu'Apple réserve aux apps ayant l'autorisation *Multicast Networking* (à demander avec le compte développeur). Les LED restent pilotables par leur adresse IP.
- Éteindre/redémarrer un PC, voir son écran et le contrôler : étape 2 (agent installé sur les ordinateurs).
- Accès depuis l'extérieur de la maison et scénarios : étapes suivantes.
