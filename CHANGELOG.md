## Analyzer cleanup — 2026-11-25

Cleared the remaining Luau analyzer diagnostics without changing behaviour.

### Changed

- `SessionController` annotates its dynamic remote table as `any` instead of an empty sealed table, so
  `startRun` is no longer reported as a missing key.
- Removed unused `RunService` and `Players` imports from `CameraController` and
  `WorldEffectsController`.
- Mutation callbacks in `AchievementService`, `AnimalService`, `LoginRewardService` and `MissionService`
  now return explicitly on their success path; this silences `ImplicitReturn` and makes the callback
  contract uniform.

### Executed

- `luau-lsp analyze`: **zero diagnostics** across `src`.
- `rojo build`: succeeded.
- `run-in-roblox`: **185/185 passed**.

---
## Combo speed lines — 2026-11-25

Added the remaining screen-level speed cue without introducing an asset or a per-frame allocation.

### Added

- `VfxRules.speedLineAlpha` maps the server-provided combo ladder (1–5) to a bounded 0–0.22 alpha and
  returns zero under reduced motion or for non-finite input.
- `EffectsController` builds 12 static edge frames once; `update(dt)` smooths their transparency toward
  the combo target. No frame creates an Instance, and leaving the run fades them out with `state.active`.

### Executed

- `rojo build` succeeded.
- `run-in-roblox --script tools/runtests.server.lua`: **185/185 passed** (cumulative 16, 57, 87, 101,
  163, 174, 185). Phase 9 now has 11 cases.
- `selene` on the changed VFX files: 0 errors, 0 warnings, 0 parse errors.

### Still missing

- Speed lines have not been observed in Play; screen placement and alpha need S19/Play review.
- No unlock radial, no pooled emitter and no licensed audio.

---
## Release-gate paperwork — 2026-11-25

Started the Phase 10 deliverable that does not require a published place: an honest limitations
inventory and a go/no-go checklist. No gate is signed.

### Added

- **`docs/KNOWN_LIMITATIONS.md`**: evidence levels (implemented/source-reviewed/test-executed/
  Studio/live), the five external inputs, and unproven gameplay, profile, collection, leaderboard,
  audio/VFX, security and operations surfaces.
- **`docs/RELEASE_CHECKLIST.md`**: preflight commands, Studio Play checks, published DataStore checks,
  purchase/receipt checks, performance/soak, exploit matrix and rollback/sign-off. It records
  **NO-GO**; all Play/live boxes are open.
- Milestone and index links for both documents.

### State

- Automated evidence was **184/184** at this documentation commit; the later speed-line slice raised it
  to 185/185. No execution was claimed for the paperwork itself.
- The recovery branch is still unpushed.

---
## Audio and VFX foundation — 2026-11-25

Started Phase 9 with an explicit asset contract rather than invented ids. The game remains silent because
no audio has been licensed or uploaded; the architecture is wired so an id is the only missing input.

### Added

- **Audio catalogue**: `AudioConfig` lists exactly 34 cues (`ui`, `movement`, `collect`, `run`,
  `progression`, `world`) and 6 tracks (menu plus five worlds). Every entry has `assetId = 0` and is
  therefore reported as missing; `AudioRules.validate` checks counts, unique ids and bus membership, and
  `summary` reports **0 of 34 cues / 0 of 6 tracks configured**.
- **Buses and directors**: `AudioBuses` reuses `FawnRushMaster`, `FawnRushMusic`, `FawnRushSFX` and
  `FawnRushUI` SoundGroups. `MusicDirector` owns one looping track with cross-fade and ducking;
  `SfxDirector` caps voices and destroys each cue on end. Both refuse an unconfigured id before creating
  a Sound, so no silent instances leak.
- **Lifecycle**: `AudioController` registers between Session and Input, starts the menu track, follows
  run start/world select/pickup/near miss/run end/lobby return, and stops music and all voices on
  controller stop. `UIController` cross-fades when a world is selected.
- **VFX budget**: `VfxConfig` defines low/medium/high emitter, burst and per-second ceilings; `VfxRules`
  owns the pure checks and shake cap. `EffectsController` consults the budget before creating a pickup
  sparkle and exposes its active emitter count and tier.

### Executed

- `rojo build` succeeded.
- `run-in-roblox --script tools/runtests.server.lua`: **184/184 passed** (cumulative 16, 57, 87, 101,
  163, 174, 184). Phase 9 adds 10 cases.
- `run-in-roblox --script tools/uicheck.server.lua`: `[ui] ok=true ... leaderboard=true`.
- `run-in-roblox --script tools/bootcheck.server.lua`: `[boot] ok=true err=nil`.
- `selene` on the Phase 9 audio/VFX files: 0 errors, 0 warnings, 0 parse errors.

### Still missing

- No audio asset exists: **34 cues and 6 tracks are explicitly missing**, so nothing can be heard.
- `client/Effects/{ParticlePresets,Pools,ScreenEffects}` are not built; sparkles are unpooled, and speed
  lines and the unlock radial are absent.
- Tier caps are static safety ceilings, not measured performance. Reduced-motion audio/VFX behaviour and
  the run lifecycle need Play verification.

---
## Settings persistence slice — 2026-11-25

Closed the Phase 6 persistence gap for the accessibility controls that were still session-only. Reduced
motion and text size now live in the profile, survive a rejoin and are validated by the server.

### Added

- **Schema v4**: `profile.settings = { reducedMotion: boolean, textScale: number }`; text scale is bounded
  to `0.9 .. 1.4`. `SettingsRules` owns normalization, saved-value validation and the mutation helper.
  v1/v2/v3 records migrate forward; v2 now migrates through the v3 purchase-marker step instead of
  jumping straight to the current version. The client snapshot carries `settings`.
- **Server intent**: `update_settings` is a closed `ProfileRequest` action carrying exactly
  `reducedMotion` and `textScale`; malformed, out-of-range or extra fields are refused before the
  atomic `PlayerDataService.mutate` write. Settings fields on any other action are also refused.
- **Client wiring**: `ProfileController.updateSettings` sends the validated pair after a 250 ms debounce;
  `UIController` applies a ready snapshot to `Theme`, the root scale and the Settings screen. The
  Settings copy now says the values are saved to the profile, not session-only.

### Executed

