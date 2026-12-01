# Nettoyeur — app iPhone (SwiftUI)

Petite app iOS 17+ pour libérer de la place :

| Onglet | Ce qu'il fait |
|---|---|
| **Accueil** | Jauge du stockage de l'iPhone + analyse complète en un bouton |
| **Doublons** | Trouve les photos identiques ou quasi identiques (empreinte perceptuelle dHash, comparaison des photos prises à moins de 10 min d'écart). Garde la « meilleure » de chaque groupe (favorite, puis plus haute résolution) et pré-sélectionne les autres |
| **Anciennes** | Photos de plus de 1 / 2 / 3 / 5 ans **ni en favori ni rangées dans un album** |
| **Cache** | Vide le cache de l'app et donne les étapes pour vider Safari, décharger les apps, etc. |

Les photos supprimées vont dans **Supprimés récemment** (récupérables 30 jours) et iOS demande toujours une confirmation. Tout reste sur l'iPhone, rien n'est envoyé sur Internet.

## Limites imposées par iOS
- **Cache des autres apps** : iOS interdit à toute app de l'App Store de vider le cache des autres apps. L'app vide le sien et guide l'utilisateur pour le reste.
- **« Photos peu vues »** : iOS ne donne pas le nombre de vues d'une photo aux développeurs. L'app s'en approche avec « vieille + pas en favori + dans aucun album ».

## Installer sur votre iPhone (il faut un Mac)
1. Installer Xcode (App Store) et XcodeGen : `brew install xcodegen`
2. Dans ce dossier : `xcodegen generate` puis ouvrir `PhoneCleaner.xcodeproj`
3. Cible *PhoneCleaner* › *Signing & Capabilities* : choisir votre Apple ID comme *Team* (gratuit) et, au besoin, changer le Bundle Identifier
4. Brancher l'iPhone, le sélectionner en haut, appuyer sur ▶︎
5. Sur l'iPhone : Réglages › Général › VPN et gestion de l'appareil › faire confiance à votre profil développeur

Avec un compte Apple gratuit, l'app doit être réinstallée tous les 7 jours.
