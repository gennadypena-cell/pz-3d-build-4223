# AI-agent installation instructions — Project Zomboid 42.23 3D build (51 mods)

This document is written for an autonomous AI agent (e.g. Natak's agent) that must reproduce the exact
Project Zomboid Build 42.23.0 + Project Viewpoint 0.1.7.2 3D mod build on a Windows PC.

Read the whole document before running anything. Every fact below was verified on a real Windows machine
(29.12.2026). Do not improvise where a pitfall is documented — all of them were hit during development.

## 1. What the target build is

- Game: **Project Zomboid Build 42.23.0** (Windows, offline/Pioneer installer or any working 42.23 copy).
- Renderer/camera mod: **Project Viewpoint 0.1.7.2** (`viewpoint` `versionMin=42.22`, `versionMax=42.23`).
- Java framework: **ZombieBuddy 2.3.4** (loaded via `-agentlib:zbNative`, JAR approvals required).
- Mods: **51 active mod IDs** (49 Steam Workshop packages, some packages contain 2 mods).
  Full list and load order: `manifest/default.txt`. Workshop mapping: `manifest/mods.json`.

## 2. Critical pitfalls (read first)

1. **Build 42.23 ignores `<GameDir>\mods`.** In the game log the game reported `loadMods(0 mods)` with
   mods only in the game folder. It reads mods from the user profile:
   `C:\Users\<User>\Zomboid\mods\<ModFolder>\...`.
   All 51 mods and `default.txt` MUST be in `%USERPROFILE%\Zomboid\mods`.
2. **Active mod list is `%USERPROFILE%\Zomboid\mods\default.txt`** in the format:
   ```
   VERSION = 1,

   mods
   {
       mod = ZombieBuddy,
       ...
   }

   maps
   {
   }
   ```
3. **Mod IDs may contain only `A-Z a-z 0-9 _ .` (no spaces).** The mod "True Damage" ships with
   `id=True Damage`. A space in an ID breaks parsing of `default.txt` and the game rewrites it to an
   EMPTY file (all mods disabled). Fix: in `True Damage\mod.info` and `True Damage\42\mod.info` replace
   `id=True Damage` with `id=TrueDamage`; use `mod = TrueDamage,` in `default.txt`.
4. **Old mods in `%USERPROFILE%\Zomboid\mods` override new ones** (same mod IDs). Before installing,
   move the old `mods` folder to e.g. `mods_OLD_backup` (do not delete — user may want rollback).
5. **Two Viewpoint addons are intentionally EXCLUDED** from `manifest/default.txt`:
   - `Viewpoint True Ballistics 1.4.6` logs `True Ballistics disabled: a required game method is missing (game update?)` on 42.23.
   - `Viewpoint Better Terrain 0.3.24` (the old 42.21-era build, unpublished for newer Viewpoint) **crashes the game
     when a world starts drawing**: `java.lang.ExceptionInInitializerError ... techjungle.terrain.SceneRuntime` caused by
     `java.lang.NoSuchFieldException: LIGHT_STRIDE` (it reads `viewpoint.render.SceneData.LIGHT_STRIDE`, which no longer
     exists in Viewpoint 0.1.7.2). Do not add it and do not patch its `versionMax` to 42.23.
     `Rolling Hills` + `Rolling Hills Physics` are the supported hills/terrain mods in this build.
6. **`--` argument**: `-agentlib:zbNative -- -Djava...` works in Steam launch options, but direct
   `jre64\bin\java.exe` fails with `Unrecognized option: --`. In `.bat` and `.json` use
   `-agentlib:zbNative` WITHOUT `--`.
7. **ZombieBuddy JAR approval dialog**: every Java mod JAR must be approved once in
   `%USERPROFILE%\.zombie_buddy\mod_approvals.json` (format version 2, see script `Update-Approvals`).
   If entries are missing, ZombieBuddy opens a native dialog "ZombieBuddy Java Mod Approval" and waits
   forever (blocks headless run). The install script pre-fills SHA-256 hashes of all JARs.
8. **Dependencies patched in this build** (done by the script, documented in `manifest/patches.md`):
   - `Barricades3D\common\mod.info`: dependency `ViewpointBarricade` was renamed upstream to `VPBarricadeFix`.
   - `ViewpointVisualFixes\42\mod.info`: `versionMax=42.22` -> `42.23`.
   - `True Damage` id fix (pitfall 3).
   - Java bytecode patches in `patches/jars/` for 10 mods built against older 42.x / Viewpoint APIs (exact list and reasons in
     `manifest/patches.md`): `getPlayers()`/`getObjects()` returning `List`, `PerformanceSettings.useFbos`,
     `InventoryItem.isHeavyItem`, Viewpoint 0.1.7.2 light layout (stride 20), `TorchDraws`, `TorchBeam`, `FrameFill.fill`,
     `SourceEntry`, climbing states, and snow shader injection markers. Original jars are backed up as `*.jar.bak_43fix`.
9. **Memory**: default `-Xmx3072m` is too low for 3D textures. Build uses `-Xmx6144m` (needs ~16 GB RAM;
   the reference machine has 32 GB). Set in both `ProjectZomboid64.bat` and `ProjectZomboid64.json`.
10. **Old 42.21 saves are incompatible** with this mod set/build. Start a new game.

## 3. Prerequisites

- Windows 10/11 x64, ~15 GB free disk space, 16+ GB RAM, discrete GPU recommended.
- Project Zomboid **42.23.0** installed, e.g. `F:\Project Zomboid 42.23.0` (contains
  `ProjectZomboid64.exe`, `ProjectZomboid64.bat`, `ProjectZomboid64.json`, `jre64\`, `projectzomboid.jar`).
- Internet access (SteamCMD anonymous login works; no Steam account/ownership needed for Workshop items).
- PowerShell 5.1+.

## 4. Automated installation (recommended)

```powershell
# From the repository root:
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\install_pz3d.ps1 `
    -GameDir "F:\Project Zomboid 42.23.0"
```

What the script does (all steps are idempotent, backups are created):

1. Downloads `steamcmd.zip` to `%TEMP%\pz-steamcmd` and extracts it.
2. Runs `steamcmd +login anonymous +workshop_download_item 108600 <id> ... +quit` for all 49 workshop IDs
   (retries any missing item individually).
3. Moves old `%USERPROFILE%\Zomboid\mods` to `mods_OLD_backup_<timestamp>` if it contains anything
   except our manifest folders (set `-KeepOldMods` to skip), creates a fresh `mods` folder.
4. Copies only the needed mod folders (from `manifest/mods.json`) into `%USERPROFILE%\Zomboid\mods`.
5. Applies the mod.info patches listed above (Barricades 3D dependency, Viewpoint Visual Fixes versionMax, True Damage id) and injects the Java class patches from `patches/jars/` (step 4b; backups `*.jar.bak_43fix`).
6. Copies `ZombieBuddy.jar`, `ZombieBuddy.jar.zbs`, `zbNative.dll` from `ZombieBuddy\libs` into the game
   folder; patches `ProjectZomboid64.bat` and `ProjectZomboid64.json` (`-agentlib:zbNative`, `-Xmx6144m`).
7. Merges SHA-256 approvals for every `javaJarFile` into
   `%USERPROFILE%\.zombie_buddy\mod_approvals.json`.
8. Writes `manifest/default.txt` to `%USERPROFILE%\Zomboid\mods\default.txt`.
9. Validates: all 51 IDs exist in installed mod.info files and no dependency is missing.

Useful switches: `-SkipDownload` (use already downloaded `%TEMP%\pz-steamcmd\steamapps\workshop\content\108600`),
`-SkipGamePatch` (only install mods), `-KeepOldMods`.

## 5. Manual steps (if not using the script)

```powershell
# 1. SteamCMD
$s = "$env:TEMP\pz-steamcmd"; New-Item -ItemType Directory -Force $s | Out-Null
Invoke-WebRequest "https://steamcdn-a.akamaihd.net/client/installer/steamcmd.zip" -OutFile "$s\steamcmd.zip"
Expand-Archive "$s\steamcmd.zip" $s -Force
$ids = Get-Content .\manifest\workshop_ids.txt
$a = @("+login","anonymous"); foreach($id in $ids){ $a += "+workshop_download_item","108600",$id }; $a += "+quit"
Start-Process "$s\steamcmd.exe" -ArgumentList $a -Wait -NoNewWindow

# 2. User mods folder
$um = "$env:USERPROFILE\Zomboid\mods"
if(Test-Path $um){ Rename-Item $um "mods_OLD_backup_$(Get-Date -Format yyyyMMdd_HHmmss)" }
New-Item -ItemType Directory -Path $um | Out-Null

# 3. Copy only folders listed in manifest/mods.json
$content = "$s\steamapps\workshop\content\108600"
$manifest = Get-Content .\manifest\mods.json -Raw | ConvertFrom-Json
foreach($m in $manifest){ foreach($f in $m.folders){
    Copy-Item "$content\$($m.workshop_id)\mods\$f" "$um\$f" -Recurse -Force } }

# 4. Patches (see manifest/patches.md for exact strings), then copy ZombieBuddy jars to GameDir,
#    patch bat/json, write approvals and default.txt (the script does all of this automatically).
Copy-Item .\manifest\default.txt "$um\default.txt" -Force
```

## 6. Verification (required)

1. Launch `ProjectZomboid64.exe` from the game folder (or the created Desktop shortcut).
2. Wait ~40 s and open the newest `C:\Users\<User>\Zomboid\Logs\YYYY-MM-DD_HH-MM_DebugLog.txt`.

Success criteria:

- `[ZB] ZomboidFileSystem.loadMods(51 mods)` — exactly **51** mods (if 0 -> `default.txt` empty/not read,
  or mods are in the wrong folder; if 52 -> Viewpoint Better Terrain is still enabled, remove it).
- `ViewpointCompleteFixes` loads its fixes (`[ViewpointCompleteFixes] loading 9 fixes`).
- No `ZombieBuddy Java Mod Approval` waiting dialog; log has `Java mod approvals read ...` then mods load.
- No `broken modid` warnings in log.
- Only known harmless errors remain: `AngelCodeFont failed to load page 0 texture` (3 lines at startup),
  `FluidContainerScript ... Large Bucket / Fuel Pump`, ByteBuddy `AntiCheatHitLongDistance` transform error
  (single-player only, harmless), and `[TrueLighting][warn] Viewpoint does not expose ...` (non-fatal).
- `True Ballistics disabled` must NOT appear (mod excluded).
- **Start a NEW single-player game and enter the world** (do not stop at the main menu!). The world must load and
  render without the Viewpoint crash report. A crash at world start with
  `ExceptionInInitializerError ... techjungle.terrain.SceneRuntime` / `NoSuchFieldException: LIGHT_STRIDE` means
  the old `ViewpointBetterTerrain` is still in `mods` + `default.txt` — remove it (see pitfall 5).

3. Optional in-game: Options → Mods should list the 51 mods; main menu after pressing Del opens Viewpoint
   settings (Shaders/Addons). Old saves will not load.

## 7. Post-install tuning (tell the user or do if agent has UI control)

- Press `Del` in game -> Shaders -> pick **HollowLight** (or `trueweathers` for a brighter look).
- Options -> Mods -> Viewpoint True Weathers: disable "Use the True Weathers shader pack" when using Hollow Light.
- Options -> Mods -> Viewpoint Visual Fixes: enable ONLY "Wall-mounted prop alignment"; disable
  "Window surround textures" and "Model clipping".
- Options -> Mods -> Viewpoint Immersive Effects: disable sunglasses/goggles/welding mask/gas mask/helmets
  (Equipment Overlays already draws them).
- Delete -> World -> Levels of detail if VRAM is short: full 3, light 10, sharp floors 8.
- Do NOT enable game texture compression (Viewpoint objects shift/float).

### Co-op host on a non-Steam repack (FreeTP + GSE Steam emulator)

If Co-op -> Host ends with `Failed,ServerFailedToRespond` / `connection-attempt-failed`:

1. In `ProjectZomboid64.bat` and `ProjectZomboid64.json` replace `-Dzomboid.steam=1` with `-Dzomboid.steam=0`
   (the Steam emulator's Steam network cannot connect; the server announces `*** Steam is enabled` and the client fails).
2. In `%USERPROFILE%\Zomboid\Server\servertest.ini` set the `Mods=` line to all 51 active mod IDs from
   `manifest/default.txt` joined with `;` (e.g. `Mods=ZombieBuddy;Viewpoint;...`). Otherwise the server log shows
   `[ZB] ZomboidFileSystem.loadMods(0 mods)` while the client has 51.
3. Restart the game and host again.

## 8. Repository layout

```
README.md                    — human overview (RU)
AGENT_INSTRUCTIONS.md        — this file (agent runbook, EN)
manifest/default.txt         — exact active mod list / load order (51 IDs)
manifest/workshop_ids.txt    — 49 Steam Workshop IDs to download
manifest/mods.json           — workshop_id -> title -> mod folders mapping
manifest/patches.md          — exact mod.info + Java class patches
patches/jars/                - patched .class overlays (injected into mod jars by the installer)
scripts/install_pz3d.ps1     — automated installer/patcher/validator
```

## 9. What is NOT in the repo

The game itself and the 2.5 GB of Workshop mod files are not redistributed. They are downloaded from Steam
Workshop with SteamCMD during installation (the same way the reference machine was built).
