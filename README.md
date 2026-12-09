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

### Installer l'agent sur le PC fixe

1. Télécharger `MaisonAgent` (onglet Actions → dernier passage → Artifacts) et placer `MaisonAgent.exe` dans un dossier fixe, par exemple `C:\Maison\`.
2. Ouvrir un terminal **en administrateur** dans ce dossier et lancer `MaisonAgent.exe --install` : démarrage automatique à l'ouverture de session et règle de pare-feu (réseau privé, port 47800).
3. Noter le **code** affiché, puis dans l'app : PC fixe → ⋯ → Adresse IP + Code.
4. Dans la fiche de la TV : « Ordinateur » = PC fixe, « Écran du PC » = la TV, et l'entrée HDMI.

Désinstaller : `MaisonAgent.exe --uninstall`.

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

## Télécharger l'application

Chaque envoi sur `main` lance les tests puis compile l'app (onglet **Actions** du dépôt → dernier passage → section *Artifacts*) :

- `Maison-android` : fichier `.apk` à installer sur le Galaxy (autoriser les sources inconnues).
- `Maison-windows` : dossier zippé, lancer `maison.exe`.
- `Maison-macos` : `Maison.app` (clic droit → Ouvrir la première fois).

Pour une version figée, créer un tag `v0.1.0` : une *Release* GitHub est publiée avec les trois fichiers.

**iPhone** : il faut un compte Apple Developer (99 €/an) pour l'installer durablement et la distribuer à la famille via TestFlight. En attendant, on peut l'installer depuis le Mac avec Xcode (valable 7 jours avec un compte gratuit).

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
