# Antigravity CLI One-Click Kit (unofficial)

A Windows helper that installs, runs and manages Antigravity CLI (`agy`) by **choosing a number**. The menu is in **Korean**.

[한국어](./README.md) · **English** · version **0.9.0 (pre-release)**

Korean one-page guides: [START_HERE_KO.txt](./START_HERE_KO.txt), [TROUBLESHOOT_KO.txt](./TROUBLESHOOT_KO.txt), [COMMANDS_KO.txt](./COMMANDS_KO.txt)

> **Read before use**
>
> 1. This kit is **unofficial**. It is not made, endorsed or sponsored by Google.
> 2. **A real install, a real uninstall, sign-in, sign-out and update are not verified.** They were only tested against fake environments. See [Verification status](#verification-status).
> 3. The Antigravity terms contain a **clause restricting access to the service through third-party tools**. This kit only runs the official install command and the official program, but **no confirmation that this is allowed has been obtained.** Read the [terms](https://antigravity.google/terms/) yourself.
> 4. The AI **can read and change files in the folder you choose.** Back up important files first.
> 5. Menu `[9]` **really deletes files.**

## Requirements

- 64-bit Windows with Windows PowerShell 5.1 (included in Windows)
- Internet access and a Google account
- The kit does not ask for administrator rights.
- For pricing and limits see the [official pricing page](https://antigravity.google/pricing/).

## Quick start

1. From the Releases page download **`Antigravity-CLI-One-Click_Kit-0.9.0.zip`** and its `.sha256` file. Do not use the repository "Download ZIP"; it also contains developer files.
   - Optional check: run `certutil -hashfile <file>.zip SHA256` and compare it with the `.sha256` value.
   - **Extract the ZIP first.**
2. Keep `Antigravity-CLI_One-Click_Kit.bat` and `menu.ps1` **in the same folder.**
   - **You can rename** the folder and the `.bat` file. Do not rename `menu.ps1`.
   - Windows may fail to start it from a folder named like `%name%` or from a path longer than about 260 characters.
   - After renaming or moving, `[A]` → `[S]` repairs the desktop shortcut.
3. Double-click the `.bat` file. Windows may warn about an unknown publisher. Run it only after you have checked the files and trust them.
4. The first time, choose **`1` install (first setup)**. It asks in turn about install, sign-in, a desktop shortcut and starting; each step needs `Y`.
5. After that, **Enter on the first screen (`1` quick start)** is enough.

**First screen** (example on a PC where `agy` is installed; the menu is in Korean)

![First screen: status, suggested key and a one-line description per menu item](docs/images/main-menu.png)

**Help screen** (the content of `[8]`)

![Help screen: first steps, menu descriptions and plain-word explanations](docs/images/help.png)

Colours and layout can differ with your terminal settings.

## Menu

One screen, grouped as start / account / manage / other. The top shows the state, version and the **start folder**.

| Key | Function | What it does |
|---|---|---|
| 1 | Quick start | New conversation in the start folder. When not installed: first setup |
| 2 | Continue | Continue the last conversation in that folder |
| 3 | Start in another folder | Pick a folder, then new, continue or open by ID |
| 4 | Sign in | Opens `agy` in the kit's own empty folder (`%LOCALAPPDATA%\AgyOneClickKit\login-folder`) |
| 5 | Sign out | Same folder; you type `/logout`, then `/exit`. The kit cannot confirm the result. With an API key `/logout` has no effect. |
| 6 | Update | Runs `agy update`. If the version is unchanged, the kit says it cannot confirm that it is the latest. |
| 7 | Diagnose | Location, version, PATH, other `agy`, aliases, update lock, server access; repairs with consent; masked report |
| 8 | Help | Usage, plain words, note for the `agy` screen (Korean) |
| 9 | Uninstall | See below |
| A | Advanced | Views, plugins, MCP servers, desktop shortcut, `[H]` raw `agy` help with Korean notes (based on 1.5.19) |
| 0 | Exit | Close the window |

- Quick start uses the most recent folder, else `Documents\AntigravityWork` (created without asking, with a one-line notice). This is where the AI works; installing does not need it. Broad or important folders are confirmed **every time**.
- The `agy` screen is in English. The kit does not translate it; it shows a short Korean note just before opening it and waits only the first time.
- The kit never asks for administrator rights. If you run it elevated, it recommends a normal run.
- Esc on the first screen is meant to ask before closing, and single jamo typed in Korean input mode are meant to select the matching menu letter. If a letter key does not respond, switch the input mode or use the arrow keys.
- An `agy` installed another way (for example winget) can be started and diagnosed. Update and uninstall it with the tool that installed it.

**Left out on purpose:** skipping permission prompts, remote control, microphone sharing, editor integration, sandbox mode and conversation deletion.

## Uninstall

| Target | Stage 1: program only (default) | Stage 2: program + CLI data |
|---|---|---|
| `agy.exe` under `%LOCALAPPDATA%\agy` | delete | delete |
| Old program copy left by an update (`agy.exe.<digits>.old`) | delete | delete |
| Installer staging file | delete | delete |
| The `agy\bin` entry in the user PATH | that entry only | that entry only |
| The desktop shortcut that points at this kit (including one the kit made whose target is gone after a rename or move; not one on an unplugged or offline drive) | delete | delete |
| `.gemini\antigravity-cli` (history, settings) | keep | **delete** |
| This kit's records | keep | delete (PATH backups are kept) |
| Everything else in `.gemini`, `config`, other products' data | keep | keep |
| Sign-in entry in Windows Credential Manager | not touched | not touched |
| Shell profile changes made at install | not reverted | not reverted |

- The kit lists what will be deleted and kept first. Stage 1 needs `Y`; stage 2 needs the Korean phrase **`전부삭제`** ("delete all").
- **Uninstalling is not signing out.** Use `[5]` first if you want to sign out.
- In stage 2, if sign-in data was stored as a file inside the CLI data folder, it is deleted too.
- The kit does not delete while `agy` is running and never force-closes it.
- It does not follow junctions or symbolic links.
- No official CLI uninstall procedure was found. This table is the scope chosen by this kit.

## Security and data

- The kit never asks for, reads or stores tokens, API keys or passwords. It only checks whether `GEMINI_API_KEY` exists.
- The kit itself uses the network for the server check in Diagnose and for the official install command. Data sent by `agy` is governed by Google's terms and privacy policy.
- In `%LOCALAPPDATA%\AgyOneClickKit` it stores the recent-folder list (`recent.txt`), PATH backups, a mark that the screen note was seen (`guide-seen`) and an empty sign-in folder (`login-folder`). A PATH backup contains your original PATH. A desktop shortcut is created only with your consent.
- Open a diagnosis report and check it before sharing.
- The `.bat` runs `menu.ps1` from the same folder with `-ExecutionPolicy Bypass`. Both are plain text.
- "MCP add" does not support `--env` or `--header`. Do not put secrets in names, URLs or arguments.

## Verification status

| Item | Status |
|---|---|
| State detection, PATH editing, uninstall rules, menu input, argument passing | Automated tests (fake `agy`, temporary folders) |
| PATH registry read/write | Checked on a test-only registry key |
| `.bat` → help → exit (`cmd`, scripted input) | Checked |
| The kit survives Ctrl+C while a program is running | Checked with a fake program only (real `agy` not verified) |
| Command and option names of `agy` 1.5.19 | Checked from its help output |
| Double-click from Explorer, Korean text, arrow keys | Not verified |
| Esc confirmation on the first screen, discarding buffered keys | Not verified (needs a real window) |
| Menu keys in Korean input mode | Not verified (needs a real window) |
| Quick start and continue with the real `agy` | Not verified |
| Guided first setup | Fake environment only; not verified |
| Desktop shortcut | Temporary folder only; not verified on a real desktop |
| Start from unusual or Unicode folders and a renamed `.bat` | Automated tests (one PC, Windows 11, scripted input) |
| Network folders, other Windows display languages, other PCs | Not verified |
| Real install | Not verified |
| Real uninstall | Checked once (2026-11-29, one PC, stage 2). An old `.old` file was left behind and has since been added to the list; **removing it has not been verified for real**. Stage 1 not verified |
| Sign-in / sign-out / update | Not verified |
| ARM64 and other Windows versions | Not verified |

Tests: `powershell -NoProfile -ExecutionPolicy Bypass -File tests\Run-Tests.ps1`

Official docs: https://antigravity.google/docs

## License, trademarks, disclaimer

- Kit files: [Apache License 2.0](./LICENSE), copyright SoDam AI Studio. See [NOTICE](./NOTICE).
- The license covers this kit only. Antigravity CLI is not included and has its own terms.
- Antigravity, Google and Gemini are trademarks of their owners.
- The kit is provided **as is**, without warranty. You are responsible for how you use it.
- Statements about the terms are for reference and are not legal advice.
