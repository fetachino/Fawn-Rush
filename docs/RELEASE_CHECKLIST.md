# Release checklist

Phase 10 go/no-go sheet. **Nothing here is signed.** Automated edit-mode tests are green; every item
that requires Play, a published place, a platform id, an uploaded asset or a device measurement is open.

Last updated: 2026-11-25 · branch `recovery/pc-handover`.

---

## 0. Current result

| Area | State | Evidence |
|---|---|---|
| Build | Pass | `rojo build` produces a place |
| Automated suites | Pass | 184/184 in Studio edit mode |
| UI construction harness | Pass | `[ui] ok=true` |
| Server boot harness | Pass | `[boot] ok=true err=nil` |
| Play-mode gameplay | **Not run** | — |
| Rendered UI / device matrix | **Not run** | — |
| Published DataStore | **Not run** | — |
| Live purchase/receipt | **Not run** | all ids `0` |
| Exploit matrix | **Not run** | — |
| Performance tiers | **Not run** | — |
| 10-hour soak | **Not run** | — |
| Audio listening | **Blocked** | 0 assets configured |

**Release decision: NO-GO.** Do not flip this line without the sign-off in §9.

---

## 1. Owner inputs (blocking)

- [ ] Private published testing place exists; Studio API access enabled for it.
- [ ] 5 pass ids and 5 product ids supplied and entered in `MonetizationConfig` (no `0` remains).
- [ ] Audio files licensed, uploaded and their numeric ids entered in `AudioConfig`; update
      `assets/audio/LICENSES.md` and `EXPECTED_CUES`/`EXPECTED_TRACKS` only if the catalogue changes.
- [ ] Blender exports generated/imported if authored meshes are in scope; otherwise accept procedural art
      in `KNOWN_LIMITATIONS.md`.
- [ ] Decision recorded on pushing `recovery/pc-handover` or merging it to `main`.

---

## 2. Local preflight (repeatable)

Run from the repository root in PowerShell:

```powershell
rojo build default.project.json -o C:/Users/abald/AppData/Local/Temp/fr/FawnRush.rbxl
run-in-roblox --place C:/Users/abald/AppData/Local/Temp/fr/FawnRush.rbxl --script tools/runtests.server.lua
run-in-roblox --place C:/Users/abald/AppData/Local/Temp/fr/FawnRush.rbxl --script tools/uicheck.server.lua
run-in-roblox --place C:/Users/abald/AppData/Local/Temp/fr/FawnRush.rbxl --script tools/bootcheck.server.lua
rojo sourcemap default.project.json --output sourcemap.json
luau-lsp analyze --sourcemap=sourcemap.json --definitions=C:/Users/abald/AppData/Local/Temp/fr/globalTypes.d.luau --ignore="assets/**" src
```

- [ ] Build succeeds.
- [ ] `[runner] FINAL passed=184 failed=0`.
- [ ] `[ui] ok=true` with every screen flag `true`.
- [ ] `[boot] ok=true err=nil`; the expected 15 remotes are present.
- [ ] `luau-lsp` reports no **new** error. Known pre-existing: `SessionController.luau(62,2)` key
      `startRun`; do not treat it as a release pass.
- [ ] `selene` on changed files: 0 errors, 0 parse errors. Repo-wide cleanup is still open.
- [ ] `git status --short` is clean and the commit is recorded.

Expected suite cumulative totals: 16, 57, 87, 101, 163, 174, 184.

---

## 3. Studio Play — functional

- [ ] Lobby renders on a 6-inch phone emulation and desktop; no clipped panel or placeholder text.
- [ ] World selector: five worlds, locked/unlocked states match the profile, selection persists in-session.
- [ ] Start a run: countdown, zone isolation, HUD distance/score/acorns, D-pad, keyboard, gamepad.
- [ ] Movement: step cadence, buffer, held-input running, jump arc and landing.
- [ ] Traffic: all four lanes, near miss, combo ladder, collision freeze, results card.
- [ ] Results: score, best, XP/level-up animation, Retry and Lobby both work.
- [ ] Profile sync: level/acorns/XP bar, daily claim, Tasks missions/achievements/daily list.
- [ ] Settings: reduced motion and text scale apply immediately, save, and restore after rejoin
      (requires §4).
