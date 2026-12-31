# Project Zomboid 42.23.0 — 3D build (Project Viewpoint 0.1.7.2 + 51 мод)

Репозиторий содержит **манифест, скрипт автоматической установки и инструкцию для ИИ-агента**,
которые воспроизводят 3D-сборку Project Zomboid Build 42.23.0 с упором на графику и иммерсивность.
Сама игра и файлы модов с Мастерской Steam здесь не распространяются — моды скачиваются с Steam Workshop
через SteamCMD (анонимно) во время установки.

## Состав сборки

- **Игра:** Project Zomboid Build 42.23.0 (Windows x64).
- **Ядро 3D:** Project Viewpoint 0.1.7.2 (Workshop 3809306528) + ZombieBuddy 2.3.4 (Java-фреймворк).
- **Моды:** 51 активный Mod ID (49 пакетов Мастерской, часть пакетов содержит 2 мода).
- Точный порядок загрузки: [`manifest/default.txt`](manifest/default.txt).
- Соответствие «Workshop ID → моды»: [`manifest/mods.json`](manifest/mods.json).
- Список ID для скачивания: [`manifest/workshop_ids.txt`](manifest/workshop_ids.txt).

### Группы модов

| Группа | Моды |
|---|---|
| Ядро / мир | Viewpoint, Viewpoint Complete Fixes, 6336 3D models (PZVoxelStudio), Roofs, 3D Doors/Gates/Garages (патч 42.23), 3D Windows, 3D Curtains & Blinds, Railings 3D, Ceiling Lights, VP Barricade Fix + Barricades 3D, KK's TREE in 3D, Rolling Hills + Physics, Living Props, KK's Shelves 3D, Shelf Contents 3D, Visible Loot |
| Атмосфера / графика | True Weathers & Lighting + Gameplay, Hollow Light (шейдеры), Atmospherics, Atmospheric Light & Smoke, Viewpoint 3D Realistic Lights, Visual Fixes, Texture Fix, Stability Fix, Uplink |
| Иммерсивность / геймплей | Immersive Effects, Equipment Overlays, Recoil & ADS, Advanced Throwables, Advanced Movement, Immersive Driving, Vehicle Interiors, DeadWorks Vehicle Framework + Nomad RV + Dale RV, Visceral (патч 42.23), True Damage, Proper Ragdolls, True Swimming, 3D Helicopter Event, Foraging, Fishing |
| Интерфейс | Viewpoint Interface (патч 0.1.7), Project Viewpoint QOL, PZ3D Minimap, Right Click Fix, Audio Sync Fix |

Исключённые моды (несовместимы или дублируют актуальные): старые версии Viewpoint-аддонов, `Viewpoint's Models Overhaul`
(требует отсутствующий `ViewpointWorkstations3D`), `[42.21 ONLY] Wall Texture Fix for Viewpoint`,
оригинальный `ViewpointUI` (заменён патчем 3842793489), `Isometric No More`, `Smart Cursor`, `VoidFix`,
`No More Room In Hell: Damage`, `Viewpoint True Ballistics` (сам отключается на 42.23: изменился метод игры),
`Viewpoint Better Terrain 0.3.24` (старая сборка под 42.21: при загрузке мира падает с `NoSuchFieldException: LIGHT_STRIDE`
на Viewpoint 0.1.7.2 — вместо неё в сборке `Rolling Hills` + `Rolling Hills Physics`).

## Быстрая установка

Требуется: Windows 10/11 x64, 16+ ГБ ОЗУ, ~15 ГБ на диске, установленная Project Zomboid **42.23.0**, интернет.

```powershell
# из корня репозитория
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\install_pz3d.ps1 `
    -GameDir "F:\Project Zomboid 42.23.0"
```

Скрипт:
1. Скачивает SteamCMD в `%TEMP%\pz-steamcmd` и все 49 предметов Мастерской.
2. Переносит старую папку `%USERPROFILE%\Zomboid\mods` в бэкап `mods_OLD_backup_<дата>` (если там чужие моды).
3. Копирует 51 мод в `%USERPROFILE%\Zomboid\mods` (в Build 42.23 игра читает моды **только оттуда**, папку `mods` рядом с игрой игнорирует).
4. Применяет патчи `mod.info` (см. [`manifest/patches.md`](manifest/patches.md)) и патчи Java-классов из `patches/jars` (совместимость 10 модов с 42.23 / Viewpoint 0.1.7.2; оригиналы jar сохраняются как `*.jar.bak_43fix`).
5. Ставит ZombieBuddy (`ZombieBuddy.jar`, `zbNative.dll`, `-agentlib:zbNative`), патчит `ProjectZomboid64.bat` / `.json` (`-Xmx6144m`).
6. Заранее одобряет все Java-моды в `%USERPROFILE%\.zombie_buddy\mod_approvals.json` (иначе ZombieBuddy показывает диалог одобрения и блокирует запуск).
7. Записывает `default.txt` и валидирует зависимости.
8. Создаёт ярлык на рабочем столе «Project Zomboid 42.23 3D».

Ключи: `-SkipDownload` (использовать уже скачанное), `-SkipGamePatch`, `-KeepOldMods`.

## Проверка после запуска

Через ~40 с после запуска открыть свежий `%USERPROFILE%\Zomboid\Logs\YYYY-MM-DD_HH-MM_DebugLog.txt`:

- `[ZB] ZomboidFileSystem.loadMods(51 mods)` — загружены все **51** мод.
- `[ViewpointCompleteFixes] loading 9 fixes`.
- Нет `broken modid` и нет `True Ballistics disabled`.
- В логе нет ошибок `NoSuchMethodError` / `NoSuchFieldError` / `NoClassDefFoundError` от модов (`ViewpointCompleteFixes`, `ProjectViewpointADS`, `ViewpointAdvancedThrowables`, `FishingView`, `ViewpointTrueWeathers`).

Подробный runbook для ИИ-агента (все грабли и точные критерии приёмки): [`AGENT_INSTRUCTIONS.md`](AGENT_INSTRUCTIONS.md).

## Кооп на репаке без Steam (FreeTP/GSE)

Если хостишь Co-op → Host и получаешь `Failed,ServerFailedToRespond`: в `ProjectZomboid64.bat` и `ProjectZomboid64.json` замени `-Dzomboid.steam=1` на `-Dzomboid.steam=0` (эмулятор Steam не умеет Steam-сеть), а в `%USERPROFILE%\Zomboid\Server\servertest.ini` в строку `Mods=` впиши все ID из `manifest/default.txt` через `;` (иначе сервер стартует с `loadMods(0 mods)`).

## Настройка после первого входа

- `Del` → Shaders → выбрать **HollowLight** (или `trueweathers` для более светлой картинки).
- Options → Mods → **Viewpoint True Weathers**: выключить «Use the True Weathers shader pack» (если выбран Hollow Light).
- Options → Mods → **Viewpoint Visual Fixes**: оставить только **Wall-mounted prop alignment**.
- Options → Mods → **Viewpoint Immersive Effects**: выключить очки/маски/шлемы (Equipment Overlays уже рисует их).
- При нехватке видеопамяти: `Del` → World → Levels of detail: full 3, light 10, sharp floors 8.
- Не включать сжатие текстур игры (объекты Viewpoint поедут).
- Старые сохранения 42.21 несовместимы — только новая игра.
