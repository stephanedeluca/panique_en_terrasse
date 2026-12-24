# GARÇON ! - Panique en Terrasse (Flutter)

Jeu mobile de serveur de café en mode **paysage**, inspiré du style graphique **La Linea** d'Osvaldo Cavandoli (fond bleu cobalt `#003B9E`, tracé blanc pur continu avec masquage, personnages en grand format, sans main ni crayon).

## Fonctionnalités
- **3 niveaux progressifs avec handicaps** :
  1. **Terrasse Matinale (À pied)** : flaques de café, marches, petits chiens.
  2. **Rush du Midi (Patins à roulettes)** : inertie accrue et freinage glissant.
  3. **Tempête en Terrasse (Trottinette & Rafales)** : vitesse élevée et rafales de vent.
- **Physique d'équilibre de plateau** : inclinaison par inertie lors des accélérations/freinages, pile dynamique de tasses, tasses volantes et gouttes de café en cas de casse.
- **Modes de jeu** : Solo, Course vs Bot IA, et Lobby **Bluetooth Multijoueur** (avec envoi de peaux de banane).
- **Contrôles** : Boutons tactiles ergonomiques en paysage + support clavier (`Flèches` / `WASD` + `Espace`).

## Lancer le projet
`flutter` n'était pas présent dans le `PATH` lors de la génération. Depuis ce dossier :

```bash
flutter create .
flutter pub get
flutter test
flutter run
```

> **Note Bluetooth réel (Android/iOS)** : `lib/services/bluetooth_multiplayer_service.dart` fournit l'interface réseau et le protocole JSON (`RemoteWaiterPacket`). Pour connecter deux téléphones physiques sans internet, branchez `flutter_nearby_connections` ou `flutter_blue_plus` dans ce service et ajoutez les permissions Bluetooth dans `AndroidManifest.xml` et `Info.plist`.
