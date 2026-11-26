# Known limitations

Living list for the Phase 10 release gate. It records what the repository does **not** prove, not just
what is unfinished. Nothing here is a bug report against a shipped game: no published place, live
economy, audio asset or signed phase gate exists yet.

Last updated: 2026-11-25 · post-Phase 9 · branch `recovery/pc-handover`.

---

## 1. Evidence levels used in this repository

| Label | Meaning |
|---|---|
| **Implemented** | Source exists and is wired into the boot path. |
| **Source-reviewed** | A human/agent read the path for correctness; it may never have run. |
| **Test-executed** | A `TestKit` case ran in Roblox Studio **edit mode** and passed. |
| **Studio-verified** | A human pressed Play and observed the behaviour in Studio. **None of this exists yet.** |
| **Live-verified** | Observed on a published server with DataStore and platform services. **None of this exists yet.** |

The current automated evidence is **185/185** cases across seven suites, all edit-mode
module tests. UI and boot harnesses construct screens/services but do not run client `LocalScript`s.

---

## 2. External inputs that block completion

| Input | Current state | What it blocks | Owner action |
|---|---|---|---|
| Published testing place | None; `game.GameId == 0` in Studio | DataStore persistence, live leaderboards, receipt replay, multiplayer, soak, performance | Publish a private test place and enable Studio API access |
| Audio files / ids | 0 of 34 cues, 0 of 6 tracks; every `assetId = 0` | All sound, music crossfade listening tests | License/upload audio, add ids to `AudioConfig` |
| Pass/product ids | All 10 ids are `0` | Live offers, purchases, receipt processing in production | Create the 5 passes and 5 products, add numeric ids |
| Blender exports | No `.blend`/`.fbx` deliverables | Authored animal/cosmetic meshes, real 3D fitting | Run the exporters on a workstation, upload meshes |
| Studio Play session | Not performed | Every rendered/UI/input/mobile check | Follow `12_STUDIO_HANDOFF.md` |

No placeholder id has been invented to make a feature look enabled.

---

## 3. Gameplay and client

- **No Play-mode evidence.** Lobby, HUD, results, countdown, mobile D-pad, gamepad, settings screen and
  camera have only been source-reviewed or UI-constructed. `run-in-roblox` runs in edit mode;
  `Bootstrap.client.luau` and client `LocalScript`s do not execute.
- **Run start is gated by profile readiness.** If the profile is unavailable, the lobby shows a reason
  and refuses to start; live servers fail closed rather than granting unsaved progress.
- **Fairness is sampled, not proven.** `SafePathValidator` proves a survivable path for the sampled
  entry phase, not every possible phase. The retry ladder and guaranteed fallback template cover the rest.
- **Traffic rendering is client-side.** A modified client can hide vehicles but cannot avoid server
  collision; this is intended, not an anti-cheat guarantee for every exploit.
- **Score weights are untuned.** `rows × 10 + acorn value` is still the Phase 1 formula.
- **No pause service.** Leaving mid-run is treated as an abandoned run; there is no pause/menu freeze.
- **No streaming.** `StreamingEnabled` is off and has not been profiled.

---

## 4. Progression and persistence

- **DataStore is unproven.** Profile migration v1→v4, session leases, autosave, `BindToClose` and
  purchase markers are adapter-tested in Studio memory mode only. A published place must prove
  load/leave/rejoin, lock contention, failure injection and the 16-player/500-run soak.
- **Studio memory profiles are not persistence.** An unpublished place deliberately keeps profiles in
  memory for that session and logs a warning; live servers fail closed instead.
- **Settings round trip is unproven in Play.** Reduced motion/text scale are persisted and applied by
  `UIController`, but no rejoin has demonstrated the restored values. See S18 in `12_STUDIO_HANDOFF.md`.
- **Daily calendar is a list, not a calendar.** The Tasks screen lists seven days; the planned calendar
  form and some reward detail are absent.
- **No full profile screen.** Level, acorns, XP and claims are distributed across the lobby/results/Tasks
  surfaces rather than one profile page.
- **Achievement/mission feedback is mostly textual.** Mission claims and some completion moments do not
  have the unlock presentation used by animals/cosmetics.

---

## 5. Collection, cosmetics and shop

