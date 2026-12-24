# Todo Plugin for DMS Launcher


[![RELEASE](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fgithub.com%2Fiskepr%2FDankTodoLauncher%2Fraw%2Frefs%2Fheads%2Fmain%2Fplugin.json&query=version&style=for-the-badge&label=RELEASE&labelColor=101418&color=9ccbfb)](https://danklinux.com/plugins)

A lightweight launcher plugin for [DankMaterialShell](https://github.com/AvengeMedia/DankMaterialShell) built with QML to seamlessly manage your daily tasks directly from your launcher.

## Features

* **Bilingual Support**
  * Configurable via settings (English and Arabic) with immediate interface updates.
* **Full Task Management**
  * **Add Tasks:** Type your query right after the trigger to instantly create a task.
    <br><img src="https://github.com/iskepr/DankTodoLauncher/blob/main/screenshots/add.png?raw=true" width="400" alt="Adding a Task" />
  * **View Tasks:** Clear, distraction-free layout of your current pending list.
    <br><img src="https://github.com/iskepr/DankTodoLauncher/blob/main/screenshots/tasks.png?raw=true" width="400" alt="Todo List Overview" />
  * **Toggle & Complete:** Press Enter on any item to mark it as done or restore it.
  * **Clear Completed:** Quickly sweep away all finished tasks to keep your list clean.
    <br><img src="https://github.com/iskepr/DankTodoLauncher/blob/main/screenshots/clear.png?raw=true" width="400" alt="Clearing Completed Tasks" />
  * **Clear All:** Wipe the entire list clean when you want a fresh start.
    <br><img src="https://github.com/iskepr/DankTodoLauncher/blob/main/screenshots/clear_all.png?raw=true" width="400" alt="Clearing All Tasks" />
* **Folders**
  * Sort tasks into folders straight from the task name: end it with a dash and the folder name.
  * `^ Buy groceries - عام` style suffixes are stripped from the saved task, and the task lands in that folder (the suffix has to match a folder from the settings, or one of its symbols).
  * A single letter picks the folder whose name starts with it (`- ح` → `حضور`).
  * No suffix means the default folder (initially `عام`). An unknown suffix keeps the task text intact, saves it in the default folder and shows a warning.
  * Folders and their extra symbols are managed from the plugin settings.
* **Obsidian Vault**
  * Point the plugin at an Obsidian vault folder and every task lives in a plain markdown file Obsidian already reads as a task.
  * Each folder maps to one file, with an optional path per folder (relative to the vault, and it has to stay inside it).
  * Written as `- [ ] text` and `- [x] text ✅ 2026-12-25`, so Obsidian's own task list and the Tasks plugin both pick them up.
    <br><img src="https://github.com/iskepr/DankTodoLauncher/blob/feat/folder-routing/screenshots/vault_tasks.png?raw=true" width="400" alt="Tasks read from the vault" />
* **Markdown Export**
  * Export your current and completed tasks into a beautifully structured `.md` file with completion dates.
    <br><img src="https://github.com/iskepr/DankTodoLauncher/blob/main/screenshots/export.png?raw=true" width="400" alt="Exporting Tasks" />
* **Bar Widget**
  * The same plugin also lives in the top bar: a pill that shows the next pending task, or a short "No tasks" text.
  * Clicking the pill opens the launcher straight on the task list.
  * It refreshes every 5 seconds, so tasks added, completed or edited from the bar or from Obsidian show up on their own.
    <br><img src="https://github.com/iskepr/DankTodoLauncher/blob/feat/folder-routing/screenshots/bar_pill.png?raw=true" width="620" alt="Next task in the bar" />
    <br><img src="https://github.com/iskepr/DankTodoLauncher/blob/feat/folder-routing/screenshots/bar_click.png?raw=true" width="400" alt="The task list the pill opens" />


## Obsidian Vault

The plugin can read and write your tasks inside an Obsidian vault instead of its own local storage.

### Settings

* **Vault path** — absolute path to the vault folder, e.g. `/home/user/Obsidian/MyVault`. Leave it empty to keep the old local-only behaviour.
* **Tasks subfolder** — folder inside the vault that holds the task files. Empty means the vault root, default is `Tasks`.
* **File path per folder** — every routing folder has its own path field:
  * empty → `<vault>/<tasks subfolder>/<folder name>.md`
  * relative → resolved from the vault root, e.g. `Notes/todo.md`
  * absolute (or `~/...`) → allowed as long as it still points inside the vault; anything outside is refused, so a `../` in the path cannot reach another file
* Each folder row shows the file it resolves to and whether that file is readable and writable. A missing file inside the vault is fine (it is created on the first task); a missing folder, a file that cannot be read, or a path outside the vault shows an error and the plugin will not write over it.
* Renaming a folder renames its file too (the rename is refused if the new name is taken, or if the new file already exists). Deleting a folder first moves its tasks into the default folder's file, confirms they are there, then archives the old file as `<file>.md.removed`.
* Two folders can never point at the same file: a duplicate name or a duplicate resolved path is refused in the settings.

### File format

```markdown
# حضور

- [ ] مراجعة محاضرة الأسبوع
- [x] تسليم الواجب ✅ 2026-12-25
```

* One task per line, `- [ ]` for pending and `- [x]` for done.
* Completed tasks carry their completion date as `✅ YYYY-MM-DD`, the format the Obsidian Tasks plugin reads.
* Anything else in the file (headings, notes, blank lines) is left untouched — the plugin only edits the task line it is changing.

### Safety

* Nothing is written before the file has been read successfully. Adding a task while the first read is still running waits for it instead of writing over an empty snapshot.
* Writes are atomic: the new content goes to `<file>.tmp` and is renamed over the file.
* The first time the plugin edits a file it copies it to `<file>.bak` next to it, once.
* If the vault path is missing, not writable, or not searchable, the launcher and the settings both show a clear error and nothing is written — a missing vault is never created by a write.
* A file that could not be read is never overwritten, so no task can be lost by a broken path.
* A failed write is reported as an error and the task list goes back to what is on disk, so the launcher never shows a task that was not saved.
* No file outside the vault is ever read or written, whatever the folder path says.

### Importing old tasks

If you used the plugin before the vault, the settings page shows the old local tasks with an **استيراد للڤولت** button. It appends them to the folder files, re-reads every file to confirm they landed (duplicates included), and only then clears the old local storage. If the vault folder is missing, a file cannot be read, or a write fails halfway, it stops and keeps the old tasks.

### Tests

```bash
node tests/vault.test.js
```

The tests run the same shell scripts and the same vault operations the plugin uses against a real vault folder: an existing file with a failing read, a `../` path, an import that fails halfway, a folder rename, a folder delete, a write that cannot land, and a directory sitting where a task file should be. Every test deletes its own temporary vault, and the whole run uses one temporary folder that is removed at the end.

<br><img src="https://github.com/iskepr/DankTodoLauncher/blob/feat/folder-routing/screenshots/vault_settings.png?raw=true" width="480" alt="Vault settings" />

## Bar Widget

One plugin, two surfaces. `plugin.json` is a `composite` plugin with a `components` map, so the launcher and the bar pill are the same install:

```json
"type": "composite",
"components": {
  "launcher": "./TodoLauncher.qml",
  "widget": "./TodoBar.qml"
}
```

* The pill shows the first unfinished task in the same order the launcher lists them: folders in settings order, then the file order inside each folder.
* Clicking it opens the launcher with the trigger already typed (`^`), which is the task list itself — no second UI to keep in sync.
* Settings: show/hide the pill, which folder it reads from (default: all folders), and the max text length (default 24 characters, `…` after the cut).
* The pill re-reads the task files every 5 seconds while it is visible; right-click it to refresh immediately.
* Add it to the bar from DMS: Settings → Bar → add the `Todo` widget. On a vertical bar it shows the icon and the pending count.

## Installation

### Nix (flake)

Add as a `flake = false` input and include in your DMS plugin configuration:

```nix
inputs.dms-plugin-todo = {
  url = "github:iskepr/DankTodoLauncher";
  flake = false;
};

programs.dank-material-shell.plugins.DankTodoLauncher = {
  enable = true;
  src = inputs.dms-plugin-todo;
};

```

### Manual

Clone the repository directly into your DMS plugins directory:

```bash
git clone https://github.com/iskepr/DankTodoLauncher.git ~/.config/DankMaterialShell/plugins/DankTodoLauncher/

```

The plugin is a `composite` plugin: it loads both `TodoLauncher.qml` (launcher) and `TodoBar.qml` (bar widget) from the same folder.

## Usage

Activate with `^` (default trigger) in the DMS launcher, then:

* `^ Finish the backend` — add a new task
* `^ clear` (or `^ مسح`) — clear completed tasks
* `^ clear all` (or `^ مسح الكل`) — clear all tasks
* `^ export` (or `^ تصدير`) — export tasks to Markdown
* Select any task and press Enter to toggle its completion status

### Folders

End the task name with a dash and a folder reference to route it:

| You type | Saved as | Folder |
| --- | --- | --- |
| `صلي الجمعة` | `صلي الجمعة` | `عام` (default) |
| `صلي الجمعة - حضور` | `صلي الجمعة` | `حضور` (full name) |
| `صلي الجمعة - ح` | `صلي الجمعة` | the folder whose name starts with `ح` |
| `صلي الجمعة - سفر` | `صلي الجمعة - سفر` | `عام`, with an unknown-suffix warning |

* Matching ignores Arabic diacritics, hamza forms (`أ إ آ` → `ا`), `ة`/`ه`, `ى`/`ي`, extra spaces, and accepts `-`, `–` and `—` as the separator.
* The separator is the **last** dash that has a space next to it, so a name like `مراجعة كود - نسخة 2 - مذاكرة` keeps `مراجعة كود - نسخة 2` and routes to `مذاكرة`.
* A single letter that matches more than one folder is treated as ambiguous: the task goes to the default folder and the warning lists the candidates.
* Typing a folder suffix in the launcher also filters the list to that folder (`^ صلي - ح` shows the `صلي` tasks in `حضور`).
* Folders are stored in the plugin settings. `عام` is the default folder: it can be renamed, but not deleted, and tasks of a deleted folder fall back to it.

## Requirements

* [DankMaterialShell](https://github.com/AvengeMedia/DankMaterialShell)
* Standard Unix shell (`sh` for exporting files)

## License

MIT

* **GitHub:** [iskepr](https://github.com/iskepr)
