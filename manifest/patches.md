# mod.info patches applied by `scripts/install_pz3d.ps1`

All patches are **idempotent** (running the installer again changes nothing if already applied).
They fix upstream metadata issues that otherwise prevent the mods from loading on Build **42.23**.

| # | File | Original | Patched | Reason |
|---|------|----------|---------|--------|
| 1 | `Barricades3D\common\mod.info` | `require=\ZombieBuddy,\Viewpoint,\ViewpointBarricade` / `loadModAfter=...,ViewpointBarricade` | `VPBarricadeFix` in both lines | The dependency mod was renamed upstream: `ViewpointBarricade` -> `VPBarricadeFix` (Workshop 3841236009). Without it the dependency is reported missing. |
| 2 | `ViewpointBetterTerrain\42\mod.info` | `versionMax=42.21` | `versionMax=42.23` | Mod already works on 42.23 (verified in-game); stale upper version bound marked it incompatible. |
| 3 | `ViewpointVisualFixes\42\mod.info` | `versionMax=42.22` | `versionMax=42.23` | Same reason. |
| 4 | `True Damage\mod.info` and `True Damage\42\mod.info` | `id=True Damage` | `id=TrueDamage` | Build 42.23 rejects mod ids with spaces (`broken modid "True Damage"`) and silently resets `default.txt` to an **empty** list (all mods disabled). `default.txt` must then use `mod = TrueDamage,`. |

## Notes

- `ViewpointBetterTerrain\42\mod.info` also contains `loadModAfter=ViewpointTrueBallistics`. The True Ballistics
  mod is intentionally excluded (incompatible with 42.23, see `AGENT_INSTRUCTIONS.md`), but the stale
  `loadModAfter` reference is harmless and was left untouched on the verified build.
- Patches are applied to the **user mods folder** (`%USERPROFILE%\Zomboid\mods`), not to the Workshop cache.
  If Steam re-downloads/overwrites a mod, just re-run `scripts/install_pz3d.ps1 -SkipDownload` to re-apply.
- Game launcher patches (`-SkipGamePatch` not set):
  - `ProjectZomboid64.bat`: `SET _JAVA_OPTIONS=-javaagent:ZombieBuddy.jar`, `-agentlib:zbNative` prepended to each
    `java.exe` command line (no `--` — direct java rejects it), `-Xmx3072m` -> `-Xmx6144m`.
  - `ProjectZomboid64.json`: `-agentlib:zbNative` first in `vmArgs`, `-Xmx3072m` -> `-Xmx6144m`.
  - Backups: `ProjectZomboid64.bat.bak_orig`, `ProjectZomboid64.json.bak_orig`.
  - `ZombieBuddy.jar`, `ZombieBuddy.jar.zbs`, `zbNative.dll` copied from `mods\ZombieBuddy\libs` to the game root.
