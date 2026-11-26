# Audio assets — none supplied

This repository contains **no audio files**. `src/shared/Config/AudioConfig.luau` lists the intended
catalogue (34 cues and 6 tracks), but every entry has `assetId = 0`. The client directors treat a zero
id as missing and create no Sound, so the game is silent by design rather than failing.

| Item | State |
|---|---|
| Cue slots | 34 listed, 0 configured |
| Music tracks | 6 listed, 0 configured |
| Licensed files in this directory | 0 |
| Uploaded Roblox audio ids | 0 |

## Before adding a file

1. Confirm the licence permits use in a Roblox experience and records the required attribution.
2. Keep the original file out of the built place unless it is intentionally shipped; upload to Roblox
   and use the numeric audio id, not a local path.
3. Add an entry below with the cue/track key, source URL, author, licence and the numeric id.
4. Replace the matching `assetId = 0` in `AudioConfig`; do not add a new cue without updating the
   expected count, the catalogue summary and the Phase 9 tests.

## Attribution log

| Key | File / source | Author | Licence | Roblox asset id |
|---|---|---|---|---|
| — | none | — | — | — |

No licence is asserted for audio that does not exist in this repository.
