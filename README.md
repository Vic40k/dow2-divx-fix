# Dawn of War II — `DivxDecoder.dll` Crash Fix (`0xC0000409`)

Fixes the **BugSplat / `0xC0000409` (`STATUS_STACK_BUFFER_OVERRUN`)** crash in `DivxDecoder.dll` when launching **Warhammer 40,000: Dawn of War II** (Base, *Chaos Rising*, *Retribution*, and *Anniversary Edition*) or starting a mission/match on modern CPUs (especially AMD Ryzen APUs/mobile CPUs) **while keeping all intro movies, cutscenes, and animated unit portraits working**.

---

## Root Cause

`DivxDecoder.dll` contains a CPU-detection routine that reads the 48-byte `CPUID` processor brand string (`0x80000002`–`0x80000004`) onto the stack and copies it into a 48-byte caller buffer using an unbounded `strcpy()` (looping until `\0`).

On modern CPUs whose 48-byte brand string is padded with spaces and contains **no null terminator** within those 48 bytes (for example, `"AMD Ryzen 7 5800HS with Radeon Graphics         "`), `strcpy()` reads past the buffer, copies the return address onto the caller's stack, and overwrites the MSVC `/GS` stack security cookie — triggering an immediate `0xC0000409` crash whenever any `.avi` video or commander portrait plays.

## What the Patch Does

The brand string is never used for video decoding. This patcher changes **1 byte** (`0x72` → `0xEB`, `jb` → `jmp`) in `DivxDecoder.dll` to skip the buggy brand-string copy cleanly while keeping all CPU feature detection (MMX/SSE/SSE2/SSE3/SSSE3) intact.

Works automatically for both:
- **Dawn of War II / Chaos Rising** (`DivxDecoder.dll`, 434 KB)
- **Dawn of War II - Retribution** (`DivxDecoder.dll`, 503 KB)

---

## Usage

1. Download `fix_divx.bat` and `fix_divx.ps1` into the same folder.
2. Double-click **`fix_divx.bat`** — it automatically finds your Steam *Dawn of War II* installations, backs up `DivxDecoder.dll` to `DivxDecoder.dll.bak`, and applies the 1-byte fix.
3. Launch the game normally (you no longer need `-nomovies` or renaming `Movies`).

To revert:
```bat
fix_divx.bat -Restore
```

## Credits

- **Reverse engineering, root cause analysis & patcher script:** Antigravity (Google DeepMind)
- **Bug report, testing & repository:** Vic40k

---

## Описание на русском

Исправляет вылет (**BugSplat / `0xC0000409`**) в `DivxDecoder.dll` при запуске **Dawn of War II** (*Anniversary Edition*, *Chaos Rising*, *Retribution*) и в начале матчей на современных процессорах (особенно AMD Ryzen со встроенной графикой) — **при этом все ролики и видео-портреты продолжают работать**.

### Причина
Старый `DivxDecoder.dll` считывает 48-байтное название процессора через `CPUID` и копирует его обычным `strcpy()` в буфер на 48 байт. У многих современных процессоров (например, `AMD Ryzen 7 5800HS with Radeon Graphics`) эта строка добита пробелами до 48 символов без нулевого байта `\0`, из-за чего происходит переполнение стека и мгновенный краш.

### Как использовать
1. Скачайте `fix_divx.bat` и `fix_divx.ps1` в одну папку.
2. Запустите **`fix_divx.bat`** — скрипт сам найдёт установленные *Dawn of War II* и *Retribution* в Steam, сделает резервную копию `DivxDecoder.dll.bak` и пропатчит 1 байт (`72` → `EB`).
3. Запускайте игру как обычно (параметр `-nomovies` больше не нужен).

### Авторы
- **Реверс-инжиниринг, анализ дампа и скрипт патчера:** Antigravity (Google DeepMind)
- **Тестирование и публикация:** Vic40k

*(Примечание: оригинальный `DivxDecoder.dll` не распространяется в репозитории из уважения к авторским правам — скрипт аккуратно патчит локальный файл пользователя.)*
