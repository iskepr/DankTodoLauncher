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
* **Markdown Export**
  * Export your current and completed tasks into a beautifully structured `.md` file with completion dates.
    <br><img src="https://github.com/iskepr/DankTodoLauncher/blob/main/screenshots/export.png?raw=true" width="400" alt="Exporting Tasks" />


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
