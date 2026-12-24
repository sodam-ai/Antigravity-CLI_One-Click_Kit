# Antigravity CLI One-Click Kit (unofficial)

A **Korean menu** for Windows that helps you install, run and manage Antigravity CLI (`agy`) by **pressing a number**.

[한국어](./README.md) · **English** · version **0.10.0 (pre-release)** · document date 2026-12-25

One-page guides (in Korean): [START_HERE_KO.txt](./START_HERE_KO.txt) · when stuck: [TROUBLESHOOT_KO.txt](./TROUBLESHOOT_KO.txt) · words used on the `agy` screen: [COMMANDS_KO.txt](./COMMANDS_KO.txt)

**Where to start reading**

| If you are | Start here |
|---|---|
| Using it for the first time | [Download](#download) → [Install](#install) → [Quick start](#quick) |
| Stuck while using it | [Problems and errors](#trouble) → [FAQ](#faq) |
| Changing or releasing it (developer, administrator) | [Settings](#settings), [Test, build, release](#dev), [Architecture](#architecture) |

The flow pictures in this document are written in a text format called **Mermaid**. The GitHub web page shows them as pictures; some editors may show them as code. The same information is written as text or a table under each picture, so you lose nothing if a picture does not appear.

<a id="warn"></a>

## Read before use

> 1. This kit is **unofficial**. It is not made, endorsed or sponsored by Google, and has no affiliation with Google.
> 2. **Breaking the terms can get your Antigravity access suspended.** Google's Additional Terms and FAQ, checked on 2026-12-25, say that wrapping the unmodified `agy` through its supported interfaces is **permitted**. Using the sign-in data (OAuth tokens) directly in other software, changing or bypassing the `agy` runtime, and sharing or reselling entitlements are **prohibited**. This kit runs the installed `agy` as it is, but **Google has not confirmed it.** Read [Terms and conditions of the service](#legal-terms).
> 3. **Antigravity is not available to anyone under 18** (Google's official FAQ).
> 4. **A real install, sign-in, sign-out and update are not verified.** A real uninstall was checked only once, with an earlier version. See [Verification status](#verify).
> 5. The AI **can read and change files in the folder you choose.** Copy important files somewhere else first.
> 6. Menu `[9]` (uninstall) **really deletes files.**

<a id="toc"></a>

## Contents

1. [What is this (with plain-word meanings)](#what)
2. [Main features](#features)
3. [Before you start](#prepare)
4. [Required programs](#programs)
5. [How to download](#download)
6. [How to install](#install)
7. [Quick start](#quick)
8. [How to run](#run)
9. [How to use](#use)
10. [How it works](#how)
11. [Commands](#commands) · [Settings and environment variables](#settings) · [Test, build, release](#dev)
12. [How to update](#update)
13. [Uninstall and reinstall](#uninstall)
14. [Summary of changes](#changes)
15. [Where files and documents are](#files)
16. [Workflows](#workflow)
17. [Architecture](#architecture)
18. [Security and data flow](#security)
19. [Problems and errors](#trouble)
20. [Frequently asked questions (FAQ)](#faq)
21. [Verification status](#verify)
22. [Law, copyright, license and commercial use](#legal)

<a id="what"></a>

## What is this (with plain-word meanings)

- **Antigravity CLI (`agy`)** is Google's AI assistant program. You type a request into a black window, and the AI reads and edits files in the folder you chose.
- **This kit** is not `agy`. It is a small helper that turns installing and starting `agy` into a **numbered menu**. The `agy` program is not included; it is downloaded from Google's official address when you install it.
- **The menu is in Korean.** This document shows each Korean label together with its English meaning.

| Word | Plain meaning |
|---|---|
| CLI | A program you use by typing in a black window instead of clicking |
| Terminal, command window | That black window |
| `.bat` file | A Windows file that runs a fixed list of steps when double-clicked |
| `menu.ps1` | The file that holds the Korean menu (readable in Notepad) |
| ZIP, extract | Many files packed into one, and unpacking them again |
| PATH | The list of folders Windows searches when you type only a program name |
| Work folder | The folder the AI works in. The AI can read and change its files |
| MCP | A way to connect outside tools to the AI |
| Plugin | An add-on that gives a program more features |
| `agy\bin` | The folder where `agy.exe` is installed |

**Why is a folder needed?** Because `agy` is an AI that works on the files of "the folder it is standing in". **Installing needs no folder**; only starting a conversation does. If you choose none, the kit creates and uses an empty practice folder, `Documents\AntigravityWork`.

<a id="features"></a>

## Main features

| What you want | Press | What the kit does |
|---|---|---|
| First install | `1` | Explains and backs up before the official install, checks the result, offers sign-in and a shortcut |
| Talk with the AI | `1` `2` `3` | New conversation, continue the last one, or pick a folder first |
| Sign in and out | `4` `5` | Runs the `agy` command for you and checks the result |
| Update | `6` | Runs `agy update` |
| Find a problem | `7` | Checks the installation, repairs with your consent, saves a report |
| Learn | `8` | Steps and plain-word meanings |
| Remove | `9` | Two-stage uninstall that first lists what goes and what stays |
| Do more | `A` | Models, plugins, outside tools (MCP), usage, desktop shortcut |

**What it deliberately does not do:** it asks for no password or API key, does not contain or change `agy`, never asks for administrator rights, and has no option to skip the AI's permission questions.

<a id="prepare"></a>

## Before you start

| What you need | Required? | Without it |
|---|---|---|
| A Windows PC (64-bit) | Required | The kit is Windows only. It does not run on Mac, Linux, phones or tablets. |
| Internet connection | Required | No install, sign-in, AI conversation or update. |
| A Google account (or another sign-in method described in the official docs) | Required | You cannot use the AI. |
| Age 18 or older | Required | Per Google's official FAQ you cannot use Antigravity. |
| A web browser | Needed to sign in | The Google sign-in page cannot open. |
| A backup of important files | Strongly recommended | A wrong change by the AI may be hard to undo. |
| Administrator rights | Not needed | Not applicable. The kit never asks for them. |

- **System requirements:** in the official CLI documentation checked on 2026-11-29, no minimum Windows requirements for the CLI were found. This kit was tested on **one Windows 11 PC**. Windows 10, ARM64 and Windows in other display languages are [not verified](#verify).
- **Prices and limits:** they can change, so they are not copied here. See the [official pricing page](https://antigravity.google/pricing/).

<a id="programs"></a>

## Required programs

| Program | Required or optional | Install it yourself? | Notes |
|---|---|---|---|
| Windows PowerShell 5.1 | Required | No | Included in Windows. The kit uses it to show the menu. |
| Antigravity CLI (`agy`) | Required | Installed with the kit's `[1]` | Downloaded with Google's official install command. |
| A web browser | Required to sign in | Usually already there | Used for sign-in. |
| Git | Optional (developer tests only) | Only for testing: [git-scm.com](https://git-scm.com/download/win) | Not needed to **use** the kit. |
| Node.js, Python | Not needed | No | The kit does not use them. |

**What is free and what may cost money**

| Item | Price |
|---|---|
| The files of this kit | No charge (Apache License 2.0) |
| `agy` and AI use | Google's plans and usage limits apply. See the [official pricing page](https://antigravity.google/pricing/) |

<a id="download"></a>

## How to download

**Current status (2026-12-25):** the GitHub repository `sodam-ai/Antigravity-CLI_One-Click_Kit` is **public**. There is no finished release, only **trial versions**, and the items in [Verification status](#verify) are still not verified.

| Version | Available now? | Where |
|---|---|---|
| 0.10.0 (latest, trial) | Yes | `Code` → `Download ZIP` on the repository. It also contains developer files (`tests`, `tools`) |
| 0.10.0 release package (`v0.10.0` Release, pre-release) | **Not yet** | Assets on the Releases page, once it is created |
| `v0.9.0` Release (pre-release) | Yes | An older trial. It lacks the fixes in 0.10.0, so it is **not recommended** |

**How to get 0.10.0 now**

1. Open `https://github.com/sodam-ai/Antigravity-CLI_One-Click_Kit` in a web browser.
2. Click the **`Code`** button and choose **`Download ZIP`**.
3. Extract the ZIP. Use the `.bat` file inside the `Antigravity-CLI_One-Click_Kit-main` folder.

This way has no `.sha256` value to check that the file did not change. Make sure the address is the one above, and **do not run files from a source you do not know.**

**How to get it after the `v0.10.0` Release exists**

1. On the same page click **Releases** and find `v0.10.0`.
2. Download these two files from the **Assets** list. Do not take the **"Source code"** files shown with them; they contain developer files.

- `Antigravity-CLI-One-Click_Kit-0.10.0.zip` (the program package)
- `Antigravity-CLI-One-Click_Kit-0.10.0.zip.sha256` (a value used to check that the file did not change)

**Check the file (optional, recommended)**

1. Open the folder that holds the ZIP file.
2. Click the address bar at the top, type `cmd` and press Enter.
3. Type this command and press Enter.

```
certutil -hashfile Antigravity-CLI-One-Click_Kit-0.10.0.zip SHA256
```

4. The **64-character value** on the second line must be **the same** as the value **before** the file name inside the `.sha256` file (open it with Notepad). If it differs, do not run it; download it again.

This check only tells you that the file did not change on the way. If the `.sha256` file was replaced at the same place too, it cannot detect that, so you must trust the source.

<a id="install"></a>

## How to install

There are two steps. **The kit itself needs no installation** (just extract it), and then you **install `agy`** from inside the kit.

**Step 1. Prepare the kit**

1. Right-click the ZIP file and choose **"Extract All"**. Running it from inside the ZIP does not work.
2. Check that `Antigravity-CLI_One-Click_Kit.bat` and `menu.ps1` are **together** in the extracted folder.
3. You may move the folder anywhere.
   - **You can rename** the folder and the `.bat` file. Do not rename `menu.ps1`.
   - Windows may fail to start it from a folder named like `%name%` or from a path longer than about 260 characters.

**Step 2. Install `agy`**

1. **Double-click** the `.bat` file. You may see a warning such as "unknown publisher". Run it only if you trust the source and have checked the files. On a work PC, ask your administrator first.
2. On the first screen choose **`[1] 설치하기`** (install). Pressing Enter also works. The help screen calls it `[1] 설치하기(처음 설정)` (first setup).
3. The kit shows the official command it will run, what will change (including `agy` aliases that may be removed), the age limit and the terms address. If you agree, type `Y`. Any other text, or Enter, cancels. Before the installer starts, the kit backs up PATH and the PowerShell startup files to `%LOCALAPPDATA%\AgyOneClickKit`.
4. The official installer shows messages in English. **Do not close the window or press Ctrl+C until it finishes.**
5. The kit checks the installed file and version itself and tells you the result in Korean.
6. Then it asks in turn about **sign-in → a desktop shortcut → quick start**. Each one runs only when you type `Y`, and you can stop at any point.

The official install command the kit runs is the single line below. It downloads Google's script from the internet and **runs it right away**.

```
irm https://antigravity.google/cli/install.ps1 | iex
```

<a id="quick"></a>

## Quick start

| Step | What you do | Result |
|---|---|---|
| 1 | Extract the ZIP | A folder appears |
| 2 | Double-click the `.bat` | The Korean menu opens |
| 3 | `[1]` → `Y` | `agy` is installed |
| 4 | `Y` → Enter → sign in with Google in the browser → `/exit` on the `agy` screen | It then asks about the shortcut and quick start (anything but `Y` ends the guide there). Press Enter to return to the menu. The kit does not check whether sign-in succeeded |
| 5 | From then on, double-click the `.bat` → **Enter** | When the status is installed and the suggested key is 1, a new AI conversation starts (a broad-folder question or the first screen note may appear once more) |

<a id="run"></a>

## How to run

- **Basic:** double-click `Antigravity-CLI_One-Click_Kit.bat` (or your new name, if you renamed it).
- **Desktop shortcut:** answer `Y` during first setup, or use `[A]` → `[S]`. It is named `안티그래비티 CLI 원클릭 키트`.
- If you rename or move the folder or the `.bat`, the shortcut still points at the old place. Start the kit from the new place and use `[A]` → `[S]` to fix it. (`[A]` is shown only when `agy` is installed.)
- **Do not use "Run as administrator".** If you do, the kit recommends a normal run.
- **To exit:** press `0`. Esc on the first screen is meant to ask whether to close.

<a id="use"></a>

## How to use

### How to choose

- Press the number (or letter), or move with the ↑↓ arrow keys and press Enter.
- At a question that needs `Y`, **only `y` or `Y`** continues. Everything else cancels.
- Single jamo typed in Korean input mode (for example ㅁ) are meant to select the menu letter on the same key. If a letter key does not respond, switch the input mode or use the arrows. Jamo do not work for `Y` confirmations.

### First screen (a PC where `agy` is installed)

The text below was produced by running the real menu code in a fake test environment. Version numbers and folders differ per PC. Colors and layout in a real window may differ.

```
안티그래비티 CLI 원클릭 키트 (비공식) · 0.10.0 시험판
상태: 설치됨 · 버전 1.6.4    추천: 1번
시작 폴더: 문서\AntigravityWork (시작하면 자동 생성)
로그인: 됨
─────────────────────────────
[ 시작하기 ]
  [1] 바로 시작        위 폴더에서 AI 와 새 대화 (Enter)
  [2] 이어서 하기      마지막 대화 이어서
  [3] 폴더 바꿔 시작   폴더를 고른 뒤 시작
[ 계정 ]
  [4] 로그인           Google 계정으로 로그인
  [5] 로그아웃         저장된 로그인 지우기
[ 관리 ]
  [6] 업데이트         새 버전으로 바꾸기
  [7] 문제 진단        문제 찾기와 간단한 복구
  [8] 도움말           사용법과 쉬운 말 풀이
  [9] 제거             프로그램만 / 설정까지 지우기
[ 그 밖 ]
  [A] 고급 기능        모델 · 플러그인 · 외부 도구
  [0] 끝내기           창 닫기
```

### First screen (before installing)

```
안티그래비티 CLI 원클릭 키트 (비공식) · 0.10.0 시험판
상태: 설치 안 됨    추천: 1번
─────────────────────────────
[ 처음 설정 ]
  [1] 설치하기         설치부터 차례로 안내 (Enter)
[ 관리 ]
  [7] 문제 진단        문제 찾기와 간단한 복구
  [8] 도움말           사용법과 쉬운 말 풀이
  [9] 제거             프로그램만 / 설정까지 지우기
[ 그 밖 ]
  [0] 끝내기           창 닫기
```

<details>
<summary>Show old screenshots (taken before the menu redesign, so they differ from the current screen)</summary>

![Old first screen](docs/images/main-menu.png)

![Old help screen](docs/images/help.png)

</details>

### Which menu items appear

| Status on screen | Meaning | Items shown | Suggested |
|---|---|---|---|
| 설치 안 됨 (not installed) | `agy` was not found | 1, 7, 8, 9, 0 | 1 |
| 설치 파일은 있지만 실행되지 않음 (file exists but does not run) | The version check failed | 7, 8, 9, 0 | 7 |
| 설치됨 · PATH 등록 필요 (installed, PATH needed) | Installed but not in PATH | all | 7 |
| 설치됨 (installed) | Normal | all | 1 |
| 설치됨(다른 위치) (installed elsewhere) | `agy` installed another way | all (6 and 9 only explain and do not proceed) | 1 |

### Menu items

| Key | Function | What it does |
|---|---|---|
| 1 | Quick start (바로 시작) | New conversation in the start folder. Before installation: first setup |
| 2 | Continue (이어서 하기) | Continue the last conversation in that folder |
| 3 | Start in another folder (폴더 바꿔 시작) | Pick a folder, then new, continue, or open by conversation ID |
| 4 | Sign in (로그인) | Runs `agy login` and checks that you are signed in. If the browser does not open, you can retry with a copyable address (`--no-browser`). An older `agy` without that command is opened in the kit's own empty folder (`%LOCALAPPDATA%\AgyOneClickKit\login-folder`) for Google sign-in |
| 5 | Sign out (로그아웃) | Asks first, runs `agy logout`, then checks that you are signed out. **Other `agy` work in this Windows account is signed out too.** With an older `agy` you type `/logout`, then `/exit`, and the kit cannot confirm the result |
| 6 | Update (업데이트) | Runs `agy update` |
| 7 | Diagnose (문제 진단) | Checks the installation, repairs with your consent, saves a report |
| 8 | Help (도움말) | Order of use, plain words, notes for the `agy` screen |
| 9 | Uninstall (제거) | See [Uninstall and reinstall](#uninstall) |
| A | Advanced (고급 기능) | See the table below |
| 0 | Exit (끝내기) | Closes the window |

### Advanced menu `[A]`

| Key | Function | What it runs |
|---|---|---|
| 1 | Available models | `agy models` |
| 2 | Agent list | `agy agents` |
| 3 | Change log | `agy changelog` |
| 4 | Installed plugins | `agy plugin list` |
| 5 | MCP connection list | `agy mcp list` |
| 6 | Saved conversations and size | `agy conversations list` |
| U | Account usage (shown only when `agy` supports it) | `agy usage` |
| 7 | Validate a plugin | `agy plugin validate target` |
| 8, 9 | Install, remove a plugin | `agy plugin install name`, `agy plugin uninstall name` |
| E, D | Enable, disable a plugin | `agy plugin enable name`, `agy plugin disable name` |
| I | Import plugins | `agy plugin import` (gemini or claude may be added) |
| M | Add an MCP connection | `agy mcp add name -- command arguments` |
| R, N, F | Remove, enable, disable MCP | `agy mcp remove name`, `agy mcp enable name`, `agy mcp disable name` |
| S | Desktop shortcut | Create, delete, or repair an old shortcut |
| H | `[H]` raw `agy` help | Shows `agy --help` with Korean notes added by the kit (based on 1.6.4) |
| 0 | Back | Return to the first screen |

- Items that **change** something (8, 9, E, D, I, M, R, N, F) show the command and run only after `Y`.
- Plugins and MCP can run **code written by other people** on your computer. Use only what you trust.

### Choosing the work folder

- **Folder for `[1]` quick start:** the most recent folder you chose, otherwise `Documents\AntigravityWork`. If it does not exist, the kit creates it without asking and tells you in one line.
- **`[3]`:** choose the default work folder, a recent folder (up to 7 shown), or type a path (`P`).

| Chosen folder | What the kit does |
|---|---|
| Windows system folder | Will not start |
| Drive root, your whole user folder or a folder above it, Program Files, ProgramData | Warns every time and needs `Y` |
| Missing folder, or input that is not a full path | Will not start |
| Any other folder | Starts |

### Using the `agy` screen

The `agy` screen is in **English**. The kit does not translate it; it shows a short Korean note just before opening it and waits for Enter only the first time for quick start, continue and start in another folder, but every time for sign-in (`0` cancels). Write what you want in everyday language. Good first requests:

- Explain in simple words which files are in this folder.
- Without changing any file, summarize this document in three lines.
- Explain what you would change first, and change it only after I agree.

When the AI asks to change a file or run a command, allow it **only after you understand it**.

<a id="how"></a>

## How it works

1. The `.bat` checks that `menu.ps1` is next to it and runs it with the PowerShell included in Windows, using its **full path**. It also tells the menu where the `.bat` is, so a shortcut can be made even after renaming.
2. The menu **checks the state first**. It looks for `%LOCALAPPDATA%\agy\bin\agy.exe`, then for another `agy.exe` in PATH. If one is found, it runs `--version` to see whether it works. While antivirus software is scanning, this can take up to 20 seconds.
3. When you pick a number, the kit does that job. It asks for confirmation before installing, changing or deleting something. (Exceptions without a question: creating the kit's own folders and the default work folder, saving the recent-folder list, and a temporary file that Diagnose creates and deletes at once to test whether it can write.)
4. When `agy` starts, it uses the **same window**. Meanwhile the kit stops Ctrl+C from closing the kit too. After `agy` ends, press Enter to return to the menu.

<a id="commands"></a>

## Commands

Normal users **do not need to know any commands.** The lists below are for those who want to check.

### Typed inside the `agy` screen

| Input | Meaning |
|---|---|
| `/help` | Help for commands and shortcuts |
| `/model` | Change the AI model (the choice is kept) |
| `/usage` | Show model usage |
| `/logout` | Sign out (official description: removes sign-in tokens from secure storage) |
| `/exit` | Close the `agy` screen |

For the current list see the [official CLI reference](https://antigravity.google/docs/cli/reference/).

### `agy` commands the kit runs for you

| When | Command |
|---|---|
| State check | `agy --version` |
| Quick start, new conversation | `agy` |
| Continue | `agy --continue` |
| Open by conversation ID | `agy --resume ID` |
| Update | `agy update` |
| Advanced menu | The commands in the [Advanced menu table](#use) |

A conversation ID must start with an English letter or digit, may contain only English letters, digits, `-` and `_`, and can be up to 200 characters.

<a id="settings"></a>

### Settings and environment variables

**You do not need to create or edit any settings file or environment variable to use the kit.** The only things you can change are the work folder and the desktop shortcut, both from the menu.

| Environment variable | Used by | Notes |
|---|---|---|
| `GEMINI_API_KEY` | The kit only checks **whether it exists** | The value is never shown or stored. If it is set, sign-in, sign-out and Diagnose tell you, and the first screen does not recommend signing in. |
| `AGY_CLI_DISABLE_AUTO_UPDATE` | `agy` (not used by the kit) | According to the official troubleshooting page, setting it to `true` turns off the automatic update of `agy`. It is separate from the kit's `[6]`. |
| `LOCALAPPDATA`, `USERPROFILE`, `Path`, `SystemRoot`, `ProgramFiles`, `ProgramData`, `PROCESSOR_ARCHITECTURE` | Read by the kit | Windows creates these itself. You do not set them. |

Do not write API keys into files (such as `.env`) or into this repository. For API key setup of `agy`, follow the [official docs](https://antigravity.google/docs).

<a id="dev"></a>

### How to test

For developers. Only on a PC that has the repository source **and Git installed**. The tests use temporary folders and a fake `agy`, so they do not really install or uninstall.

1. Open the repository folder.
2. Type `powershell` in the address bar and press Enter.
3. Run the command below. It may take one or two minutes.

```
powershell -NoProfile -ExecutionPolicy Bypass -File tests\Run-Tests.ps1
```

4. It passed if the last line shows `FAILED: 0`. A copy from GitHub does not contain the maker's internal checklist, so `SKIPPED: 1` may appear and is normal.

### How to build

1. First make sure the tests above show `FAILED: 0`.
2. In a PowerShell window in the repository folder, build the release ZIP.

```
powershell -NoProfile -ExecutionPolicy Bypass -File tools\Build-Release.ps1
```

3. Check that a `.zip` and a `.sha256` file appear in the `dist` folder. Only allowed files are included.

### How to release

The repository and the `v0.9.0` trial Release are **public**; there is no `v0.10.0` Release yet. Before a finished release, the unverified items in [Verification status](#verify) and the issue in [Trademarks and names](#legal) must be settled. To release a change, the order is:

1. Change and commit on a work branch. Do not upload straight to `main`.
2. Run the tests and the build.
3. Check that there are no secrets or personal data, then push the branch.
4. Create a Pull Request on GitHub, review it and merge it into `main`.
5. Only if you decide to release, a person creates the Release and attaches the `.zip` and `.sha256`. It is never created automatically. Mark a trial version as "pre-release".

### Developer commands (source folder only, not in the release ZIP)

| Purpose | Command |
|---|---|
| Automated tests | `powershell -NoProfile -ExecutionPolicy Bypass -File tests\Run-Tests.ps1` |
| Normalize file encoding | `powershell -NoProfile -ExecutionPolicy Bypass -File tools\Set-Encoding.ps1` |
| Build the release ZIP | `powershell -NoProfile -ExecutionPolicy Bypass -File tools\Build-Release.ps1` |

<a id="update"></a>

## How to update

### Update `agy`

1. Close every open `agy` window.
2. On the first screen press `[6]`, then `Y`.
3. If the version changed, you see "old → new". If it did not, the kit says **it cannot confirm that you have the latest version**. Check the English messages from `agy` above.

`agy` also has its own automatic update, which can work separately from this menu. Update an `agy` installed another way (for example with `winget`) with that tool.

### Update the kit

Download the new ZIP, **extract it into a new folder** and run the `.bat` there. Kit records such as recent folders live in `%LOCALAPPDATA%\AgyOneClickKit`, so they carry over. Fix the shortcut with `[A]` → `[S]`. If the old shortcut's target file still exists, the kit will not change it, so delete the old shortcut yourself and create a new one. The kit has no function that updates itself automatically.

<a id="uninstall"></a>

## Uninstall and reinstall

### Steps

1. If you also want to sign out, use **`[5]` first** (only possible while `agy` still runs). **Uninstalling is not signing out.**
2. Close every `agy` window and press `[9]`.
3. Choose `1` (program only, default) or `2` (remove as much as possible).
4. **Read** the lists of what will be deleted and what will be kept.
5. Stage 1 needs `Y`. Stage 2 needs the exact Korean phrase **`전부삭제`** ("delete all"). If you cannot type Korean, copy it from this page and paste it without extra spaces (pasting into a real window has not been tested). Any other input cancels and nothing is deleted.
6. Each item shows one result: `삭제됨` (deleted), `원래 없음` (was not there), `남김` (kept), `건너뜀` (skipped) or `실패` (failed).

### What gets deleted

**Deleted items do not go to the Recycle Bin and cannot be brought back.** Stage 2 deletes **everything inside** the `.gemini\antigravity-cli` folder. Copy anything you need somewhere else first.

| Target | Stage 1: program only | Stage 2: as much as possible |
|---|---|---|
| `%LOCALAPPDATA%\agy\bin\agy.exe` | delete | delete |
| Old program copy left by an update (`agy.exe.digits.old`) | delete | delete |
| Installer staging file (`agy.exe` in `%LOCALAPPDATA%\antigravity\staging`) | delete | delete |
| The `agy`, `agy\bin` and `staging` folders | only if empty | only if empty |
| The `agy\bin` entry in the user PATH | that entry only | that entry only |
| This kit's desktop shortcut (including one whose target is gone after a rename or move; not one that points at an unplugged drive; a shortcut to a kit that still exists in another folder is kept) | delete | delete |
| `.gemini\antigravity-cli` (history, settings) | keep | **delete** |
| This kit's records | keep | delete (PATH and terminal settings backups are kept) |
| Everything else in `.gemini`, shared settings (config), other products' data | keep | keep |
| Sign-in entry in Windows Credential Manager | not touched | not touched |
| Terminal startup settings changed during install | not reverted | not reverted |

Stage 2 warning: if sign-in data was stored **as a file** in the CLI data folder, it is deleted too and you may have to sign in again. Sign-in data stored elsewhere may remain, so do not use uninstall in place of signing out.

### What remains even after stage 2

A "complete wipe" is **not promised.** In the official documentation checked on 2026-11-29, no CLI uninstall procedure was found. The table above is **the scope chosen by this kit**.

| What remains | What you can do yourself |
|---|---|
| Sign-in data | Sign out with `[5]` before uninstalling. To check what is left, search Windows for "Credential Manager" (delete only entries you are sure about) |
| Terminal startup settings | Compare your files with the backup made before installing (`%LOCALAPPDATA%\AgyOneClickKit\profile-backup`) and restore by hand. Diagnose `[7]` only shows the file and line that **define** an `agy` alias |
| Backups | `%LOCALAPPDATA%\AgyOneClickKit\path-backup`, `profile-backup` |
| Your work folder `Documents\AntigravityWork` | The kit does not delete it **because it may hold your files.** Check it, then clean it yourself |
| Diagnosis reports | `agy-diagnose-date-time.txt` in your Documents folder |
| The kit folder itself | Delete it yourself when you no longer need it |

### Safety rules that stop deletion

- While `agy` is running nothing is deleted, and the program is never force-closed. Another user's `agy` in another Windows sign-in session is not counted.
- Nothing outside the kit's fixed list is deleted.
- Junctions and symbolic links are not followed.
- If the program file `agy.exe` cannot be deleted (it may be in use), the conversation history and settings are not deleted either.
- An `agy` installed another way (for example `winget`) is not deleted.

### Reinstall

After uninstalling, press `[1] 설치하기` (install) on the first screen. If you used stage 1, your history and settings are still there.

<a id="changes"></a>

## Summary of changes

There is no **finished** release yet. These are the changes in the trial versions. Click a title to open it.

<details>
<summary>0.10.0 (2026-12-25) agy 1.6.4 support, safety, corrected statements</summary>

- Supports `agy login`, `agy logout`, sign-in status and account usage. With an older `agy` the previous behaviour stays.
- Backs up PATH and the PowerShell startup files before installing, and names `agy` aliases that may be removed.
- Fixes another user's `agy` being counted as "running", and a developer encoding tool that could overwrite files.
- On uninstall, if the program file cannot be deleted (it may be in use), the conversation history and settings are kept too.
- The outside-tool connection menu rejects secret values glued to an option and overly long values.
- Updates the statements to the terms and FAQ as of 2026-12-25, and corrects that the repository is public and how to download.
- Adds main features, flow pictures (Mermaid) and a reading guide to the manual.

</details>

<details>
<summary>0.9.0-⑤ (2026-11-29) Manual: law and commercial use</summary>

- Rewrote the README for first-time users.
- Checked the official terms, FAQ, pricing and brand guidance and expanded the legal and commercial-use section.
- Folded away the old screenshots and added the current menu as text.

</details>

<details>
<summary>0.9.0-④ (2026-11-29) Fixed during pre-release checks</summary>

- Says "checking the state" before the first screen appears.
- Explains in Korean why a diagnosis report could not be saved.
- Hides your user folder path in unexpected error messages too.
- Shows a relocated LocalAppData folder in short form.

</details>

<details>
<summary>0.9.0-③ (2026-11-29) Fixed after real use and a mid-way check</summary>

- Creates the default work folder without asking.
- Added old program copies left by updates (`.old`) to the uninstall list.
- Fixed uninstall being blocked by read-only files.
- No longer deletes a shortcut that points at a disconnected drive.
- Rejects an overly long conversation ID with a Korean message.
- Added a warning not to close the window during installation.

</details>

<details>
<summary>0.9.0-② (2026-11-29) Run from anywhere, new menu</summary>

- Starts after renaming the folder and `.bat`, also from folders with special or Korean characters.
- Added a one-screen grouped menu, quick start, guided first setup and a desktop shortcut.
- Sign-in and sign-out open in the kit's own empty folder.
- Shows a short Korean note before the English `agy` screen opens.
- A test now makes sure the kit never asks for administrator rights.

</details>

<details>
<summary>0.9.0-① (2026-11-29) First implementation</summary>

- State check, install, update, start, sign-in and sign-out, diagnosis, two-stage uninstall, advanced menu, help.
- PATH is backed up and only the single `agy` entry is edited.
- The kit survives Ctrl+C while `agy` is running.
- Builds a release ZIP with only allowed files, plus a `.sha256` value.

</details>

<a id="files"></a>

## Where files and documents are

### Inside the release ZIP

| File | Purpose |
|---|---|
| `Antigravity-CLI_One-Click_Kit.bat` | Launcher (double-click) |
| `menu.ps1` | The menu and every function |
| `START_HERE_KO.txt` | One page for first-time users (Korean) |
| `TROUBLESHOOT_KO.txt` | When you are stuck (Korean) |
| `COMMANDS_KO.txt` | Words used on the `agy` screen (Korean) |
| `README.md` | Manual (Korean) |
| `README.en.md` | Manual (English) |
| `LICENSE`, `NOTICE` | License and notices |
| `docs/images/` | Pictures used by the manual |

### Only in the source folder

| Location | Purpose |
|---|---|
| `tests/` | Automated tests |
| `tools/` | Encoding cleanup, ZIP builder |
| `dist/` | Where built ZIP files are placed |

### Folder structure

```
repository folder
├─ Antigravity-CLI_One-Click_Kit.bat   launcher
├─ menu.ps1                            menu and functions
├─ README.md                           Korean manual
├─ README.en.md                        English manual
├─ START_HERE_KO.txt and 2 more        short guides
├─ LICENSE / NOTICE                    license and notices
├─ docs/images/                        manual pictures
├─ tests/                              automated tests
├─ tools/                              encoding cleanup, ZIP builder
└─ dist/                               built ZIP (not uploaded to Git)
```

### Created on your PC

| Location | Content | Created by |
|---|---|---|
| `%LOCALAPPDATA%\agy\bin\agy.exe` | The `agy` program | Official installer |
| `your user folder\.gemini\antigravity-cli` | History, settings | `agy` |
| Windows Credential Manager | Sign-in data (per official docs) | `agy` |
| `%LOCALAPPDATA%\AgyOneClickKit\recent.txt` | Recent folders (up to 8) | Kit |
| `%LOCALAPPDATA%\AgyOneClickKit\path-backup` | Original PATH before a change | Kit |
| `%LOCALAPPDATA%\AgyOneClickKit\guide-seen` | Mark that the screen note was seen | Kit |
| `%LOCALAPPDATA%\AgyOneClickKit\login-folder` | Empty folder used for sign-in | Kit |
| `Documents\AntigravityWork` | Default work folder | Kit (when you use `[1]` or `[2]`, or choose the default folder in `[3]`) |
| `agy-diagnose-date-time.txt` in Documents | Diagnosis report | Kit (only with consent) |
| `안티그래비티 CLI 원클릭 키트.lnk` on the desktop | Shortcut | Kit (only with consent) |

You can paste `%LOCALAPPDATA%` into the address bar of Windows File Explorer to open it.

<a id="workflow"></a>

## Workflows

### Figure 1. The first time, then every day

The first time, the kit walks you from install to sign-in. After that you open it and press Enter.

```mermaid
flowchart TD
    A["Extract the ZIP"] --> B["Double-click the bat file"]
    B --> C{"Is agy installed"}
    C -->|"No"| D["Press 1 to install, type Y"]
    D --> E["Asks in turn: sign in, shortcut, start now"]
    E --> F["Talk with the AI"]
    C -->|"Yes"| G["Press Enter"]
    G --> F
    F --> H["Type exit, press Enter, back to the menu"]
    H --> I["Press 0 to close"]
```

The same in words:

1. Extract the ZIP and double-click the `.bat` file.
2. If `agy` is not installed, press `1` then `Y`, and answer the questions that follow (sign-in, shortcut, start now).
3. If it is installed, just press Enter to start talking with the AI.
4. Type `/exit` on the `agy` screen and press Enter to return to the menu. Close with `0`.

### Figure 2. When something goes wrong, and when you stop using it

When something is wrong, diagnose first. To stop using it, sign out first and then uninstall.

```mermaid
flowchart TD
    P["A problem appears"] --> Q["Press 7 to diagnose"]
    Q --> R{"Solved"}
    R -->|"Yes"| S["Keep using it"]
    R -->|"No"| T["Read TROUBLESHOOT_KO.txt, save the report"]
    U["Stop using it"] --> V["Press 5 to sign out"]
    V --> W["Press 9 to uninstall, stage 1 or 2"]
    W --> X["Check the list, then Y or the Korean phrase"]
    X --> Y["Clean up what remains yourself"]
```

The same in words:

1. When something goes wrong, press `7`. Read the "해결" (fix) lines and type `Y` to a repair if needed.
2. If it is still broken, see [TROUBLESHOOT_KO.txt](./TROUBLESHOOT_KO.txt), save the report, **open and check it**, then share.
3. To stop using it: `5` (sign out) → `9` (uninstall) → `1` or `2` → check the list → `Y` or `전부삭제`. See the [table of what remains](#uninstall) and clean that up yourself.

<a id="architecture"></a>

## Architecture

### Figure 3. What the kit is made of

A small launcher opens the menu file, and the menu file handles `agy` and the records on your PC. There is no server.

```mermaid
flowchart LR
    subgraph PC["Your PC"]
        U["You"] --> B["bat launcher"]
        B --> M["menu.ps1 menu and functions"]
        M --> A["agy program"]
        M --> K["Kit record folder"]
    end
    subgraph NET["Internet, Google"]
        I["Official install address"]
        S["Antigravity service"]
    end
    M -->|"install and connection check"| I
    A -->|"sign-in and conversation"| S
```

| Part | What it does |
|---|---|
| `.bat` launcher | A small starter with English letters only. It calls Windows PowerShell 5.1 by full path to run `menu.ps1` |
| `menu.ps1` | The Korean menu and every function (state check, install, run, account, diagnosis, uninstall, advanced) |
| `agy` program | Google's AI program. It runs in the same window as the kit |
| Kit record folder | `%LOCALAPPDATA%\AgyOneClickKit`: recent folders, PATH backup and so on |
| Official install address | Contacted only when installing and in the `7` connection check |
| Antigravity service | Sign-in and AI conversation. `agy` connects to it itself |

- **Why two files:** Korean text inside a `.bat` breaks easily on Windows, so the `.bat` uses English letters only and the Korean text lives in `menu.ps1` (UTF-8 with BOM).
- **Sections of `menu.ps1`:** context, state detection, PATH, actions (install, update, start, account), diagnosis, shortcut, uninstall, advanced menu, help, screen (UI).
- **How it is tested:** file locations, input, the process list and the installer can be swapped, so tests use temporary folders and a fake `agy.exe` instead of the real PC.
- **There is no server, database, web page or mobile app.** The kit runs only on your PC.

<a id="security"></a>

## Security and data flow

### Where data goes

### Figure 4. Who sends what to whom

The kit itself connects to the internet only to install and to diagnose; sign-in and conversations go between `agy` and Google.

```mermaid
sequenceDiagram
    participant U as You
    participant K as Kit
    participant A as agy
    participant G as Google
    U->>K: Press 7 to diagnose
    K->>G: Connection check to 2 places
    U->>K: Press 1 to install, type Y
    K->>K: Back up PATH and terminal settings on your PC
    K->>G: Request the official install script
    G-->>K: Install script and agy
    U->>K: Press 4 to sign in
    K->>A: Run the sign-in command
    A->>G: Google sign-in in the browser
    K->>A: Check the sign-in status
    A-->>K: Only the result code is used
    U->>A: Type your request
    A->>G: Conversation and file content
    G-->>A: AI answer
```

| When | Where it goes | What is sent | By |
|---|---|---|---|
| `7` diagnose | `antigravity.google`, a Google update server (a `run.app` address) | Connection check requests (HEAD) | Kit |
| `1` install | The official install address | Downloads and runs the install script | Kit |
| Sign-in | Google | Your Google sign-in (typed in the browser) | `agy` |
| AI conversation | Google services | What you type and file content (Google's terms and privacy policy apply) | `agy` |
| Kit records | Stays on your PC | Recent folders, backups and so on | Kit |

- The connection check happens only in **Diagnose `[7]`**. It contacts `https://antigravity.google/cli/install.ps1` and the server that holds `agy` update information.
- The kit's code has no function that sends usage records to the maker.
- Network traffic from **`agy` itself**, such as `agy update`, plugins and MCP, belongs to `agy` and those tools.

### What the kit protects

- It **never asks for, reads or stores** sign-in tokens, API keys or passwords. (Exception: the backup made before installing copies the PowerShell startup files whole, so a secret written in them is also in the copy, and it stays even after "remove as much as possible".) It only checks **whether** `GEMINI_API_KEY` exists. Note that the official docs say setting this variable alone does not turn on API key sign-in.
- It does not ask for administrator rights.
- It backs up the original PATH before changing it. If the backup fails, PATH is not changed.
- It reads terminal startup files only to report the **file and line number** of an `agy` alias. It does not print the line and the kit does not edit the file. Before installing, it copies those files to the kit folder on your PC. **The official installer can remove `agy` aliases.**
- For sign-in status it reads **only the exit code** of `agy login --status`. The account email in that output is never shown or stored.

### Care when operating

- When you give the kit to someone, give only the ZIP and `.sha256` built in `dist`. Do not copy the whole repository folder to them.
- Do not upload `.env`, keys, certificates, diagnosis reports, `CHECKPOINT.md` or documents with personal paths to the repository. `.gitignore` only reduces mistakes and cannot stop everything, so check before uploading.
- Before making the repository public, review [Law and commercial use](#legal) again. Once public, copies may remain, so it is hard to undo.
- If `agy` or the terms change, the kit and this manual may no longer match. After an update, check with `[7]` and read the official terms again.

### Risks you should know

| Risk | Explanation and what to do |
|---|---|
| Official install script | A script from the internet is run right away. Check that the address is `https://antigravity.google/` before agreeing. |
| `-ExecutionPolicy Bypass` | The `.bat` runs `menu.ps1` from the same folder with this setting. Both files are text you can read in Notepad. Run only files from a source you trust. |
| AI access to files | The AI can read and change files in the work folder. Avoid broad folders and keep backups. |
| Conversation content | What you type and file content may be sent to Google. Do not enter passwords, keys, personal data of customers or staff, or company secrets. |
| Plugins, MCP | Code written by others may run. The MCP add menu blocks `--env`, `--header`, `-e` and `-H` written on their own or with the value glued on (`=value`, `-ename=value`, `-Hname:value`), and rejects overly long values. **It is not a secret filter.** Other forms can pass, so do not put secrets in names, addresses or arguments. |
| PATH and terminal settings backups | They contain your original PATH and PowerShell startup files (including any secrets in them). Do not share them. |
| Diagnosis report | User name and home path are masked, but **it cannot promise that all personal data is removed.** Open and check it before sharing. |
| Screenshots | Hide your email, codes, tokens and addresses (URLs) on sign-in screens before sending. |

<a id="trouble"></a>

## Problems and errors

Try `[7]` Diagnose first. Its marks are `[정상]` (OK), `[주의]` (warning), `[문제]` (problem) and `[확인 불가]` (unknown).

| Symptom | What to try |
|---|---|
| The window closes at once or shows "Could not run the menu" | Check that you extracted the ZIP and both files are in the same folder |
| "menu.ps1 was not found next to this file." | Check that `menu.ps1` is in the same folder with its name unchanged |
| "Windows PowerShell 5.1 was not found" | Windows PowerShell is missing or elsewhere on this PC. Ask your PC administrator |
| Security warning, blocked by antivirus | Check the source and files and the antivirus block history. If you do not understand why, do not run it |
| Scripts are blocked on a work PC | It may be company policy. Ask your administrator |
| It stays on "상태를 확인하는 중" (checking) for a long time | Antivirus may be scanning. Wait up to about 20 seconds |
| The install could not be confirmed | Check the internet and the English messages, then use `[7]` |
| Cannot reach the install server (including proxy error 407) | Check the internet, proxy, firewall and antivirus |
| `agy` is not found in a command window after installing | Open a **new** command window. In `[7]` answer `Y` to repair PATH |
| Update is blocked because `agy` is "running" | Close all `agy` windows |
| Update stays blocked | Check the update lock file in `[7]` (delete it only if updates are really stuck) |
| The file exists but does not run | Check antivirus quarantine → `[9]` stage 1 → `[1]` |
| The sign-in browser does not open | Set a default browser in Windows. If the `agy` screen shows an address, paste it into a browser. See the [official docs](https://antigravity.google/docs). Korean details: [TROUBLESHOOT_KO.txt](./TROUBLESHOOT_KO.txt) |
| "예상하지 못한 오류" (unexpected error) | Run `[7]` and save the report |
| The report cannot be saved | Check permissions, free space and antivirus for Documents. A photo of the diagnosis screen also works (first hide your user name and personal folder paths if they show) |
| Uninstall shows failed or skipped | Read the reason, close `agy` windows and use `[9]` again |
| The shortcut does not open | Start the `.bat` in its new place, then `[A]` → `[S]` |
| It says another shortcut with the same name exists | If you do not need it, delete it from the desktop yourself, then `[A]` → `[S]` |
| Letter keys do not respond | Switch the input mode or use the arrow keys |
| A window asks for administrator rights | The kit does not ask for them. Check the program name and publisher; if unknown, choose "No" |
| Korean input is dropped on the `agy` screen | It may be a problem of the `agy` screen that the kit cannot fix. See the [official repository issues](https://github.com/google-antigravity/antigravity-cli/issues) |
| Lines wrap in a narrow window | Widen the window. Some messages are longer than 80 columns |
| Ctrl+C during installation closed the kit | Start it again and check the state with `[7]` |

When asking for help, **never send** passwords, tokens or API keys to anyone.

<a id="faq"></a>

## Frequently asked questions (FAQ)

### Is this made by Google?

No. It is an **unofficial** helper made under the name SoDam AI Studio.

### Does it cost money?

The kit files have no fee. Google's plans and limits apply to `agy` and AI use. See the [official pricing page](https://antigravity.google/pricing/).

### Is my account safe if I use it?

**That cannot be promised.** As of 2026-12-25 the terms say that wrapping the unmodified `agy` through its supported interfaces is permitted, but Google has not checked this kit and the terms can change. Read [Terms and conditions of the service](#legal-terms), and if you are unsure, use `agy` the official way without this kit.

### Why is a folder needed? I only want to install.

Installing needs no folder. When you start a conversation, the AI needs a place to work.

### Can I rename the folder or files?

The folder and `.bat`, yes. `menu.ps1`, no. Avoid folders named like `%name%` and paths longer than about 260 characters.

### Can I use it without the internet?

The menu, help, parts of diagnosis and uninstall open, but install, sign-in, AI conversation and update need the internet.

### Does it work on a phone or a Mac?

This kit is Windows only. For `agy` on other devices, see the official docs.

### I cannot find 0.10.0 on the Releases page

The `v0.10.0` Release has not been created yet. Use `Code` → `Download ZIP` as described in [How to download](#download).

### Does the kit see my password when I sign in?

The kit does not ask for passwords. You sign in on the Google screen that `agy` opens.

### Does uninstalling sign me out?

No. Sign out with `[5]` first.

### Can everything be removed without a trace?

The kit deletes only its fixed scope. See the table of [what remains](#uninstall).

### Why is there no option to skip permission prompts?

Skipping permission prompts, remote control, microphone sharing, editor integration, sandbox mode and deleting conversations one by one were **left out on purpose**, because they are risky for beginners or do not fit the purpose of the kit. However, stage 2 of `[9]` uninstall deletes **all conversation history**.

### May I use it for company work?

The license of the kit files and the conditions of Google's service are **separate things**. Read [Commercial use](#legal-commercial) and get approval from the responsible team or a lawyer before using it for work.

<a id="verify"></a>

## Verification status

Only the scope marked as checked has been checked.

| Item | Status |
|---|---|
| State detection, PATH editing, uninstall rules, menu input, argument passing | Automated tests (fake `agy`, temporary folders) |
| Same shape, required sections and relative links in the Korean and English READMEs | Automated tests |
| The 4 Mermaid pictures in the README are displayed | Checked on the GitHub web page (other editors not checked) |
| The same package as `Download ZIP`, extracted and started with `.bat` (fake `agy`, isolated folder) | Checked |
| PATH registry read/write | Checked on a test-only registry key |
| `.bat` → help → exit (`cmd`, scripted input) | Checked |
| The kit survives Ctrl+C while a program is running | Checked with a fake program only (real `agy` not verified) |
| Command and option names of `agy` 1.6.4 | Checked from its help output |
| Detecting sign-in, sign-out and usage support (`agy help name`) | Checked with the real `agy` 1.6.4 |
| Sign-in status (`agy login --status`) | Checked **once while signed in**, real `agy` 1.6.4, one PC. The signed-out case only with a fake program |
| PATH and terminal settings backup before install | Fake environment only |
| Start from unusual or Unicode folders and a renamed `.bat` | Automated tests (one PC, Windows 11, scripted input) |
| Double-click from Explorer, Korean text, arrow keys | Not verified (the user checked only the double-click step, on the menu before the redesign) |
| Esc confirmation on the first screen, discarding buffered keys | Not verified (needs a real window) |
| Menu keys in Korean input mode | Not verified (needs a real window) |
| Quick start and continue with the real `agy` | Not verified |
| Guided first setup | Fake environment only; not verified |
| Desktop shortcut | Temporary folder only; not verified on a real desktop |
| Real install | Not verified |
| Real uninstall | Checked once (2026-11-29, one PC, stage 2, earlier version). An old `.old` file was left behind and has since been added to the list; **removing it has not been verified for real**. Stage 1 not verified |
| Sign-in | Not verified |
| Sign-out | Not verified |
| Update | Not verified |
| Account usage (`agy usage`) | Not verified |
| Windows 10, ARM64, other Windows versions, other display languages, other PCs, network folders | Not verified |
| Code analysis tool (PSScriptAnalyzer 1.25.0) | No errors. The remaining warnings are about writing style |

<a id="legal"></a>

## Law, copyright, license and commercial use

> This section is **for reference only and is not legal advice.** It gives no legal guarantee. Quotes from the Additional Terms, FAQ and pricing page were checked again on 2026-12-25; the other documents (Google Terms of Service, Generative AI policy, brand guidance, official repository) were checked on 2026-11-29; the plain explanations are only an aid. Terms can change, and **the original text prevails.** Get a lawyer's review before using this for work, selling it or distributing it.

### Three different things

| Subject | Rules that apply |
|---|---|
| ① The files of this kit | Apache License 2.0 |
| ② The `agy` program | Google's separate conditions. Not included in the kit |
| ③ The Antigravity service and AI use | Google's terms, privacy policy and plan conditions |

**The license of ① gives no rights at all to ② or ③.**

<a id="legal-kit"></a>

### Copyright and license of this kit

- Copyright notice: **Copyright 2026 SoDam AI Studio**
- License: [Apache License 2.0](./LICENSE). Notice: [NOTICE](./NOTICE)
- The copyright notice covers this kit's code, manuals and screen pictures. It **does not cover** the `agy` program, Google's trademarks or the quoted terms.
- The kit contains no libraries, fonts or icon files made by others.
- This kit was written with help from AI coding tools. How far work made with AI help is protected by copyright can differ by country and case.

| Under Apache 2.0 (summary, the original text prevails) | Content |
|---|---|
| Allowed | Use, copy, change, distribute and **commercial use** (of the kit files only) |
| Duties when distributing | Give a copy of `LICENSE` / mark changed files with a clear notice / keep existing copyright, patent, trademark and attribution notices / pass on the notices in `NOTICE` |
| Patents | Includes a patent license from contributors, which can end if you start patent litigation (section 3) |
| Trademarks | Gives **no** right to use names or trademarks (section 6) |
| Warranty | Provided **as is**, without warranty (section 7) |
| Liability | Limited as far as the law allows (section 8) |

<a id="legal-agy"></a>

### Rights in the `agy` program

- The kit **does not contain** the `agy` program or any part of it. Your PC downloads it directly from Google's official address.
- In the [official repository](https://github.com/google-antigravity/antigravity-cli) checked on 2026-11-29, **no LICENSE file or license statement was found** (the LICENSE address returned 404). A public repository alone gives no right to copy, change or redistribute.
- So **do not put** `agy.exe` or the install script into the kit, and do not redistribute them.

<a id="legal-terms"></a>

### Terms and conditions of the service

Checked on 2026-12-25.

| Topic | Official text (excerpt) | Plain meaning | Source |
|---|---|---|---|
| Permitted | "running the unmodified Antigravity harness through its supported interfaces … is permitted" | Using the unmodified `agy` in supported ways (wrapping it in another interface, calling it as a tool, `agy -p`, plugins and settings) is permitted | [Additional Terms](https://antigravity.google/terms/), [FAQ](https://antigravity.google/docs/faq/) |
| Prohibited 1 | "using entitlements or credentials (such as OAuth tokens) provided by the Antigravity service directly within third-party software, tools, or services outside the official Antigravity runtime" | Using your sign-in data or entitlements directly outside the official program | [Additional Terms](https://antigravity.google/terms/) |
| Prohibited 2 | "modifying or bypassing the Antigravity runtime, or repurposing the Antigravity harness to act as a raw model proxy for an external agent loop or inference backend" | Changing or bypassing the runtime, or using `agy` as a model pipe for another AI tool | [Additional Terms](https://antigravity.google/terms/) |
| Prohibited 3 | "sharing, pooling, or reselling individual entitlements across multiple users" | Sharing or reselling one person's entitlements | [Additional Terms](https://antigravity.google/terms/) |
| Consequence | "Violations may result in suspension of your Antigravity access with an appeal path for re-enablement. This will have no impact on your broader Google account." | Antigravity access can be suspended, with an appeal path; your wider Google account is not affected | [Additional Terms](https://antigravity.google/terms/) |
| Age | "Antigravity is unavailable to users under 18." | Not available under 18 | [Official FAQ](https://antigravity.google/docs/faq/) |
| Responsibility for AI actions | "You are solely responsible for: (a) the actions and tasks performed by an AI Agent" | You are responsible for what the AI does | [Additional Terms](https://antigravity.google/terms/) |

- This kit runs the installed `agy.exe` **as it is**, does not read or move your sign-in data, and does not switch accounts. That appears to fit the "permitted" description above, but **Google has not checked or approved this kit.**
- The sentence this manual quoted on 2026-11-29, saying that access through third-party tools breaches the terms, was not found on either page on 2026-12-25. Terms can change, so read the original yourself.
- Besides the Additional Terms, the [Google Terms of Service](https://policies.google.com/terms), the [Privacy Policy](https://policies.google.com/privacy) and the [Generative AI Prohibited Use Policy](https://policies.google.com/terms/generative-ai/use-policy) may apply. If you use it through your company or Google Cloud, the separate terms accepted by your administrator apply.
- If you choose an AI model from a company other than Google, **that model's terms** apply too.

<a id="legal-commercial"></a>

### Commercial use

| Situation | Assessment |
|---|---|
| Using, changing or distributing the kit **files** commercially | Possible if you follow Apache 2.0. Check the trademark and name issue below separately |
| Selling the kit or putting it into a paid service | The license allows use of the files, but **the prohibited acts in Google's terms (table above) and the trademark rules must be checked separately.** Do not do it without legal review |
| Using `agy` for work | You must follow Google's terms and your chosen plan. The pricing page has a Business plan through Google Cloud with "Access under Google Cloud Terms of Service" |
| Using a consumer Free, Pro or Ultra plan for work | In the Additional Terms checked, **no dedicated clause allowing or banning this was found.** Do not read that as permission. The FAQ says business plans (Gemini Team, Google Workspace pay-as-you-go) need a work account |
| Google Workspace accounts | FAQ: "Google Workspace subscriptions don’t include Antigravity usage, higher rate limits, or AI credits". An organization needs a Gemini Team plan or pay-as-you-go turned on by its administrator |
| Using AI output in products or work | See "AI output" below |
| Using it as a business or organization | The Google Terms of Service (South Korea version, effective 2026-07-30) set, for business users and organizations, **a duty to indemnify Google** and a liability limit (the greater of US$500 or 125% of fees paid in the last 12 months). An authorized person must agree. Check the version that applies to your country |

**Checklist before using it for work**

1. Have you read the latest [Antigravity terms](https://antigravity.google/terms/), [FAQ](https://antigravity.google/docs/faq/) and [pricing](https://antigravity.google/pricing/)?
2. Do you have the right account and plan for your organization?
3. Have your organization and legal team approved third-party tools, including this kit?
4. Is your input free of personal data, customer material, trade secrets and other people's copyrighted work? Do you have the right to enter it?
5. Does a person review the licenses and possible rights violations of code, text and images made by the AI?

### AI output

- Google Terms of Service: "Google won’t claim ownership over that content." This means Google does not claim ownership of generated content. **It does not promise that you gain sole copyright, or that the output does not violate others' rights.**
- Prohibited: "using AI-generated content from our services to develop machine learning models or related AI technology". You may not use content made by Google's AI to develop machine learning models or related AI technology.
- The Prohibited Use Policy (revised 2024-12-17) bans misrepresenting where generated content came from (for example claiming it was made only by a human).
- AI output can be wrong. It does not replace professional judgment such as legal, medical or financial advice.

### Data and personal information

- Additional Terms: "We use Interactions to evaluate, develop, and improve Google and Alphabet research, products, services and machine learning technologies." Data about your interactions is used to evaluate, develop and improve Google and Alphabet research, products, services and **machine learning technologies**.
- Additional Terms: "Google employees and contractors may access, view, review and use Interactions."
- You can change collection preferences in the settings screen. The original text adds: "Even when your Telemetry is toggled off, Google still uses your data to provide the service". The Additional Terms say to email `antigravity-support@google.com` to request deletion of your data.
- The Additional Terms say that some third-party AI models require the telemetry setting to be on, and that their provider keeps the data for 30 days for safety.
- If you use it at work or handle other people's personal data, check the laws that apply (in Korea, the Personal Information Protection Act) and company rules **first**.

### Trademarks and names

- Antigravity, Google and Gemini are trademarks of their owners. Google is a trademark of Google LLC.
- This kit does not use Google's logos and has no affiliation, certification, approval or sponsorship from Google.
- **Known issue:** Google's [brand guidance](https://partnermarketinghub.withgoogle.com/brands/google/branding-guidelines/how-to-talk-about-googles-brand/) says "Don’t incorporate Google names or product names into the name of your brand, product, business", and also says not to shorten, combine or hyphenate trademarked names. The name of this kit and its file names contain "Antigravity". **The repository is already public, so this issue applies now, and whether to rename it must be reviewed before commercial use or a finished release.** Writing "unofficial" alone does not remove this issue.

### Disclaimer

- The kit is provided **as is**, without any warranty.
- As far as the law allows, you are responsible for file loss, account limits, charges, data exposure and other results of using it.
- Nothing here is meant to remove liability that the law does not allow to be limited.

### Official documents

| Document | Address |
|---|---|
| Official docs | https://antigravity.google/docs |
| Additional terms | https://antigravity.google/terms/ |
| FAQ | https://antigravity.google/docs/faq/ |
| Pricing | https://antigravity.google/pricing/ |
| Troubleshooting | https://antigravity.google/docs/cli/troubleshooting/ |
| Google Terms of Service | https://policies.google.com/terms |
| Privacy Policy | https://policies.google.com/privacy |
| Generative AI Prohibited Use Policy | https://policies.google.com/terms/generative-ai/use-policy |
| Apache License 2.0 text | https://www.apache.org/licenses/LICENSE-2.0 |

[Back to contents](#toc)
