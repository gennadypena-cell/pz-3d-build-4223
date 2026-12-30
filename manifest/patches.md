# mod.info patches applied by `scripts/install_pz3d.ps1`

All patches are **idempotent** (running the installer again changes nothing if already applied).
They fix upstream metadata issues that otherwise prevent the mods from loading on Build **42.23**.

| # | File | Original | Patched | Reason |
|---|------|----------|---------|--------|
| 1 | `Barricades3D\common\mod.info` | `require=\ZombieBuddy,\Viewpoint,\ViewpointBarricade` / `loadModAfter=...,ViewpointBarricade` | `VPBarricadeFix` in both lines | The dependency mod was renamed upstream: `ViewpointBarricade` -> `VPBarricadeFix` (Workshop 3841236009). Without it the dependency is reported missing. |
| 2 | `ViewpointVisualFixes\42\mod.info` | `versionMax=42.22` | `versionMax=42.23` | Mod works on 42.23 (verified: `0.10.5 loaded; Viewpoint 0.1.7.2`); stale upper version bound marked it incompatible. |
| 3 | `True Damage\mod.info` and `True Damage\42\mod.info` | `id=True Damage` | `id=TrueDamage` | Build 42.23 rejects mod ids with spaces (`broken modid "True Damage"`) and silently resets `default.txt` to an **empty** list (all mods disabled). `default.txt` must then use `mod = TrueDamage,`. |

## Excluded mods (do NOT add back)

- **Viewpoint Better Terrain 0.3.24** (Workshop 3815223174) — old 42.21-era build (`versionMax=42.21` originally).
  With Viewpoint 0.1.7.2 it crashes the game **when a world starts drawing**:
  `java.lang.ExceptionInInitializerError` in `techjungle.terrain.SceneRuntime` caused by
  `java.lang.NoSuchFieldException: LIGHT_STRIDE` (`techjungle.terrain.SceneRuntime$LightLayout` calls
  `viewpoint.render.SceneData.class.getField("LIGHT_STRIDE")`, and Viewpoint 0.1.7.2 no longer has that field).
  It was removed from the build on 30.12.2026. Do not patch its `versionMax` to 42.23; `Rolling Hills` +
  `Rolling Hills Physics` are the supported hills/terrain mods.
- **Viewpoint True Ballistics 1.4.6** — logs `True Ballistics disabled: a required game method is missing (game update?)`
  on 42.23; excluded.

## Notes

- Patches are applied to the **user mods folder** (`%USERPROFILE%\Zomboid\mods`), not to the Workshop cache.
  If Steam re-downloads/overwrites a mod, just re-run `scripts/install_pz3d.ps1 -SkipDownload` to re-apply.
- Game launcher patches (`-SkipGamePatch` not set):
  - `ProjectZomboid64.bat`: `SET _JAVA_OPTIONS=-javaagent:ZombieBuddy.jar`, `-agentlib:zbNative` prepended to each
    `java.exe` command line (no `--` — direct java rejects it), `-Xmx3072m` -> `-Xmx6144m`.
  - `ProjectZomboid64.json`: `-agentlib:zbNative` first in `vmArgs`, `-Xmx3072m` -> `-Xmx6144m`.
  - Backups: `ProjectZomboid64.bat.bak_orig`, `ProjectZomboid64.json.bak_orig`.
  - `ZombieBuddy.jar`, `ZombieBuddy.jar.zbs`, `zbNative.dll` copied from `mods\ZombieBuddy\libs` to the game root.
- Co-op hosting on a non-Steam repack (FreeTP + GSE Steam emulator): set `-Dzomboid.steam=0` in both launcher files
  (otherwise the client fails to connect to its own server with `Failed,ServerFailedToRespond`), and fill the
  `Mods=` line of `%USERPROFILE%\Zomboid\Server\servertest.ini` with the 51 active mod IDs separated by `;`
  (otherwise the server logs `loadMods(0 mods)` and rejects mismatched clients).