- `rojo build` succeeded.
- `run-in-roblox --script tools/runtests.server.lua`: **174/174 passed** (cumulative 16, 57, 87, 101,
  163, 174). Phase 6 grew from 62 to 64 cases: v3→v4 defaults, range rejection, apply/no-op and the
  `update_settings` envelope.
- `run-in-roblox --script tools/uicheck.server.lua`: `[ui] ok=true ... leaderboard=true`.
- `run-in-roblox --script tools/bootcheck.server.lua`: `[boot] ok=true err=nil`; 15 remotes.
- `selene` on `SettingsRules` and `ProfileRequestRules`: 0 errors, 0 warnings, 0 parse errors.

### Still missing

- No Play-mode rejoin has proved the round trip; the client apply/debounce path is source-reviewed only.
- Audio volume/mute, graphics tier and input remapping are not in the schema or Settings screen.
- The edit-mode harness cannot run client `LocalScript`s, so the request/echo behaviour needs S18 in
  `docs/12_STUDIO_HANDOFF.md`.

---
## Leaderboard slice — 2026-11-25

Added the first Phase 8 social surface: server-owned global and weekly best-row boards with a 60 s cache.
Rows are written only from validated run results; the client can request a scope but cannot submit a row.

### Added

- **Leaderboard rules and stores**: `LeaderboardConfig` fixes 60 s caching, top-100 reads, Monday 00:00 UTC
  weekly keys and a 5 s write cooldown. `LeaderboardRules` owns week keys, row bounds and deterministic
  ranking (rows descending, user id ascending). `LeaderboardStore` uses separate global/weekly
  `OrderedDataStore`s (a fresh weekly store per week, so Monday actually clears), keeps a player's maximum
  through atomic `UpdateAsync`, serves the last cache when a store read fails, and reports
  `stale`/`persistent` to the client. Studio or an unpublished place uses an explicit memory board.
- **`SocialService`**: writes the run's validated `rows` at run end, resolves names server-side, answers
  `LeaderboardRequest` with at most ten rows and never exposes a write remote. A 60 s loop refreshes both
  boards while players are present.
- **Client**: `LeaderboardController` sends only `{requestId, scope}`; `Leaderboard` draws Global/Weekly
  tabs, rank/name/rows, a highlighted own row, personal-best strip, empty/loading/stale/session-local
  states and a lobby `BOARDS` entry. The screen deliberately has no Friends/Personal tab yet.
- **Remotes**: `LeaderboardRequest` (rate 4) and `LeaderboardData`; total remotes are now 15.

### Executed

- `rojo build` succeeded.
- `run-in-roblox --script tools/runtests.server.lua`: **172/172 passed** (cumulative 16, 57, 87, 99, 161,
  172). The new `Phase8Tests` suite has 11 cases covering week rotation, bounded rows, ranking ties,
  memory bests, cache expiry, stale fallback and separate global/weekly stores.
- `run-in-roblox --script tools/uicheck.server.lua`: `[ui] ok=true ... leaderboard=true`; the screen builds,
  formats `1,200`, shows the personal best and session-local disclosure in edit mode.
- `run-in-roblox --script tools/bootcheck.server.lua`: `[boot] ok=true err=nil`; all 15 remotes present.
- `selene` on the new production modules: 0 errors, 0 warnings.

### Still missing

- Friends/Personal tabs, nameplate colour/animal icons and a pinned rank for players outside the top 10.
- A live `OrderedDataStore` read/write, cross-server ranking and a 16-player contention test.
- Events, pass perks, ownership consumption, revive granting and orders (`docs/07` §7–§8).
## Phase 7/8 slice — 2026-11-25

Completed the inventory/equip/reveal slice of Phase 7 and the receipt/offer foundation of Phase 8. This is
**not** a Play session and **no purchase or asset id has been invented**: every pass and product id is `0`, so
the shop intentionally renders no offer until the owner creates them in the Creator Dashboard.

### Added

- **Phase 7 catalogue and inventory**: `CosmeticConfig` defines exactly 58 items across 10 slots;
  `InventoryService` buys and equips with server-side ownership/balance checks; schema, migration and
  `ProfileSync` carry owned and selected cosmetics; `CosmeticRules` validates slot/item/ownership and warns
  when a hat may clip a long-eared animal.
- **Customize screen**: ten slot tabs, balance and summary, six-card grid, free equip after unlock,
  two-tap purchase, unequip, busy/status states, and long-ear fit warnings.
- **Seven-tier unlock reveal**: `UnlockRevealRules` gives Common through Secret distinct colour, shape,
  motion, duration and a reserved sound-cue name; `UnlockReveal` draws the card and blocks input beneath it.
  Animal and cosmetic purchases trigger it. No audio asset id is claimed.
- **Phase 8 offer catalogue**: five passes and five products with server-owned grant tables, verbatim
  disclosure copy, configured-only visibility and exact acorn-per-Robux data. No fake best-value badge.
- **Receipt core**: `ReceiptLedger` claims a `PurchaseId` atomically (DataStore `UpdateAsync`; memory in
  tests), refuses concurrent claims and reclaims a stale claim after 300 s. `ReceiptProcessor` validates the
  product, grants once and releases a claim on grant failure. `CurrencyService.grantPurchase` writes the
  acorns and a `profile.purchases.processed` marker in one mutation, then flushes the profile before the
  receipt is acknowledged; a replay finds the marker and does not double-grant. `MonetizationService`
  assigns `ProcessReceipt`, caches `UserOwnsGamePassAsync` and refuses unknown/unconfigured products.
- **Shop UI**: Acorns/Passes/Extras tabs, configured-only cards with name, Robux price, per-Robux math and
  disclosure, plus an honest empty state. Client prompts are hints only.

### Executed

- `rojo build` succeeded.
- `run-in-roblox --script tools/runtests.server.lua`: **161/161 passed** (cumulative 16, 57, 87, 99, 161).
  New receipt tests cover 20 replays of one `PurchaseId` granting once, failed-grant release, concurrent
  refusal, unknown products and catalogue visibility; schema v3 tests cover the v2 migration and the
  bounded purchase markers.
- `run-in-roblox --script tools/uicheck.server.lua`: `[ui] ok=true lobby=true worlds=true shop=true
  collection=true customize=true reveal=true progress=true results=true`.
- `run-in-roblox --script tools/bootcheck.server.lua`: `[boot] ok=true err=nil`; remote list unchanged.
- `selene` on the new Phase 7/8 modules: 0 errors, 0 warnings.

### Still missing

