📦 Badga's Box of Boom (Ess 0.9.0+)  
   
 A synchronized airstrike & ordnance spawning system for *Mercenaries 2*  
Two families live in this repo:  
- **Ordnance drops** — FX-synced spawns of tactical nukes, fuel-air bombs, cluster  
   
 munitions, cruise missiles and artillery, timed and vertically locked to the  
   
 projectile's real impact point. (Nukes are near-instant and still have issues to fix.)  
- **Satellite designator strikes** — the game's own satellite targeting view, driven from  
   
 a hotkey, with an ordnance menu and (in the multi fork) packages, spreads and repeats.  
  
---  
⚙️ Requirements  
- **Essential Mod (Ess)** — written against **0.9.0** (the current shipment build).  
   
 The older ordnance scripts only need v0.3.0+; the satellite scripts use the  
 `Ess.UI.Menu` / `Ess.Gfx.widget` API and will not draw without it.  
- **lua_bridge.asi** with its loader enabled (`loader_enabled = 1`) — this is what runs  
   
 the `OnKey/` scripts and what `Loader.Printf` writes to the log.  
- *Mercenaries 2: World in Flames*  
- Ferdi's AIO Menu (optional, recommended for GUI access to the ordnance family)  
Neither satellite script *needs* Ess: without it, the hotkey falls back to firing the  
   
 plain vanilla satellite bomb at the reticle. You lose the menu, nothing else.  
  
---  
📥 Implementation Methods — Ordnance Drops  
Three versions, to match your modding workflow.  
🔹 Method 1: Ferdi's AIO Menu (Drop-in Script)  
   
 **File:** `SpawnOrdnance.lua`  
   
 **Best for:** a ready-made GUI menu, zero configuration.  
1. Paste the contents of `SpawnOrdnance.lua` into Ferdi's menu.  
2. Launch the game, open Ferdi's menu, navigate to **Ordnance Drops**.  
3. Everything is wrapped as `local`, so the script is self-contained.  
🔹 Method 2: ESS OnLoad Framework (Global API)  
   
 **File:** `SpawnOrdnanceFunctions.lua`  
   
 **Best for:** calling ordnance functions from other scripts or custom menus.  
1. Place it in your Ess `mods/` or `OnLoad/` directory.  
2. Functions are deliberately **not** `local` — they land in the global `_G`.  
3. Call them from anywhere:  
4.   
```  
spawnNuke(tx, tz, ty, 100)  
 dropOrdnance(ctx, "Cluster Bomb Projectile", 70, 90, "distance", 90, -90, "CLUSTER", -2)  
   
```  
🔹 Method 3: OnKey Bindings (Quick Spawn)  
   
 **Files:** `NukeSingle.lua` \& `NukeBurst.lua`  
   
 **Best for:** instant keybind triggers for nukes, no menu.  
1. Place both files in `<game>/scripts/OnKey/`.  
2. In `<game>/scripts/lua_loader.ini`, under `[OnKey]`:  
3.   
```  
[OnKey]  
 NukeSingle.lua=f7  
 NukeBurst.lua=f8  
   
```  
4.   
 The bridge reads this file when it captures the Lua VM — **restart the game** after  
   
 editing it (a main-menu round-trip re-scans `OnKey/` too, but a restart is certain).  
5. Press the key: a single nuke, or an 8-warhead ring, FX timed to match.  
(There is no `[Keybinds]` section and no `ess_loader.ini` in this setup — keys live in  
   
 `lua_loader.ini`, one `script.lua=key` line per binding. Keys already spoken for in the  
   
 default set: f3, f4, f5, f7, f8, f9, grave.)  
  
---  
🛰️ Satellite Designator Strikes  
**Files:** `SatDesignator.lua` (F3) and `SatDesignatorMulti.lua` (F5)  
   
 **Best for:** pointing the satellite at something and actually choosing what lands on it.  
  
