# Todo Plugin for DMS Launcher


[![RELEASE](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fgithub.com%2Fiskepr%2FDankTodoLuncher%2Fraw%2Frefs%2Fheads%2Fmain%2Fplugin.json&query=version&style=for-the-badge&label=RELEASE&labelColor=101418&color=9ccbfb)](https://danklinux.com/plugins)

A lightweight launcher plugin for [DankMaterialShell](https://github.com/AvengeMedia/DankMaterialShell) built with QML to seamlessly manage your daily tasks directly from your launcher.

## Features

* Bilingual support (English and Arabic) configurable via settings
* Full task management: add, complete, and remove tasks on the fly
* Export your current and completed tasks to a structured Markdown file

## Installation

### Nix (flake)

Add as a `flake = false` input and include in your DMS plugin configuration:

```nix
inputs.dms-plugin-todo = {
  url = "github:iskepr/DankTodoLuncher";
  flake = false;
};

programs.dank-material-shell.plugins.DankTodoLuncher = {
  enable = true;
  src = inputs.dms-plugin-todo;
};

```

### Manual

Clone the repository directly into your DMS plugins directory:

```bash
git clone https://github.com/iskepr/DankTodoLuncher.git ~/.config/DankMaterialShell/plugins/DankTodoLuncher/

```

## Usage

Activate with `^` (default trigger) in the DMS launcher, then:

* `^ Finish the backend` — add a new task
* `^ clear` (or `^ مسح`) — clear completed tasks
* `^ clear all` (or `^ مسح الكل`) — clear all tasks
* `^ export` (or `^ تصدير`) — export tasks to Markdown
* Select any task and press Enter to toggle its completion status

## Requirements

* [DankMaterialShell](https://github.com/AvengeMedia/DankMaterialShell)
* Standard Unix shell (`sh` for exporting files)

## License

MIT

* **GitHub:** [iskepr](https://github.com/iskepr)