- Cosmetic meshes/nameplates, a real 3D cosmetic fitting preview, loadouts, cosmetic audio playback and a
  measured 30 FPS collection scroll.
- Every pass perk (VIP, loadouts, bundles, trails, Double Acorns), revive granting, live ownership
  consumption, leaderboards, social/events and a published-place purchase test.
- The DataStore ledger path is source-only; the 20-replay proof used the memory backend. The durable
  flush path is source-reviewed but has not executed against a published DataStore.
- Play-mode verification of client boot, UI navigation, rendering, input, profile sync and layout.

### Status

Phase 7: **Partial**. Phase 8: **Partial**, blocked on five gamepass ids and five product ids `[STUDIO]`.
Requirements B10 and C1–C3 move Pending → Partial; D6, D7 and D9–D13 move Pending → Partial. Rollup:
B 6/6/0, C 0/10/2, D 0/7/6, E 0/3/8; overall **6 Built · 26 Partial · 16 Pending · 0 Verified**.

---
## Phase 6 client slice — 2026-11-25

Connected the first client-facing progression surfaces to the tested server. This is **not** a complete
Phase 6 client and no Play session is claimed: the modules were constructed and asserted in Studio edit
mode, which does not run `LocalPlayer`, input or rendering.

### Added

- **`ProfileController`** mirrors every `ProfileSync` snapshot and exposes status/reason plus requests for
  `claim_daily`, ready missions, ready achievements and animal unlocks. It requests a sync after remotes
  connect to cover a push sent before the client listener existed, wraps request ids, reports
  `network_unavailable` instead of pretending a send succeeded, and clears a dropped claim so the button
  cannot stay busy forever.
- **Lobby profile line**: the world label now ends in `LV n · x acorns`, sourced from the saved profile,
  a slim XP bar under it shows progress to the next level, and a `DAILY +n` button with slot detail claims
  the daily reward. Claimed and unavailable states disable the button; Play is disabled until the profile is ready.
- **Live world locks**: `RunSelect` reads the profile snapshot instead of `WorldUnlock.EMPTY_PROGRESS`, so a
  server-unlocked world is selectable and a locked world names its requirement. Before this, every world
  except the starter always looked locked in the client even when the server would accept the run.
- **`ProfileViewRules`** projects formatting/button/progress state from a snapshot without granting or
  mutating anything, covered by five new tests.
- **Results progression line**: the run-over card now shows `NEW BEST · LEVEL n · +XP` (or `+XP · +N SAVED`)
  from the server's `progression` payload via the pure `ResultsViewRules`, instead of ignoring it.
- **`tools/uicheck.server.lua`** builds the lobby, world selector and results card in edit mode and asserts
  the profile suffix, XP-bar ratio, daily text/detail/enabled states, locked/unlocked selector states and the
  results progression line.

### Executed

- `rojo build` succeeded.
- `run-in-roblox --script tools/runtests.server.lua`: **142/142 passed** (cumulative 16, 57, 87, 99, 142).
- `run-in-roblox --script tools/uicheck.server.lua`: `[ui] ok=true lobby=true worlds=true results=true`.
- `selene` on the changed files: 0 errors, 0 parse errors. `luau-lsp analyze` reported no diagnostics in
  the new client/shared files; the only source diagnostic was the pre-existing `SessionController` remote
  table annotation.

### Still missing

level-up animation, daily calendar, mission and achievement panels, a full profile screen, and all
Play-mode/input/rendered-layout verification. Claims still mark
before granting, so a grant failure after the mark is not compensated; the live DataStore and multiplayer
soak criteria in `docs/08` remain unproven.

## Phase 6 server verification pass — 2026-11-25

Audited the existing Phase 6 server code, fixed three defects that blocked real use, added a fifth suite,
and executed every suite for the first time in Studio edit mode. **The Phase 6 client is still not wired.**
No Play session, no asset upload, no purchase and no live DataStore test are claimed.

### Fixed

- **The seventh daily reward was unreachable.** Claiming slot 7 set `daily.streak = 7`, but schema
  validation capped the streak at `#REWARDS - 1` (6). The claim's mutation was rejected, the 150-acorn
  reward could never be paid, and the streak stayed at 6. The upper bound is now `#REWARDS`; migration
  clamps legacy values to the same range. A regression test covers the seventh claim.
- **`PresenceService.start` aborted the service registry.** It called `SetAttribute` with `.` on the
  ReplicatedStorage instance instead of `:`. The registry now starts Presence normally.
- **An unpublished Studio place could not load any profile.** `GetDataStore` fails there, so every run
  returned `profile_unavailable`. Studio-only, opt-in (`GameConfig.STUDIO_MEMORY_PROFILES`) in-memory
  profiles now keep local Play testable after a guarded probe fails. Live servers never use this path and
  still fail closed. `ProfileStore.mode()` reports `datastore`, `studio_memory` or `unavailable`.
- Migration now validates and clamps `daily.lastClaimDay`, `streak` (0–7), `cycles` and `totalClaims`
  instead of trusting a v1 record.
- Removed a duplicate `PlayerDataService` require and an unused loop variable from `ProgressionService`.
- Corrected test-only type casts and the `wolfpup` animal id in migration fixtures.
- `Theme.scaleFor` and `PresenceController` no longer rely on union-typed attribute values; behaviour is
  unchanged.

### Added — Phase 6 tests

`src/server/Tests/Phase6Tests.luau` adds 35 cases: schema defaults/validation/level mismatch/currency/
animal/world/clone/snapshot, XP curve boundaries and caps, currency grant/spend, the seven-slot daily
cycle (including same-day refusal and the old streak-7 bug), mission objectives/world/claim-once/archive,
achievement metrics, v1 migration/repair/future/corrupt records, session-lease load and save transforms,
the request envelope, and UTC day/week boundaries.

### Executed

- `rojo build` → `run-in-roblox` suite harness: **134/134 passed** (16 + 41 + 30 + 12 + 35, cumulative).
- Manual boot harness: all 13 remotes present, registry initialised and started, profile load/save/release
  round-trip; second server refused as `session_locked`, stranger save refused as `lock_lost`.
- Service-level reward exercise: daily claim paid 25, same-day claim refused, forced day-7 claim paid 150
  and persisted streak 7; three completed daily missions claimed once for 105 acorns and 120 XP, reaching
  level 2 with the 20-acorn level reward; a second claim returned `nothing_ready`.
