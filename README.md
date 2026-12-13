# Lobbying with Global Matchmaking on Roblox using PlayFab

DEMO: https://www.roblox.com/games/112234212410663/

Server-authoritative lobby, party, and global matchmaking system for Roblox built with **Knit** and **PlayFab**. Client controllers handle UI feedback, zone detection, and audio, while server services own party state, queue transitions, ticket lifecycle, and teleportation.

---

## Architecture

- **Knit Framework:** Separates server **Services** from client **Controllers**.
- **Signals & State Authority:** Client-server communication runs through Knit signals, with the **server** acting as the single source of truth for party and queue state.

### Server (`Services`)

| Service | Responsibility |
| :--- | :--- |
| **PlayFabService** | Player authentication, login flow, and session management |
| **PartyService** | Party creation, invites, joining, leaving, and member removal |
| **QueueService** | Queue entry/exit, state updates, and server teleportation |
| **MatchmakingService** | PlayFab matchmaking tickets and status polling |

### Client (`Controllers`)

| Controller | Responsibility |
| :--- | :--- |
| **PartyController** | Mirrors party state and notifies UI/listeners on changes |
| **QueueController** | Sends queue requests and triggers state-based audio |
| **JoinController** | Detects entry and exit of lobby queue zones/areas |
| **SoundController** | Plays UI and matchmaking sound effects |

### Shared

- **Enums & Utilities:** Shared types, matchmaking queue metadata/configuration, and teleport helpers.

---

## Flow Overview

```text
Client (JoinController / QueueController)
   │  Knit Signals
   ▼
Server (PartyService ──► QueueService ──► MatchmakingService ◄──► PlayFab)
   │                        │
   │  State Sync            ▼
   └──────────────► TeleportService (Reserved / Match Server)
