# Installation Roblox Studio

## 1. Importer les scripts

Conserver l’arborescence des dossiers lors du copier-coller.

| Source dans `src` | Destination dans Studio | Type d’Instance |
| --- | --- | --- |
| `ReplicatedStorage/Shared/Constants.lua` | `ReplicatedStorage/Shared/Constants` | ModuleScript |
| `ServerScriptService/*.server.lua` | `ServerScriptService` | Script |
| `ServerScriptService/Services/NoiseService.lua` | `ServerScriptService/Services/NoiseService` | ModuleScript |
| `ServerScriptService/EntityModules/*.lua` | `ServerScriptService/EntityModules` | ModuleScript |
| `StarterPlayer/StarterPlayerScripts/*.client.lua` | `StarterPlayer/StarterPlayerScripts` | LocalScript |

`GameBootstrap.server.lua` crée automatiquement les six RemoteEvents, le BindableEvent `RoundCommands` et les dossiers de Workspace s’ils sont absents.

## 2. Arborescence Roblox Studio

```text
Workspace
├── LobbySpawns
│   ├── LobbySpawn1
│   └── LobbySpawn2
├── MapSpawns
│   ├── Survivor1
│   ├── Survivor2
│   └── Entities
│       ├── Stalker
│       ├── Shadow
│       └── Prowler
├── Entities
├── Campfire
│   ├── PrimaryPart
│   ├── FireLight
│   └── FireParticles
├── WoodSpawns
├── LootSpots
├── Generators
└── HidingSpots

ReplicatedStorage
├── Remotes
│   ├── CampfireStateChanged
│   ├── HidingAction
│   ├── NoiseEmitted
│   ├── PlayerMobilityAction
│   ├── RoundStateChanged
│   └── ObjectiveStateChanged
├── Shared
│   └── Constants
└── Sounds
    ├── Heartbeat
    ├── Gasp
    ├── DeathStinger
    └── DeathDrone

ServerStorage
├── EntityTemplates
│   ├── Stalker
│   ├── Shadow
│   └── Prowler
└── RoundCommands

ServerScriptService
├── GameBootstrap
├── RoundManager
├── CampfireManager
├── MobilityAndLightManager
├── ScavengeAndGeneratorManager
├── HidingManager
├── PanicNoiseManager
├── EntityAIManager
├── Services
│   └── NoiseService
└── EntityModules
    ├── BaseEntity
    ├── Stalker
    ├── Shadow
    └── Prowler

Lighting
└── Atmosphere

StarterPlayer
└── StarterPlayerScripts
    ├── CampfireClient
    ├── MobilityAndLightClient
    ├── ObjectiveClient
    ├── HidingClient
    ├── HeartbeatSanityClient
    ├── PanicPulseClient
    └── SpectatorClient
```

## 3. Instances à configurer manuellement

- Les spawns sont des `Part` ancrés, non collisionnables et transparents.
- Les templates `Stalker`, `Shadow` et `Prowler` sont des `Model` avec un `PrimaryPart`. Le `HumanoidRootPart` doit pouvoir être déplacé par le serveur.
- `Campfire` est un `Model` avec un `PrimaryPart`, une `PointLight` named `FireLight` et un `ParticleEmitter`.
- Les pickups de `WoodSpawns`, les `LootSpots`, les `Generators` et les `HidingSpots` peuvent être des `Part` ou des `Model` avec un `PrimaryPart`.
- Un spot de cachette dont le nom contient `UnderBed` est traité comme un sous-lit ; les autres sont des armoires. Un enfant `ExitPoint` peut définir la position de sortie.
- Ajouter un `Atmosphere` dans `Lighting` et régler `ClockTime = 0.5`, `FogStart = 8` et `FogEnd = 55`. Le manager de feu ajuste ensuite `Density` et `Haze`.
- Les Sons dans `ReplicatedStorage/Sounds` sont optionnels. Sans eux, les effets visuels fonctionnent mais les audio restent muets.

## 4. Attributs utilisés

`Workspace` : `RoundPhase`, `RoundTimeRemaining`, `AliveSurvivors`.

Joueur : `IsEliminated`.

Personnage : `Sanity`, `Stamina`, `FlashlightBattery`, `FlashlightOn`, `IsSprinting`, `IsCrouching`, `WoodCount`, `IsHidden`, `HideType`, `EntityNearby`, `EntityNearbyWhileHidden`, `PanicPulseTime`, `LastNoiseTime`, `LastNoiseRadius`, `LastNoiseKind`.

Entités et spots : `State`, `Frozen`, `Progress`, `OccupantId`, `Fuel`, `SafeRadius`, `IsLit`.

## 5. Contrôles

- `Shift` : sprint avec endurance et bruit.
- `C` ou `Ctrl` gauche : accroupissement.
- `F` : lampe torche.
- `E` : interaction, sortie d’une cachette ou changement de survivant en spectateur.
- `Espace` maintenu en cachette : retenir son souffle.
- `Q` / `E` en spectateur : changer de survivant.
- Clic droit en spectateur : orienter la caméra.

## 6. Règles et tuning

- Lobby : 30 secondes ; nuit : 600 secondes ; transition : 8 secondes.
- Bois maximum : 5. Chaque bois ajoute 25 de carburant.
- Un générateur gagne 20 % par réparation maintenue. À 100 %, il donne 15 de sanity et retire 120 secondes de nuit. Réparer tous les générateurs déclenche la victoire.
- Sous 40 de sanity : heartbeat et overlay rouge. Sous 15 : crises serveur avec bruit `PanicGasp` et secousse camera.
- Les durées et vitesses sont centralisées dans `ReplicatedStorage/Shared/Constants.lua`, sauf les durées de round dans `RoundManager.server.lua`.

## 7. Vérification dans Studio

1. Lancer le jeu et vérifier les transitions `Lobby → Night → Victory/Defeat → Lobby`.
2. Vérifier le ramassage du bois, l’ajout au feu et la régénération de sanity dans la zone-safe.
3. Vérifier les bruits de sprint, accroupissement, loot, réparation et cachette avec `EntityAIManager`.
4. Vérifier l’occupation exclusive des cachettes, la jauge de souffle et les sorties forcées.
5. Vérifier le gel de `Shadow` sous la lampe, la sensibilité du `Stalker` au bruit et la détection proche du `Prowler`.
6. Vérifier la mort, le fondu, le changement de survivant et le raycast anti-clipping du spectateur.