- `selene src`: 0 errors, 0 parse errors. `luau-lsp analyze`: remaining diagnostics are style-only
  (`ImplicitReturn`) plus generated `assets/manifest.json` inference; no source type errors remain.

### Still not done

- Client progression: no profile controller, sync handling, XP/level display, acorn balance, daily
  calendar, mission or achievement screens. Claim buttons and all Phase 6 UI are absent.
- Play-mode verification of boot, lobby, HUD, results and device layout.
- Live DataStore reliability, 16-player `BindToClose` load and the 500-run currency soak (Phase 6 exit
  criteria 3–5 remain unproven).
- Known server trade-off: claims mark entries before granting, so a grant that fails after the mutation
  loses that reward; the final save releases the session lock even when the save fails.

### Status

Phase 6 server: **Built and source-tested**. Phase 6 overall: **Partial** because the player cannot see,
use or claim any of it yet. Requirements C4–C9 and C12 move from Pending to Partial. Rollup: B 6/5/1,
C 0/7/5, D 0/0/13, E 0/3/8; overall **6 Built · 15 Partial · 27 Pending · 0 Verified**.

---
## Phase 5 follow-up — responsive source completion

A focused source pass completed the responsive layouts and portrait HUD guidance that were still addressable
without Studio. It also connected reduced-motion settings to direct camera/UI effects and run-start failures
to the existing button failure state. No Studio, Luau, Blender or Python runtime was available. No tests,
builds, exports, device runs, visual inspections or performance measurements are claimed. Phase 5 remains
**Partial** and no phase has been Studio-verified; Phase 4 still lacks required binary exports.

### Implemented and wired

- Every currently implemented screen exposes a viewport-driven layout API, and `UIController` refreshes
  those layouts as the camera viewport or text scale changes. Insets remain owned by the safe frame.
- Portrait HUD guidance is positioned beside the score row in the top band. The existing Phase 5 geometry
  test now asserts its bounds and non-overlap with score, combo and acorns; it adds assertions inside an
  existing case, so the suite remains 12 cases and the project remains at 99 written cases.
- Reduced motion suppresses camera shake, direct near-miss/death flashes and pickup sparkles. Ambient
  weather and character motion are not comprehensively gated.
- Run-start local/server refusals and timeouts now use the button failure state as well as visible inline
  status. The existing loading and cancellable slide/scale navigation remain unchanged.
- Touch FOV remains 70: narrowing it without Studio calibration risks reducing lateral hazard visibility.

### Still incomplete

- Phase 5 remains open: pause, planned screens/components, fade/modal systems, broad component coverage,
  Studio/device layout and accessibility review are outstanding.
- B2 still lacks profile/currency/level/notification services and additional live destinations. B9 still
  lacks inventory/shop services, offers, odds and purchases; B10 has no real reward/unlock triggers. No
  balance, progression, ownership or reward data was fabricated.
- B12 appearance and particle budgets have not been measured. Phase 4 `.blend`/`.fbx` deliverables remain
  absent; manifest asset IDs remain unconfigured.
- All four Studio suites still contain 99 written `TestKit.it` cases, none executed.

### Documentation and tracking

Updated the requirements register, UI specification, milestones, Studio gate/handoff, README and this log.
B3 moved from Partial to Built for source layouts of currently implemented screens only; it is not Verified.
Rollup: B 6 Built / 5 Partial / 1 Pending; C 0 / 2 / 10; D 0 / 0 / 13; E 0 / 3 / 8; overall 6 Built / 10
Partial / 32 Pending / 0 Verified. Phase 6 and Phase 8 work has not started.

---


# Changelog

## Phase 4 closure audit

Twelve requested checks. Six defects found and fixed, one of which would have made the Blender export
crash on its first run. No world-system redesign; no Phase 5 work started.

### Fixed — Blender pipeline

- **The LOD build called a non-existent asset (blocking).** `build_object(name + LOD_SUFFIX)` passed the
  suffixed name straight into `meshlib.build_asset()`, which looks up `ASSETS[...]` — so every LOD
  build raised `KeyError` and `build_environment.py` could never have completed. `build_object` now
  takes the asset name and the object name separately.
- **`modifier_apply` ran with a stale selection.** Decimate is applied through `bpy.ops`, which acts on
  the active object; the object was made active but never selected and nothing was deselected first.
  It now deselects all, selects the target, then applies.
- **OBJ objects were unnamed.** The exporter emitted vertices and faces but no `o` line, so importers
  that key off object names produced an anonymous mesh. Added, with a note that the format carries no
  normals or UVs by design.

### Fixed — Roblox

- **The lobby lost its shadows.** Phase 4 routed lobby scenery through `WorldKit`, whose parts are
  deliberately shadowless for run cost. That was an unintended visual regression in the Phase 2 lobby.
  `WorldKit.setShadows()` now lets a single fixed scene opt back in, and `LobbyBuilder` does.
- **Graphics tier was memoised for the whole session.** A player changing their quality setting between
  runs kept the first run's effect budget. `WorldEffectsController` now calls `GraphicsTier.refresh()`
  per run.
- **The prop-cap assertion was vacuous.** It compared against `MAX_PROPS_PER_CHUNK * 2`, which no world
  could ever exceed. Tightened to the real cap, which every world still passes at 24 of 40.

### Corrected — documentation

- **Asset-definition count.** The Phase 4 report said "seven asset definitions" and then listed eight.
  `meshlib.ASSETS` holds **8**; `assets/blender/README.md` now names them.
- **Export fidelity is documented, not assumed.** A table in the Blender README states exactly what
  each path preserves: scale, orientation, origin, naming, materials, normals/UVs, LOD. Recorded that
  the OBJ path's material handling in Studio is unverified, and that FBX is authoritative for
  multi-material assets (`docs/12` S14).
- **Missing textures are now listed.** The manifest gained a `textures` section (character atlas,
  vehicle palette, neon emissive), all `todo` with empty ids. Character and vehicle meshes are
  specified to use a palette atlas; the manifest previously did not mention it.
- **The exit criteria record the shortfall.** `docs/08` now also states that the "throw-away sixth
  world" proof was not performed, alongside the already-recorded unmet mesh criterion.

### Source-reviewed (static only; not executed)

- **Two exporter commands, documented separately** — one Python-only, one Blender; different outputs.
- **Five worlds are structurally distinct**, not tinted: different prop kinds, prop bands, densities,
  road surface, marking style, median material, lighting rig and ambient emitter.