|  |  |  |  
| - | - | - |  
| **File** |  **Hotkey** |  **What it is** |  
| `SatDesignator.lua` |  **F3** |  v15 — the satellite view on a hotkey, ordnance menu, one round per pick. |  
| `SatDesignatorMulti.lua` |  **F5** |  fork — everything v15 does, plus packages: count, ring spread, gap, a built-in carpet line, and repeat-last. |  
  
   
They are independent: separate state, separate support identity, separate hotkey, and  
   
 they can be open at the same time. F3 for the precise thing, F5 for the area one.  
**Installing**  
1. Copy both `.lua` files into `<game>/scripts/OnKey/`.  
2. Add their bindings to `<game>/scripts/lua_loader.ini`:  
3.   
```  
[OnKey]  
 SatDesignator.lua=f3  
 SatDesignatorMulti.lua=f5  
   
```  
4. Restart the game (see the note about the binding table above).  
5. Check `scripts/lua_bridge.log` for `OnKey f3: queued SatDesignator.lua`. If the file  
   
 name in that line is stale, the bridge still has an old binding — restart again.  
**Playing it**  
1. Press **F3** (or F5). The satellite view opens over the map, camera above your  
   
 character. Aim with the mouse; the reticle picks up whatever is under it.  
2. Press the key again. The ordnance menu opens *without* closing the view — you keep  
   
 aiming while you pick.  
3. Pick an ordnance. The view tears down, the round goes on the reticle point, and the  
   
 FX chain runs to the impact.  
4. Press the key again to close the menu and keep looking around. **Cancel Strike** tears  
   
 the whole thing down.  
Notes:  
- The reticle only means something **while the view is up**. Once it closes, it is back  
   
 over your character — which is why a drop reads the target *before* the teardown.  
- If you move the reticle a long way after the menu opens, the round lands where the  
   
 reticle is when you pick, not where it was.  
- Moving more than a few units mid-designation can abort the view; press the key again.  
**The menu — F3 (v15)**  
  
|  |  |  |  
| - | - | - |  
| **Section** |  **Entry** |  **Does** |  
| — |  Satellite Bomb (vanilla flyby) |  the game's own satellite strike at the reticle. |  
| DIRECT DROPS |  11 ordnance types |  one round, on the reticle. |  
| CAMERA HEIGHT |  Lower / Higher / Reset |  moves the satellite camera (25-unit steps, 40–400). |  
| EXIT |  Cancel Strike |  closes the menu and tears the designator down. |  
  
   
**The menu — F5 (multi-strike)**  
Everything above, plus:  
  
|  |  |  |  
| - | - | - |  
| **Section** |  **Entry** |  **Does** |  
| DIRECT DROPS |  11 ordnance types |  a **package** of them (see PACKAGE). |  
| PACKAGE |  Salvo rounds |  how many rounds one pick sends: x1, x2, x3, x5. |  
| PACKAGE |  Spread |  ring radius in units: 0, 10, 20, 40, 80. `0` = a column on one point. |  
| PACKAGE |  Gap |  seconds between rounds: 0, 0.35, 0.8, 1.5. |  
| PACKAGE |  Carpet line |  `MrxCarpetBomb`'s own numbers, built in: 7 lines x 5, 15 apart, 0.35 s. |  
| PACKAGE |  Repeat last package |  the last package again, same point, new ring rotation. No view, no reticle needed. |  
  
   
Each cycler shows the current value and the next one. Rotation is randomised per package,  
   
 so two salvos on the same spot never land identically.  
**Ordnance**  
Same eleven entries in both files:  
Gunship Shell, Heavy Artillery, Rocket Artillery, Cluster Bomb, Laser Guided Bomb,  
   
 Fuel Air Bomb, Smart Bomb, Daisy Cutter, Cruise Missile, MOAB, Tactical Nuke.  