- **Cosmetic meshes are absent.** All 58 cosmetics are procedural/config-driven; no uploaded mesh ids
  exist. Nameplates, trails and accessories are placeholders, not authored art.
- **3D fitting is a viewport preview, not a fitted character.** The four-lease preview cap works, but
  the real item-on-animal fitting pass remains Studio work.
- **No loadouts.** Equipping is per-slot, not saved outfit sets.
- **Shop is intentionally empty.** Every pass/product id is `0`; the UI hides unconfigured offers rather
  than showing dead buttons. No live offer, price, odds or purchase can be observed.
- **Pass perks are not granted.** VIP/nameplate/emote, Double Acorns, bundles, premium trails and revives
  are config copy only. Do not describe them as active.
- **No paid randomness.** There are no caches, so there are no odds to disclose.
- **Ownership is server-backed but not live-tested.** Inventory/purchase markers persist through the
  profile; a real platform purchase has never been replayed.

---

## 6. Leaderboards and social

- **Global/weekly top-10 only.** Friends and Personal tabs are not built; a player outside the top 10 has
  no pinned own-rank row. The lobby shows a personal-best strip instead.
- **Weekly reset is source-defined.** Monday 00:00 UTC keys and separate per-week stores are tested, but
  no live week boundary has been crossed.
- **Studio uses a memory board.** `OrderedDataStore` is used only when `GameId ~= 0`; an unpublished
  place shows `Session board · DataStore is unavailable in this place.`
- **Names are resolved server-side**, but nameplate/animal icon chips are missing.
- **No social graph or events.** Friends, parties, gifting, trading and seasonal events are unspecified;
  no mapping has been invented.

---

## 7. Audio and VFX

- **The game is silent by construction.** `AudioConfig` lists 34 cues and 6 tracks, all with
  `assetId = 0`; `AudioRules.isAudible` refuses playback and the directors create no Sound.
- **No licensed audio files** are in the repository. `assets/audio/LICENSES.md` is an empty inventory.
- **Music crossfade/ducking is source-only.** The directors implement it, but it cannot be heard until an
  id exists.
- **No pooled emitter system.** Pickup sparkles create and destroy Parts; the static tier budget in
  `VfxRules` is enforced, but there is no reuse pool.
- **No unlock radial.** Combo speed lines, near-miss flash, vignette, death flash and sparkle exist;
  speed-line intensity is source-driven by combo and suppressed by reduced motion.
- **Tier caps are safety ceilings, not measurements.** Low/medium/high emitter counts have not been
  profiled at 30 FPS on a low-end device.
- **Reduced motion is source-gated.** Transient VFX and some camera/UI tweens respect it; ambient motion
  is not comprehensively gated and no accessibility pass has been observed.

---

## 8. Security, economy and operations

- **Purchase claims are marked before the grant, with no compensation path.** A crash between marker and
  grant is source-reviewed as a risk; a failed grant releases the claim, but there is no live chaos test.
- **Receipt replay and unknown-product handling are tested against fakes**, not Roblox's live
  `ProcessReceipt` lifecycle.
- **Final save failure releases the lock.** The player may lose the session's last changes; the message
  is implemented but has not been seen in Play.
- **No 16-player or 500-run soak.** Zone isolation, profile leaks and memory growth are unmeasured.
- **No exploit run.** The 20-case matrix in `09_RISK_AND_TESTING_PLAN.md` §3 is a plan, not evidence.
- **No performance run.** Four device tiers remain unmeasured; solver p99 ≤ 6 ms is a target.
- **No rollback drill.** Versioning, place rollback and economy compensation are undefined for release.

---

## 9. Documentation and repository

- The recovery branch `recovery/pc-handover` is not pushed; the remote has no matching branch. Pushing
  requires a non-interactive credential decision.
- The repository has no CI. All checks are local commands documented in `README.md`.
- Historical entries in `CHANGELOG.md` retain their then-current counts (for example 174/174); they are
  not current totals.
- `docs/06_ASSET_PRODUCTION_PLAN.md` describes assets that do not exist as files. It is a plan.

---

## 10. What would change these statements

Each limitation closes only with the named evidence: a Play recording/checklist, a published-place
DataStore run, a live receipt, an uploaded asset/id, a measured performance trace, or a signed gate.
Source changes alone must not move a line from **Partial** to **Verified**.