- **Collectible values are world-independent.** `ChunkGenerator` reads values from `GameConfig`; a world
  only changes the pickup's *chance* and its skin.
- **Client-side run lighting cannot conflict between players.** `Lighting` is replicated state, client
  edits stay local, and the server sets it once at boot; the unlock seam is `EnvironmentRig`.
- **Phase 1–3 callers are intact.** `requestStart` has exactly one caller (updated), `EnvironmentService`
  still exposes `init`, `WorldRenderer` still exports `removeCollectible`, and all three suites' inputs
  (`WorldConfig.get`, `rampRows`, `cornerWeights`) still exist.

### Not verified

Everything. No Studio session, no Blender run, no Python run. The two exporters remain unexecuted —
fixing a crash on paper is not the same as seeing it produce a mesh.

# Changelog

## Phase 4 — Worlds and the Blender pipeline

Five playable worlds from one schema, a reusable scenery kit, per-world lighting and ambience, the
unlock rule, and both halves of the asset pipeline. Nothing was executed; nothing is claimed as
verified.

### Worlds

Five profiles in `shared/Config/WorldConfig.luau`, each with its own difficulty curve, palette,
lighting rig, ambient effect, scenery density and collectible skin:

| World | Identity | Difficulty | Collectible |
|---|---|---|---|
| Greenwood Crossing | Sunlit forest highway, wide medians, the gentlest ramp | 9–18 studs/s, 500-row ramp | Acorn |
| City Chaos | Downtown: crosswalks, kerbs, buildings, buses and taxis | 12–21, 560 rows, densest corridors | Token |
| Desert Dash | Sand, mesas, cacti, heat haze, fast and sparse | 13–23, 600 rows, widest prop band | Cactus Nut |
| Snowy Summit | Frozen pass, ice road, pines, snowfall — slower and slippery | 8–16, 640 rows, longest headways | Ice Gem |
| Neon Night | Wet neon boulevard, holographic signage, fastest traffic | 15–25, 700 rows, tightest headway | Light Shard |

Collectible *values* are identical across worlds on purpose: `docs/01` §8 forbids a world that pays
better per row, which would make the first world pointless.

### Reusable world architecture

- **`shared/Config/WorldConfig.luau`** — the schema. Gameplay keys feed `ChunkGenerator` unchanged;
  presentation keys feed the renderer. `validate()` checks palette completeness, difficulty sanity,
  corridor weights, prop profiles, effect caps and unlock ordering, and runs at boot.
- **`shared/World/WorldKit.luau`** — 17 procedural builders (tree, pine, bush, rock, mushroom, cactus,
  mesa, building, street light, billboard, snow bank, ice sheet, neon tower, neon sign, holo pylon,
  pond, bridge) behind one `prop()` dispatch. A new prop is one function plus one table entry.
- **`shared/World/EnvironmentRig.luau`** — the lighting rig, shared by the server's lobby baseline and
  the client's per-run application, so the two cannot drift apart.
- **`shared/Util/GraphicsTier.luau`** — low/medium/high from the player's own quality setting, with a
  `game` attribute override for testing. Effect rates and accent emitters scale against it.
- **`shared/Simulation/WorldUnlock.luau`** — the unlock rule as a pure function of `{level,
  lifetimeRows}`, plus `snapshot()` for UI and `describe()` for a one-line requirement.

Adding a sixth world is a config block. No simulation, generator, service or renderer control flow
changes — proven by the fact that Phase 4 changed none of them.

### Rendering

`client/Controllers/WorldRenderer.luau` was rewritten to be world-driven rather than Greenwood-hard
-coded: road surface and markings per profile (`edge`, `crosswalk`, `dashed`, `glow`), median material
per style, scenery band and density per world, collectible skin per world. Placement is a pure hash of
(row, attempt) rather than the server RNG, so every client builds the same scenery with no network
cost and the generator's determinism is untouched.

Two new controllers:

- **`EnvironmentController`** applies the run's lighting **locally**. `Lighting` is shared replicated
  state; if the server set it per run, two players in different worlds would fight over one rig.
- **`WorldEffectsController`** runs one ambient emitter (leaves, dust, sand, snow, motes) plus an
  optional accent (fireflies), attached to a part that follows the camera, rate-capped by tier.

### Defects found and fixed during the phase

| # | Severity | Area | Detail |
|---|---|---|---|
| B1 | S2 | Scenery | Three worlds placed scenery at 30 studs from the centreline, inside the 32-stud playfield — buildings would have stood where the player walks. Every band minimum is now outside the field, and a test pins it. |
| B2 | S3 | WorldKit | `pine()` contained a truncated snow-cap block referencing a non-existent `Version.DEFAULT`. |
| B3 | S3 | WorldKit | `collectible()` material used `a or b and c or d`, which binds wrongly and could assign the boolean `true` as a material for a shard. |
| B4 | S4 | WorldKit | `bridge()` picked its ice/wood variant from `colors.ice`, which **every** palette defines, so every bridge would have been frozen. The variant is now explicit. |
| B5 | S4 | Config | `MAX_PROPS_PER_CHUNK` was a renderer-local magic number; it is now `GameConfig` data and a test bounds it. |

### Blender pipeline

- **`assets/blender/lib/meshlib.py`** — pure Python 3 geometry: box, sphere, cylinder, the palette, the
  asset definitions and `validate()`. Shared by both exporters so they cannot drift.
- **`assets/blender/export_obj.py`** — writes `.obj` + `.mtl` with **no Blender required**.
- **`assets/blender/build_environment.py`** — Blender entry point: real mesh objects, palette
  materials, a decimated LOD variant, `.fbx` per asset and `.blend` per family.
- **`assets/export/_reference/REF_Box_4stud.obj`** — the scale gate from `docs/06` §5.2.1, committed as
  a real file because it is a required validation asset and a cube is trivially correct.

**No `.blend` or `.fbx` binary is committed.** The development environment has no Blender and no Python
runtime, so those bytes cannot be produced here. The manifest records this explicitly
(`pipeline.binaryAssetsPresent: false`) rather than implying otherwise.

### Manifest

`assets/manifest.json` v3 adds a `worlds` section (every world, its prop kinds and its asset names), an
`environment.byKind` map, a `pipeline` block stating what exists, and collectibles per world. The Phase 4
suite asserts every `WorldConfig` prop kind has a `byKind` entry — a missing asset is a test failure, not
a silent fallback.