**Console API**  
Both scripts publish a global (use it from `EssLuaConsole`, bound to grave by default \[UNTESTED\]):  
```  
-- SatDesignator (F3)  
 SatDesignator.open()      -- open the view  
 SatDesignator.menu()      -- open the view (if needed) + the menu  
 SatDesignator.close()     -- tear down without dropping  
 SatDesignator.fire()      -- the vanilla satellite bomb at the reticle  
 SatDesignator.drop("MOAB")-- one round, by label  
 SatDesignator.zoom(150)   -- camera height above the character  
 SatDesignator.diagnose()  -- dump state to the log  
   
 -- SatDesignatorMulti (F5): all of the above, plus  
 SatDesignatorMulti.salvo(5)     -- rounds per package  
 SatDesignatorMulti.spread(40)   -- ring radius  
 SatDesignatorMulti.gap(0.8)     -- seconds between rounds  
 SatDesignatorMulti.carpet()     -- the built-in carpet line  
 SatDesignatorMulti.repeat()     -- last package again  
   
```  
`diagnose()` is the first thing to run when something looks wrong — it prints the owner  
   
 guid, the overlay's activation flag, which resident modules resolved, and (multi) the live  
   
 package settings and the last point fired.  
**Knobs in the file**  
  
|  |  |  |  
| - | - | - |  
| **Knob** |  **Default** |  **Purpose** |  
| `ZOOM` / `ZOOM_MIN` / `ZOOM_MAX` / `ZOOM_STEP` |  100 / 40 / 400 / 25 |  satellite camera height above the character. Resident default is 170. |  
| `RADIUS` |  100 |  map radius handed to `SetPDAMapMode`. Lower the camera and the edges can show empty ground; drop this with it. |  
| `DROP_SETTLE` |  0.4 |  pause between teardown and the round going, so the camera is back on you first. |  
| `FAB_HEIGHT_OFFSET` / `FAB_CLOUD_ROLL_DEG` |  0 / 0 |  fuel-air cloud height and roll (0 = locked to 12 o'clock). |  
| `SALVO`, `SALVO_STEPS` |  3, {1,2,3,5} |  *multi only* — package size and its cycle. |  
| `SPREAD`, `SPREAD_STEPS` |  20, {0,10,20,40,80} |  *multi only* — ring radius and its cycle. |  
| `GAP`, `GAP_STEPS` |  0.35, {0,0.35,0.8,1.5} |  *multi only* — seconds between rounds. |  
| `CARPET_LINES` etc. |  7 lines, 5 per line, 15 apart, 0.35 s, +100 |  *multi only* — the built-in carpet line. |  
  
   
Knob values set in the menu or the console live in the module state  
   
 (`__satdesMultiState`), not in the file, so they survive the script being re-run every  
   
 press — but they reset when the game does.  
**The log**  
`scripts/lua_loader_printf.log`, tagged:  
- `[satdes]` — the F3 script.  
- `[satdesm]` — the F5 script.  
A normal open reads: viewport open, `Commence(true)`, then a `[verify]` line 1.2 s later  
   
 reporting the overlay and its activation flag. That line is the fastest way to tell a  
   
 broken view from a slow one.  
**Troubleshooting — satellite strikes**  
  
|  |  |  
| - | - |  
| **Symptom** |  **What it means** |  
| Key does nothing, no log line |  the binding is not in `lua_loader.ini`, or the game has not re-read it. Restart. |  
| Key does nothing, log says "queued" but no `[satdes]` |  the script errored on load — the traceback is in the same log. |  
| Menu reports open but paints nothing |  the satellite view slept the HUD widget the menu draws in. v15+ wakes it in `showMenu()`; the log says what both sides reported. |  
| View goes dark when re-entering |  re-entry needs the engine's exit transition to finish — the 0.8 s nudge, not 0.3 s. Press again. |  
| "no target under the reticle" |  the reticle is over sky or nothing. Aim at something, or the drop is skipped rather than fired on your head. |  
| Two designators stacked |  the view was re-entered too fast. Cancel Strike, then reopen. |  
| Charges you fuel or a freebie |  the support identity keys (`SatDesTestStrike` / `SatDesMultiStrike`) collided with something. They should not. |  
| Without Ess: hotkey fires a bomb, no menu |  expected — that is the v13 fallback. |  
  
   
  
---  
🎮 How to Use — Ordnance Drops  
1. Trigger your chosen implementation (menu selection, custom script call, or keybind).  
2. The projectile spawns **safely ahead** of your current position, accounting for terrain  
   
 and blast radius.  
3. Visual effects (shockwaves, fireballs, submunitions) are timed and vertically locked to  
   
 the projectile's actual detonation point.  
4. A toast notification confirms deployment.  
Open **Ordnance Drops**, select an entry, wait for the Laser ready toast, paint the target.  
   
 The ordnance spawns above the painted point, FX are timed to the fall distance, and the  
   
 designator clears automatically afterwards. If it gets stuck, use `Clear Designator`.  
  
---  
📝 Changelog  
Satellite designator strikes (new)  
- Added: `SatDesignator.lua` (F3, v15) and `SatDesignatorMulti.lua` (F5, the multi-strike fork).  
- The satellite view on a hotkey, with the ordnance menu drawn inside it.  
- Minigame (sector) suppression, so designation is instant — no timing dial, saved and  
   
 restored so vanilla supports keep theirs.  
- Camera height control on the designator (lower = closer, better LOD).  
- Menu wake fix: the view sleeps the HUD widget Ess draws in; `showMenu()` wakes it.  
- Multi fork: packages (salvo x spread x gap), ring geometry with a per-package rotation,  
   
 the built-in `MrxCarpetBomb` line, and repeat-last-package without a view.  
- Graceful degradation: no Ess, the hotkey fires the vanilla satellite bomb.  
- Console API and `diagnose()` on both.  
Native Designator Overhaul (ordnance family)  
- Added: native laser designator flow; session token against stale callbacks; input/UI  
   
 suppression around equip and clear; explicit FX routing (DEFAULT, CLUSTER, FAB, NUKE);  
   
 fall-time FX timing; `Clear Designator`; cleaner failure handling for missing APIs;  
   
 maintenance helpers (`apiCall`, `safe`, `after`, `impactY`, `fallTime`).  
- Changed: old custom player-relative aim replaced by native `Airstrike.EquipDesignator`;  
   
 ordnance now spawns from the painted target position; FX no longer based on guessed  
   
 timings; Heavy Artillery uses the normal designator entry; FAB cloud roll and height  
   
 locked; code reorganised into tuning, helpers, FX, ordnance table, strike system,  
   
 designator system, menu builder.  
- Fixed: stale designator callbacks; duplicate spawn risk; repeat-use designator  
   
 weirdness; menu/control conflicts during repeated artillery use (workaround noted, but  
   
 unbinding the arrow keys in the game's `.ini` is better); FX firing on the wrong  
   
 ordnance; FAB cloud orientation and depth; nuke FX and shockwave timing; cluster FX  
   
 routing; default shockwave presence; helper clutter; old experimental targeting.  
- Removed: `resolveAim` and the fallback targeting logic; the custom player-relative aim  
   
 stack; stale callback risk from old designator equips; hardcoded close-but-not-close-  
   
 enough FX timings; duplicate helpers; alt-name fallbacks; scattered experiments.  
✨ FX Routing  
   
 FX are explicitly routed by ordnance type.  
**DEFAULT** — most shells, bombs and missiles. Explosion + ground shockwave.  
**CLUSTER** — Cluster Bomb. Multiple sub-explosions around the impact point + shockwave.  
**FAB** — Fuel Air Bomb. Raised cloud, fuel/debris staging, flash, shockwave, sound cue,  
   
 directed cloud spawn. Tuning: `FAB_HEIGHT_OFFSET = 0` (cloud at the impact point) and  
   
 `FAB_CLOUD_ROLL_DEG = 0`, which locks the cloud orientation to 12 o'clock.  
**NUKE** — Tactical Nuke. Nuke cloud, then the delayed ground shockwave.  
🛠️ Customization — Ordnance Family \[ORIGINAL, DEPRECATED\]  
```  
dropOrdnance(ctx, name, radius, height, triggerType, triggerVal, velocity, fxType, fxAlt)  
   
```  
  
|  |  |  
| - | - |  
| **Parameter** |  **Purpose** |  
| `name` |  projectile template string, e.g. `"Smart Bomb Projectile"` |  
| `radius` |  safe spawn distance ahead of the player (m) |  
| `height` |  drop altitude relative to player Y |  
| `triggerType` |  `"distance"` or `"impact"` |  
| `triggerVal` |  distance/time threshold before detonation |  
| `velocity` |  downward drop speed (negative = gravity) |  
| `fxType` |  `"IMPACT"`, `"CLUSTER"` or `"FAB"` |  
| `fxAlt` |  minimum height buffer, keeps FX above ground |  
  
   
🛠️ Customization — Ordnance Family \[CURRENT\]  
   
 Table-driven. Add or modify entries in the ORDNANCE table:  
```  
{  
     label  = "Custom Bomb",  
     proto  = "Custom Bomb Projectile",  
     height = 80,  
     vel    = -90,  
     dist   = 90,  
     fx     = "DEFAULT",  
 }  
   
```  
  
|  |  |  
| - | - |  
| **Field** |  **Description** |  
| `label` |  menu entry name |  
| `proto` |  template string used by `Airstrike.SpawnOrdnance` |  
| `height` |  spawn altitude above the target |  
| `vel` |  downward velocity, used for the fall-time calculation |  
| `dist` |  distance trigger / fall distance used for FX timing |  
| `fx` |  `DEFAULT`, `CLUSTER`, `FAB` or `NUKE` |  
  
   
FX fire after `fallTime = dist / abs(vel)`. Impact altitude is derived from the target  
   
 position, spawn height, velocity and fall distance, then clamped so FX do not bury  
   
 themselves underground.  
Other tuning values: `INPUT_SETTLE_TIME`, `CLEAR_SETTLE_TIME`,  
   
 `DESIGNATOR_SETTLE_TIME`, `FAB_HEIGHT_OFFSET`, `FAB_CLOUD_ROLL_DEG`.  
**Example — a custom quick-spawn keybind:**  
```  
Ess.Input.bind("F5", function()  
   dropOrdnance(nil, "MOAB Projectile", 150, 120, "distance", 130, -65, "IMPACT", 0)  
 end)  
   
```  
  
---  
⚠️ Troubleshooting — Ordnance Family  
  
|  |  |  
| - | - |  
| **Issue** |  **Solution** |  
| Menu doesn't appear |  Ess is loaded and Ferdi's scanner is enabled. Check the log for load errors. |  
| FX spawn underground |  raise `fxAlt` to 2 or 5 on that entry. |  
| Projectile doesn't detonate |  some use `"distance"` triggers; don't stand close during the fall. |  
| Missing dependencies |  needs `Ess.Safe.call`, `Ess.Loop` and `Airstrike.SpawnOrdnance`. |  
| `ctx` vs `ba` mismatch |  the menu uses category aliases; pass the right context variable. |  
  
   
A proper troubleshooting procedure for this family is still to come — for now, message me  
   
 with issues and I'll do my best.  
  
---  
🙏 Credits & Disclaimer  
- Built for the **Essential Mod (Ess)** framework (0.9.0)  
- Native satellite and laser designator integration for the Mercs 2 ordnance flow  
- FX synchronization & detonation timing tuned for cinematic accuracy  
- Huge thanks to Wally, Ferdi, Cos, and the M2/menace.pro modding community for their time and contributions  
Disclaimer: single-player/freeplay use only, not intended for competitive or networked play  
   
 — do so at your own risk. May cause unexpected behaviour in heavily modded environments.  
   
 Use irresponsibly and enjoy the firepower.  