- [ ] Collection: ownership, equip/unequip, preview cap of four; no unowned item is equippable.
- [ ] Customize: slot tabs, purchase/equip copy, fit warnings.
- [ ] Unlock reveal: seven rarity presentations; reduced motion suppresses motion.
- [ ] Leaderboard: Global/Weekly tabs, own-row highlight, empty/stale/session-board states.
- [ ] Shop: with all ids `0`, no offer is shown and no dead button exists.
- [ ] Lobby `BOARDS`, `TASKS`, `SETTINGS` entries route and back-navigate.

Reference: `11_PHASE2_VERIFICATION.md` §2–4 and `12_STUDIO_HANDOFF.md` §3.

---

## 4. Published-place persistence

- [ ] Load a new profile, earn XP/acorns, leave, rejoin: values match.
- [ ] Toggle reduced motion/text scale, leave, rejoin: values and scale match (S18).
- [ ] Claim daily reward once; second attempt is refused after rejoin.
- [ ] Two servers open the same profile: second is refused by the session lease.
- [ ] Kill the server during autosave; last successful save survives and the player can rejoin.
- [ ] Force final-save failure; the player sees the save warning, not a silent loss.
- [ ] Weekly board rolls over at Monday 00:00 UTC (or a controlled epoch test) and clears.

---

## 5. Purchases and receipts (after ids exist)

- [ ] Each of the 5 passes grants its configured perk exactly once.
- [ ] Each of the 5 products grants acorns exactly once.
- [ ] `ProcessReceipt` replay returns the completed state; no double grant.
- [ ] Cancel/unknown product/player-leaves-mid-purchase are handled without granting.
- [ ] A failed grant leaves a retryable claim; no stuck purchase.
- [ ] Ownership persists across rejoin; equipped pass cosmetics render.
- [ ] No paid randomness or cache exists, so no odds disclosure is required.

---

## 6. Performance and soak

- [ ] Low tier (phone): 30 FPS target during a full run; record average/1% low.
- [ ] Medium/high tiers: no frame spike above the `09` §5.2 budget.
- [ ] Solver p99 ≤ 6 ms; chunk generation and safe-path validation measured.
- [ ] Emitter caps hold under repeated pickups/near misses; no Sound leak (audio ids `0` today).
- [ ] 16 simulated players for 10 hours: no zone/profile leak; memory growth ≤ 5%.
- [ ] 500 runs on one server with no state corruption or unbounded instance growth.

---

## 7. Exploit and abuse matrix

- [ ] All 20 cases in `09_RISK_AND_TESTING_PLAN.md` §3 executed and recorded.
- [ ] Client cannot submit rows, grant currency, change ownership, skip world locks or forge run end.
- [ ] Rate limits hold under a burst; malformed remotes are refused without server errors.
- [ ] A modified client cannot gain rewards by hiding traffic or teleporting steps.

---

## 8. Release packaging

- [ ] Version and changelog entry prepared; `CHANGELOG.md` current slice on top.
- [ ] `KNOWN_LIMITATIONS.md` reviewed and every open item either accepted or closed.
- [ ] Place saved/published with the intended universe and private test access.
- [ ] Rollback plan: previous place version and economy compensation procedure written down.
- [ ] Owner signs the go/no-go row.

---

## 9. Sign-off

| Role | Name | Decision | Date |
|---|---|---|---|
| Owner / product | — | **NO-GO** | — |
| Engineering | — | Pending Play/live gates | — |
| QA | — | Pending matrix/soak | — |

A checked box requires the named evidence. Source review, a passing unit test, or "it looks right" is
not sufficient for Play, live DataStore, purchase, performance or device items.
