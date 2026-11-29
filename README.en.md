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
3. Double-click the `.bat` file. Windows may warn about an unknown publisher. Run it only after you have checked the files and trust them.
4. Choose **[1] install → [3] sign in → [2] start**.

**First screen** (example on a PC where `agy` is installed; the menu is in Korean)

![First screen: status, suggested key and a one-line description per menu item](docs/images/main-menu.png)

**Help screen** (the content of `[8]`)

![Help screen: first steps, menu descriptions and plain-word explanations](docs/images/help.png)

Colours and layout can differ with your terminal settings.

## Menu

| Key | Function | What it does |
|---|---|---|
| 1 | Install | Runs the official command `irm https://antigravity.google/cli/install.ps1 \| iex`. It may change PATH and your shell profile. Skipped if already installed. |
| 2 | Start | Pick a folder, then new conversation, continue the last one, or open by ID |
| 3 | Sign in | Opens `agy` for Google sign-in |
| 4 | Sign out | You type `/logout`, then `/exit`, inside `agy`. The kit cannot confirm the result. With an API key, `/logout` has no effect. |
| 5 | Update | Runs `agy update`. If the version is unchanged, the kit says it cannot confirm that it is the latest. |
| 6 | Version | Location and version |
| 7 | Diagnose | Checks the install, PATH, other `agy` files, the update lock and server access. With your consent it repairs PATH or removes the lock. It can save a report with your user name and home path masked. |
| 8 | Help | Usage and plain-word explanations (Korean) |
| 9 | Uninstall | See below |
| A | Advanced | View models, agents, changelog, plugins, MCP servers and conversations; validate, install, uninstall, enable, disable and import plugins; add, remove, enable and disable MCP servers; `[H]` the raw English `agy` help (shown only after a warning, because it lists risky options this kit leaves out) |

Esc on the first screen is meant to ask before closing, and single jamo typed in Korean input mode are meant to select the matching menu letter. Neither is verified in a real window. If a letter key does not respond, switch the input mode or use the arrow keys.

An `agy` installed another way (for example winget) can be started, checked and diagnosed. Update and uninstall it with the tool that installed it.

**Left out on purpose:** skipping permission prompts, remote control, microphone sharing, editor integration, sandbox mode and conversation deletion.

## Uninstall

| Target | Stage 1: program only (default) | Stage 2: program + CLI data |
|---|---|---|
| `agy.exe` under `%LOCALAPPDATA%\agy` | delete | delete |
| Installer staging file | delete | delete |
| The `agy\bin` entry in the user PATH | that entry only | that entry only |
| `.gemini\antigravity-cli` (history, settings) | keep | **delete** |
| This kit's records | keep | delete (PATH backups are kept) |
| Everything else in `.gemini`, `config`, other products' data | keep | keep |
| Sign-in entry in Windows Credential Manager | not touched | not touched |
| Shell profile changes made at install | not reverted | not reverted |

- The kit lists what will be deleted and kept first. Stage 1 needs `Y`; stage 2 needs the Korean phrase **`전부삭제`** ("delete all").
- **Uninstalling is not signing out.** Use `[4]` first if you want to sign out.
- In stage 2, if sign-in data was stored as a file inside the CLI data folder, it is deleted too.
- The kit does not delete while `agy` is running and never force-closes it.
- It does not follow junctions or symbolic links.
- No official CLI uninstall procedure was found. This table is the scope chosen by this kit.

## Security and data

- The kit never asks for, reads or stores tokens, API keys or passwords. It only checks whether `GEMINI_API_KEY` exists.
- The kit itself uses the network for the server check in Diagnose and for the official install command. Data sent by `agy` is governed by Google's terms and privacy policy.
- It stores a recent-folder list and PATH backups in `%LOCALAPPDATA%\AgyOneClickKit`. A PATH backup contains your original PATH.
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
| Real install | Not verified |
| Real uninstall | Not verified |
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