### Tests

`server/Tests/Phase4Tests.luau` adds **30** assertions: registry validity and ordering, palette
completeness, distinct difficulty signatures, prop-kind resolvability, selection and wraparound, unlock
truth tables, per-world generation and determinism, safe-path preservation in every world, vehicle
whitelisting, scenery/playfield separation, prop caps, effect-rate caps, graphics-tier scaling, missing
asset handling, and manifest mapping/ids/statuses.

Total written: **87** (16 + 41 + 30). **Executed: 0.**

### Not verified

Everything. No Studio session, no Blender run, no Python run. Specifically open: whether the five worlds
look distinct on a phone, whether ambient VFX hold 30 FPS on the low tier, whether the world chip reads
clearly, and whether either exporter produces importable geometry.

---


# Changelog

## Phase 3 closure audit

Focused review before Phase 4. Ten requested items, nine code defects found and fixed, one gameplay
defect (`S3`) closed at its root rather than worked around. Nothing was executed; no test result is
claimed.

### Fixed — correctness

- **Duplicate lobby animal (S3, severity S2).** The server built a presence rig for every player and the
  owning client also built its own, so each player saw two deer. Presence models now carry
  `OwnerUserId` and `InRun` attributes; `shared/Simulation/PresenceRules.luau` decides visibility as a
  pure function; `client/Controllers/PresenceController.luau` applies it. `PresenceService` no longer
  re-parents models for visibility, so a client-side hide cannot be undone by a server re-parent.
- **Dead wildlife speed config.** `HazardConfig.wildlife.speedMin/speedMax` were never read —
  position came from a separately configured period, producing crossers at 6.7–12.3 studs/s against a
  stated 5–9. Speed is now the authored number and `ChunkGenerator.makeWildlife` derives the cycle
  (`2 * spanX / speed`), with `ObstacleSim.wildlifeSpeed` exposing it for tests.
- **Unread chunk version.** `chunk.v` was written from Phase 3 but never read, so a future format
  change would have been silently mis-rendered. `shared/Simulation/ChunkFormat.luau` owns the version,
  and `SessionController` refuses a chunk newer than it understands with one warning. v1 chunks stay
  readable: a missing `obstacles` table already meant "none".
- **Wildlife collision ignored body depth.** `wildlifeHalflength` was configured and unused; the row
  was rounded to an integer. `ObstacleSim.wildlifeHit` now tests X and Z overlap for both bodies and
  checks the three candidate row buckets.
- **Wildlife placement.** Crossers no longer spawn in a chunk's first three rows (the player has just
  arrived and has no reaction time), never on a rail row, and never on the chunk's final row.
- **Presence slot drift.** `PresenceService.setAnimal` rebuilt a rig into whatever ring slot happened to
  be free and then recorded the old slot, so a changed animal could move a player once Phase 7 starts
  equipping. The slot is now passed into the rebuild.
- **`AnimationController` could pose nothing forever** if it ran before `MovementController` had built
  the rig. `adoptRig()` now retries from `update`.
- **`AnimationLib` `turn`/`land` used `math.clamp` correctly but `wildlifeBlocks` did not honour
  `SOLVER_SAMPLES`** — it hard-coded three samples while the config said four. It now reads the config.

### Fixed — performance

- `RunService.findHit` scanned every retained lane (~90) at 20 Hz per player. It now looks up the
  player's row and its two neighbours in `lanesByRow`, which is equivalent for a body under one tile
  deep and is three comparisons instead of ninety.
- Lobby presence rigs no longer spawn a dynamic `PointLight` per player (`AnimalBuilder.buildRig` gains
  a `lights` option). Sixteen synths-worth of dynamic lights was the one part of lobby presence that
  scaled badly on mobile.

### Fixed — test quality

Five assertions proved almost nothing and were replaced with behavioural ones:

| Was | Now |
|---|---|
| "every state produces a pose" (count > 0) | core joint + at least three joints per state, and finite angles at five sample times |
| "no row is ever sealed" (threshold 15, unreachable) | every barrier row keeps `minClearColumns` free |
| "a train leaves a crossing window" (compared a constant to itself) | measures the window of a lane the generator actually produced |
| determinism compared kinds and rows only | full chunk signature: lanes, speeds, headways, phases, obstacles, collectibles |
| `validated` asserted true (the fallback always sets it) | also asserts no chunk needed the emergency empty-strip fallback |

Added: unknown-state idle fallback, near-miss reward boundary, crosser two-axis collision, wildlife
speed/period derivation, rail-row and entry-grace placement rules, presence ownership truth table, and
the chunk version contract. Phase 3 suite: 27 → 41 assertions. Total 57.

### Documentation

- `docs/10` gains §10, a Phase 3 coverage map (13 states → brief wording, 13 species, hazard roster,
  near misses, presence, chunk format), and its status rollup moved E10 to `Partial`.
- `docs/12` records S3 as resolved, narrows S5, updates S6, adds S9, and gains a nine-row defect log.
- `docs/03` gains §6, listing the modules added during implementation.
- `assets/manifest.json` now has explicit `owner` fields and adds animation, collectible and VFX
  families; every audio cue is named with an empty `robloxId`.
- README no longer implies execution: "What is built", expected-not-recorded sample output, corrected
  counts, and presence/audio known issues rewritten.

### Not verified

Everything above is code review and static reasoning. No Studio session has run. The suites, the
presence fix on screen with two clients, and the feel of the wildlife changes are all unverified.

---


# Changelog

All notable changes to Fawn Rush. One section per phase. Deviations from the Phase 1 specification
are recorded here rather than silently absorbed.

---

## Phase 3 — Animals, hazards, near misses, presence

**Status: built and code-reviewed. Not Studio-verified.** Written under the phone-first posture:
Studio is now a single integration gate, not a per-phase blocker (`docs/08` "Development posture").

### Added

**Shared**
- `Config/AnimalConfig.luau` — 13 species with real proportions, palettes, rarity, unlock conditions,
  gait and animation coefficients. `validate()` runs at boot.
- `Config/HazardConfig.luau` — rail, closure and wildlife parameters, difficulty gates, colours.
- `Animation/AnimationLib.luau` — 13 pose states as pure functions (idle, alert, walk, run, jump, fall,
  land, turn, fright, stumble, happy, death, victory).
