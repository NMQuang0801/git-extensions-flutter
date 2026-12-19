# Architecture & Fix Isolation Notes

App Flutter (macOS/Windows desktop) bắt chước layout/hành vi Git Extensions.
Gọi **git CLI** thật — không libgit2.

## Layer map (sửa đúng chỗ)

| Layer | Path | Được phụ thuộc bởi | KHÔNG được import |
| --- | --- | --- | --- |
| `domain` | `lib/domain/` | mọi layer | `git/`, `ui/`, Flutter widgets |
| `git` | `lib/git/` | `state/`, tests | `ui/` (widgets) |
| `state` | `lib/state/` | `ui/` | widgets nặng / dialog layout |
| `ui` | `lib/ui/` | `app/` only | spawn `Process` trực tiếp |
| `app` | `lib/app/`, `main.dart` | — | logic parse git |

## Quy tắc chống lan lỗi

1. **Chỉ spawn git trong `GitExecutable`** (`lib/git/executable.dart`).
   - Fix lỗi process/encoding/exit code → chỉ sửa file này + test tương ứng.
   - UI/dialog **cấm** `Process.start('git', ...)`.

2. **Chỉ dựng argument trong `Commands`** (`lib/git/commands.dart`).
   - Đổi flag `git log` / `status` → chỉ `Commands` + parser đi kèm.
   - Không nối chuỗi args trong widget.

3. **Parse output chỉ trong `lib/git/parsers/`**.
   - Lỗi “cột Message/Author sai” → `revision_log_parser.dart`.
   - Lỗi stage list → `status_parser.dart`.
   - Lỗi tree refs → `ref_parser.dart`.
   - Model (`GitRevision`…) **không** parse text git.

4. **Model immutable trong `domain/`**.
   - Đổi shape SHA/commit → `domain` + cập nhật parser + UI bind field.
   - Không nhét UI helper vào model.

5. **Refresh repo qua `RepoController`** (`lib/state/repo_controller.dart`).
   - Sau commit/checkout/push → gọi `refreshAfterMutation()`.
   - Đừng tự `invalidate` lung tung từ dialog (tránh double-load / race).

6. **UI layout tách widget**.
   - Shell 3 pane: `browse_page.dart` (chia vùng thôi).
   - Grid: `revision_grid.dart` — lỗi vẽ graph không sửa left tree.
   - Left tree: `repo_objects_tree.dart`.
   - Bottom tabs: `commit_details_panel.dart`.
   - Dialogs: `lib/ui/dialogs/` — mỗi dialog một file.

7. **Console log** (`ConsoleLogNotifier`) chỉ nhận text từ `GitExecutable`.
   - Đừng log từ UI bằng cách chạy lại lệnh.

## Phase ownership

| Phase | Sở hữu chính | Đụng sang |
| --- | --- | --- |
| 0 Scaffold | `executable`, `git_path`, `main` | — |
| 1 Browse shell | `browse_page`, recent repos | `RepoController.open` |
| 2 Grid | `revision_log_parser`, `revision_grid` | `RepoController.revisions` |
| 3 Left tree | `ref_parser`, `repo_objects_tree` | refresh refs only |
| 4 Details | `commit_details_panel`, show/diff helpers | selected revision |
| 5 Commit | `status_parser`, `commit_dialog` | `refreshAfterMutation` |
| 6 Branch | `branch_dialogs` + Commands checkout | refresh refs+revisions |
| 7 Remote | `remote_dialogs` fetch/pull/push | refresh all |
| 8 Stash | `stash_parser`, `stash_dialogs`, left tree Stashes | `refreshAfterMutation` |
| 9 Merge/Rebase | `merge_rebase_dialogs` + Commands merge/rebase | open ConflictDialog on fail |
| 10 Conflicts | `conflict_parser`, `conflict_dialog` | Ours/Theirs/mark + abort |
| 11 History/Blame | `file_history_dialog`, BlameParser | path input only |
| 12 Submodules | `submodule_parser`, left tree + update/sync | Commands.submodule* |
| 13 Theme/Hotkeys | `app_theme.dart`, `browse_page` Focus/onKeyEvent | không đụng git parsers |
| Open folder | `folder_picker.dart`, macOS entitlements, `main` skipEntitlementsChecks | GitPathResolver |
| Clone/Init | `clone_init_dialogs`, `GitModule.cloneRepository/initRepository` | `RepoController.cloneAndOpen` |
| Tag/Reset/Cherry-pick | `repo_command_dialogs` + Commands | `refreshAfterMutation` |

## Khi fix bug

1. Xác định layer bằng bảng trên.
2. Viết/ cập nhật **unit test parser** trước nếu là lỗi output git.
3. Không “sửa tạm” bằng raw git trong UI.
4. Mutation xong luôn `refreshAfterMutation()` một lần.
