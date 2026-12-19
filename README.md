# Git Extensions (Flutter)

Desktop Git GUI inspired by [Git Extensions](https://github.com/gitextensions/gitextensions) for **macOS** (also builds on Windows for development). Windows-style dense UI via `fluent_ui`. Shells out to the real `git` CLI.

## Fix isolation

Read **[ARCHITECTURE.md](ARCHITECTURE.md)** before changing code. Each layer has a clear BOUNDARY so fixing parsers does not require touching UI, and vice versa.

## Run

```bash
# Windows (dev)
flutter run -d windows

# macOS
flutter run -d macos
```

Requires `git` on PATH.

## Cài macOS (.app / .zip)

**Không build được từ Windows.** Xem [docs/INSTALL_MACOS.md](docs/INSTALL_MACOS.md):

- **GitHub Actions:** workflow `macOS release build` → tải artifact zip
- **Trên Mac:** `./tool/build_macos.sh` → `dist/GitExtensions-macOS-v*.zip`
- Sau CI: gửi Telegram (cần secrets `TELEGRAM_BOT_TOKEN`, `TELEGRAM_CHAT_ID`) — xem [docs/INSTALL_MACOS.md](docs/INSTALL_MACOS.md)

## Features

**MVP**
- Open repo + recent list
- Revision grid (Working directory / Index + history)
- Left tree: branches / remotes / tags
- Bottom tabs: Commit / Diff / File tree / Console
- Commit (stage / unstage / amend)
- Create / checkout branch
- Fetch / Pull / Push

**Phase 8+**
- Stash (list / push / apply / pop / drop)
- Merge + rebase (non-interactive) + abort/continue
- Conflict resolve (Ours / Theirs / mark resolved)
- File history + blame
- Submodule list / update / sync
- Theme toggle + hotkeys (Ctrl/Cmd+O/S/R/H/T, Shift+S stash)

See [ARCHITECTURE.md](ARCHITECTURE.md) for fix-isolation map.

## Layout

```
lib/
  domain/     # models only
  git/        # Executable, Commands, Module, parsers
  state/      # Riverpod RepoController
  ui/         # Browse shell, grid, tree, dialogs
```