- `Animation/Animator.luau` — priority state machine with sticky durations and cross-fade blending.
- `Simulation/Combo.luau` — ladder, decay, acorn and score rewards.
- `Simulation/NearMiss.luau` — clearance measurement and the qualifying threshold.
- `Simulation/ObstacleSim.luau` — static closures and closed-form wildlife motion.

**Server**
- `Services/PresenceService.luau` — lobby presence: one server-owned model and nameplate per player,
  hidden while that player is running.
- `Builders/NameplateBuilder.luau` — name + animal + rarity colour.
- `Tests/Phase3Tests.luau` — 27 assertions (cast integrity, rig contract, animation priorities, combo,
  near miss, obstacles, hazard generation).

**Client**
- `Controllers/AnimationController.luau` — poses the rig from the Animator; the only thing that writes
  part CFrames.
- `Controllers/EffectsController.luau` — near-miss flash, camera shake, pickup sparkle, death feedback.

### Changed

- `AnimalBuilder` is now species-driven: `buildRig(animalId)` builds any of the 13 species from
  config with explicit joint pivots and a `follow` map for hooves, ear inners and extras. `buildDeer()`
  remains as a compatible wrapper.
- `MovementController` no longer moves parts. It publishes a visual state (`rootCFrame`, stepping,
  chaining, turning, airborne, dead) and `AnimationController` poses the rig. Movement and animation
  can no longer fight over a CFrame.
- `RunService` adds server-authoritative near misses, combos, jumps, closures and wildlife, and emits
  `runStarted` / `runEnded` signals for presence. Score now includes near-miss points.
- `ChunkGenerator` emits rail corridors, static closures and wildlife, all difficulty-gated, and
  guarantees closures can never seal a row.
- `SafePathValidator` treats barriers and wildlife as blocked tiles.
- `InputController` adds jump (Space, gamepad A/R2, touch button).
- `HUD` adds the combo pill with a drain bar and a touch jump button.
- `VehiclePool` adds distinct bus, motorcycle and train silhouettes plus a truck bed.
- `WorldRenderer` renders rail beds, closures and moving wildlife.

### Scope notes

1. **Jump carries one tile forward** whenever the tile ahead is legal, rather than requiring the
   client to report that forward was held. Deterministic on the server, one fewer trust boundary.
2. **Near misses are vehicle-only** in Phase 3. Wildlife contact kills; it does not award.
3. **Train warnings are not networked.** The client has the lane data and can detect an arriving
   train itself, so no per-train remote was added.
4. **Presence shows the default deer for everyone** until Phase 7 wires equipping through
   `PresenceService.setAnimal`. The hook exists and is documented rather than faked.
5. **All 13 animal models are procedural parts.** They are labelled temporary; Blender meshes remain
   Phase 4 and the joint contract they must satisfy is documented in `AnimalBuilder`.

### Source-reviewed (static inspection only)

- [x] Every new module's requires resolve to files that exist; no circular requires were identified.
- [x] All animation, combo, near-miss and obstacle maths are pure functions of time and parameters.
- [x] Server authority preserved: near-miss awards, combo state, jump acceptance, barrier rejection
      and wildlife collision are all server-side.
- [x] Phase 2 suites are untouched and still run first on boot.

### Not verified

- [ ] Anything visual. Pose quality, silhouette, blend smoothness and VFX intensity need eyes.
- [ ] The 27 new assertions actually passing in Studio.
- [ ] Presence with two real clients.
- [ ] Frame cost of 13 rigs, wildlife motion and the new vehicle types.

---

## Roadmap expansion — Prompts B, C, D, E made mandatory

**Scope:** planning and traceability only. **No gameplay code changed in this entry.**

The four additional requirement sets (B — premium visuals and UX, C — progression and retention,
D — monetization, E — professional QA and polish) are now binding deliverables rather than
intentions. Nothing was duplicated: each prompt maps onto a milestone that already existed.

### Added

- `docs/10_REQUIREMENTS_REGISTER.md` — all 48 line items (B12, C12, D13, E11) with ID, owning phase,
  status, and the exact acceptance condition that would move each one from `Built` to `Verified`.
  Includes a status rollup, a change log for status transitions, and a "reuse map" listing the existing
  modules each prompt must build on instead of re-implementing.
- `docs/11_PHASE2_VERIFICATION.md` — the blocking Studio gate: preconditions, 16 automated assertions,
  15 manual steps, a device/multiplayer matrix, a defect log with S1/S2 exit rules, the list of
  expected noise, and a sign-off block.

### Changed

- `docs/08_MILESTONES.md` — added the requirement integration map (prompt → phase), the per-phase
  coverage table, a status line for Phase 2, and a "Closes prompt requirements" line on Phases 3–10.
  Phase 3 is now explicitly blocked by the Phase 2 gate.
- `docs/09_RISK_AND_TESTING_PLAN.md` — cross-linked to the register and the gate.
- `docs/00_INDEX.md` — reading order extended to 10 and 11.
- `README.md` — status now reads "Studio verification pending"; added a Requirement tracking section
  with the live rollup; documentation table extended.

### Status baseline (recorded so it cannot drift)

| Prompt | Built | Partial | Pending | Verified |
|---|---|---|---|---|
| B | 3 | 6 | 3 | 0 |
| C | 0 | 1 | 11 | 0 |
| D | 0 | 0 | 13 | 0 |
| E | 0 | 2 | 9 | 0 |
| **Total** | **3** | **9** | **36** | **0** |

### Process rules added

1. A requirement may only move to `Verified` in a commit that contains the recorded execution.
2. A phase may not close while any of its assigned requirements is `Pending` or `Partial`.
3. Phase 10 requires all 48 `Verified`, or listed in `KNOWN_LIMITATIONS.md` as cosmetic-only.
4. No gameplay expansion begins until `docs/11` is signed.

---

## Phase 2 — Playable vertical slice

**Scope:** lobby, deer, grid movement, camera, traffic, collision, collectibles, score, death/restart,
HUD, touch controls, procedural generation with safe-path validation, lobby → run transition.

### Added

**Repository**
- `default.project.json` — Rojo mapping for `Shared`, `Server`, `Client`; `CharacterAutoLoads = false`.
- `.luaurc`, `selene.toml`, `stylua.toml`, `.gitignore`.

**Shared (`src/shared`)**
- `Config/GameConfig.luau` — every tunable: grid, movement, collision, solver, camera, vehicle archetypes.
- `Config/WorldConfig.luau` — Greenwood profile (traffic, palette, collectible rates, lobby spawn).
- `Constants/Net.luau` — remote names and per-remote rates.
- `Types/GameTypes.luau` — `LaneDef`, `ChunkDef`, payload shapes (documentation + editor hints only).
- `Util/Signal.luau`, `Util/Logger.luau`, `Util/GridMath.luau`, `Util/Rng.luau`.
- `Net/Remotes.luau` — remotes are created at boot, never committed as binary instances.
- `Simulation/TrafficSim.luau` — closed-form vehicle positions, overlap tests, tile-safety sampling.
- `Simulation/ChunkGenerator.luau` — deterministic 12-row chunks, median/corridor structure, headway floor.
- `Simulation/SafePathValidator.luau` — time-indexed BFS proving a survivable path per chunk.
- `Simulation/Scoring.luau` — score and XP formulas.
- `Builders/AnimalBuilder.luau` — the procedural baby deer.

**Server (`src/server`)**
- `Bootstrap.server.luau` — remotes → lighting → lobby → services → remote binding.
- `Services/ServiceRegistry.luau` — explicit ordered boot, failed service disables itself.
- `Services/RemoteGate.luau` — token buckets, direction validation, error containment.
- `Services/ZoneService.luau` — one isolated strip per player, spaced 520 studs apart.
- `Services/ChunkService.luau` — generate ahead, stream to owner, prune behind.
- `Services/RunService.luau` — step validation, authoritative collision, collectible crediting, score, death.
- `Services/EnvironmentService.luau` — lighting, atmosphere, bloom, colour grade.
- `Builders/LobbyBuilder.luau` — forest clearing, sign, start line, trees, rocks.
- `Tests/TestKit.luau`, `Tests/Phase2Tests.luau` — 16 assertions covering determinism, geometry,
  scoring, traffic maths, and the fairness guarantee.

**Client (`src/client`)**
- `Bootstrap.client.luau`, `Controllers/ControllerRegistry.luau`.
- `Controllers/SessionController.luau` — the only place that reads run remotes; exposes signals.
- `Controllers/InputController.luau` — keyboard, gamepad (D-pad + stick), swipe, on-screen pad.
- `Controllers/MovementController.luau` — prediction, interpolation, buffering, reconciliation.
- `Controllers/CameraController.luau` — damped follow, lead offset, raycast pull-in, death framing.
- `Controllers/TrafficRenderer.luau`, `Builders/VehiclePool.luau` — pooled vehicles, zero per-frame allocation.
- `Controllers/WorldRenderer.luau` — roads, grass, trees, acorns, chunk recycling.
- `Controllers/UIController.luau`, `UI/Theme.luau`, `UI/Components.luau`, `UI/Screens/{Lobby,HUD,Results}`.

### Deviations from the Phase 1 specification

Each of these is a deliberate, reasoned change. None removes a promised capability.

1. **`AnimalBuilder` lives in `shared/`, not `server/Builders/`.** The client builds its own animal in
   Phase 2, so the builder must be reachable from both sides. Phase 3 (server-side lobby presence) uses
   the same module without moving it again.
2. **Run-zone scenery is client-built; the server creates no parts for a run.** The server sends
   `ChunkDef` data and judges collision from it. A client cannot gain by lying about scenery, and
   server cost stays flat with 16 concurrent runs. `docs/02` §8 described server-side pooling for
   Phase 4's authored worlds; Phase 2 takes the cheaper path that the closed-form model makes possible.
3. **No `RemoteFunction` anywhere.** Matches `docs/02` §5.1; request/response is modelled as events.
4. **`StreamingEnabled = false` in Phase 2.** Run content is client-built and not streamed, so
   streaming would only risk unloading the lobby. It remained off through Phase 4 and has not been
   measured with the authored worlds.
5. **`StarterGui.Theme` was dropped from the project file.** The Phase 1 draft mapped a ModuleScript
   into `StarterGui`, which would clone it into every `PlayerGui` for no benefit. UI is built by
   `UIRoot`/`UIController` at runtime.
6. **No `workspace:GetServerTimeNow()` custom clock sync.** The built-in server clock is used directly
   by both sides, which is simpler and accurate enough for the closed-form model.
7. **Validator searches from a single entry phase.** A true phase-space proof is Phase 10 work; the
   retry ladder and the guaranteed template cover the remainder. Documented in README "Known issues" §4.
8. **Client step cooldown is 12 ms longer than the server's floor** (`CLIENT_COOLDOWN_PAD`), so a step
   is never rejected for landing a few milliseconds early on a skewed clock.

### Source-reviewed (static inspection only)

- [x] Every module's syntax and requires were inspected; no Studio or Luau execution is claimed.
- [x] Every documented number used in code exists in `GameConfig` / `WorldConfig` (no magic numbers in
      services or controllers).
- [x] Server rejects: out-of-cooldown steps, out-of-bounds steps, steps while dead or not running,
      unknown directions, unknown worlds, and rate-limit abuse.

### Not verified (cannot run Studio in this environment)

- [ ] First Play session: boot, lobby render, model build, camera framing.
- [ ] The 16 automated tests actually passing in Studio.
- [ ] Collision feel and the forgiveness window on 100+ ms latency.
- [ ] Touch D-pad and swipe on a real device.
- [ ] Frame rate on a low-tier Android.

These are the first four items of the manual checklist in the README.

### Fixed during review (before first run)

- `LobbyBuilder` referenced `board.BillboardGui.SignText`, which is not a valid path; the subtitle is
  now parented directly to the billboard GUI.
- Lobby `PLAY` button was left at `BackgroundTransparency = 1` by an over-eager entrance animation.
- Lobby tree trunks used `Enum.PartType.Cylinder` unrotated, which lays the cylinder on its side.
  Trunks are blocks.
- `Results` assigned to an undeclared global (`acorns = acornValue`).
- `ChunkGenerator.generate` was an accidental global.
- Solver node cap raised 6,000 → 12,000 so a legitimately solvable 12-row chunk cannot be misjudged.
- Client reconciliation now also corrects a drift of two or more tiles mid-run, not only when idle.

---

## Phase 1 — Design and architecture

Ten documents in `docs/` covering design, architecture, file tree, mechanics, UI/UX, assets,
monetization, milestones, and risk/testing. No code. See `docs/00_INDEX.md`.
