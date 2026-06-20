import QtQuick
import Quickshell
import qs.Services

QtObject {
    id: root

    property var pluginService: null
    property string trigger: "^"
    property string pluginName: "todoLauncher"

    property string exportPath: "~/Downloads/tasks.md"

    property string language: "en"

    property string clearDone: language === "en" ? "clear" : "مسح"
    property string clearAll: language === "en" ? "clear all" : "مسح الكل"
    property string exportTasks: language === "en" ? "export" : "تصدير"

    property var tasksList: []

    signal itemsChanged

    property var i18n: {
        "en": {
            "addTask": "Add task: ",
            "addComment": "Press Enter to save",
            "clearDoneName": "Clear completed tasks",
            "clearComment": "Press Enter to clean",
            "clearAllName": "Clear all tasks",
            "exportName": "Export tasks to Markdown",
            "exportComment": "Will save in ",
            "pressComplete": "Press Enter to complete",
            "pressRestore": "Press Enter to restore",
            "noTasks": "No tasks pending.",
            "noTasksComment": "Type something to add a task",
            "oldDate": "Old date",
            "mdCurrent": "# Current Tasks\n\n",
            "mdCompleted": "\n# Completed Tasks\n"
        },
        "ar": {
            "addTask": "ضيف تاسك: ",
            "addComment": "اضغط Enter عشان تحفظه",
            "clearDoneName": "امسح كل التاسكات اللي خلصت",
            "clearComment": "اضغط Enter للتنظيف",
            "clearAllName": "امسح كل التاسكات",
            "exportName": "صدر التاسكات لملف Markdown",
            "exportComment": "هيحفظ في ",
            "pressComplete": "اضغط Enter عشان تخلصه",
            "pressRestore": "اضغط Enter عشان ترجعه للمهام",
            "noTasks": "مفيش تاسكات وراك.",
            "noTasksComment": "اكتب حاجة تضيف مهام",
            "oldDate": "تاريخ قديم",
            "mdCurrent": "# المهام الحالية\n\n",
            "mdCompleted": "\n# المهام المكتملة\n"
        }
    }

    function t(key) {
        let lang = i18n[root.language] ? root.language : "en";
        return i18n[lang][key] || key;
    }

    Component.onCompleted: loadSettings()

    onPluginServiceChanged: {
        if (pluginService)
            loadSettings();
    }

    function loadSettings() {
        if (!pluginService)
            return;

        trigger = pluginService.loadPluginData(root.pluginName, "trigger", root.trigger);
        exportPath = pluginService.loadPluginData(root.pluginName, "exportPath", root.exportPath);
        language = pluginService.loadPluginData(root.pluginName, "language", "en");

        let savedData = pluginService.loadPluginData(root.pluginName, "tasksData", "[]");
        try {
            let parsed = JSON.parse(savedData);
            if (Array.isArray(parsed)) {
                tasksList = parsed;
            }
        } catch (e) {
            tasksList = [];
        }
    }

    function saveTasks() {
        if (pluginService) {
            pluginService.savePluginData(root.pluginName, "tasksData", JSON.stringify(tasksList));
        }
        root.itemsChanged();
    }

    function getItems(query) {
        query = query.trim();
        const items = [];

        if (query !== "" && query !== root.clearDone && query !== root.clearAll && query !== root.exportTasks) {
            items.push({
                name: root.t("addTask") + query,
                icon: "material:add_task",
                comment: root.t("addComment"),
                action: "add:" + query,
                categories: ["Todo"],
                _preScored: 100000
            });
        }

        if (query === root.clearDone) {
            items.push({
                name: root.t("clearDoneName"),
                icon: "material:delete_sweep",
                comment: root.t("clearComment"),
                action: "clearDone",
                categories: ["Todo"],
                _preScored: 100000
            });
        }

        if (query === root.clearAll) {
            items.push({
                name: root.t("clearAllName"),
                icon: "material:delete_sweep",
                comment: root.t("clearComment"),
                action: "clearAll",
                categories: ["Todo"],
                _preScored: 100000
            });
        }

        if (query === root.exportTasks) {
            items.push({
                name: root.t("exportName"),
                icon: "material:import_export",
                comment: root.t("exportComment") + exportPath,
                action: "exportData",
                categories: ["Todo"],
                _preScored: 100000
            });
        }

        let uncompleted = tasksList.filter(function (t) {
            return !t.done;
        });
        let completed = tasksList.filter(function (t) {
            return t.done;
        });

        completed.sort(function (a, b) {
            let dA = a.completionDate || "0000-00-00";
            let dB = b.completionDate || "0000-00-00";
            return dB.localeCompare(dA);
        });

        let uncompScore = 90000;
        for (let i = 0; i < uncompleted.length; i++) {
            let t = uncompleted[i];
            if (query !== "" && query !== root.clearDone && query !== root.clearAll && query !== root.exportTasks && t.text.indexOf(query) === -1)
                continue;

            items.push({
                name: t.text,
                icon: "material:radio_button_unchecked",
                comment: root.t("pressComplete"),
                action: "toggle:" + t.id,
                categories: ["Todo"],
                _preScored: uncompScore--
            });
        }

        let compScore = 80000;
        for (let i = 0; i < completed.length; i++) {
            let t = completed[i];
            if (query !== "" && query !== root.clearDone && query !== root.clearAll && query !== root.exportTasks && t.text.indexOf(query) === -1)
                continue;

            items.push({
                name: t.text,
                icon: "material:check_circle",
                comment: root.t("pressRestore"),
                action: "toggle:" + t.id,
                categories: ["Todo"],
                _preScored: compScore--
            });
        }

        if (items.length === 0 && query === "") {
            items.push({
                name: root.t("noTasks"),
                icon: "material:celebration",
                comment: root.t("noTasksComment"),
                action: "noop",
                categories: ["Todo"],
                _preScored: 50000
            });
        }

        return items;
    }

    function executeItem(item) {
        if (!item || !item.action || item.action === "noop")
            return;

        const parts = item.action.split(":");
        const actionType = parts[0];
        const payload = parts.slice(1).join(":");

        if (actionType === "add") {
            tasksList.push({
                id: Date.now().toString(),
                text: payload,
                done: false,
                completionDate: null
            });
            saveTasks();
        } else if (actionType === "toggle") {
            for (let i = 0; i < tasksList.length; i++) {
                if (tasksList[i].id === payload) {
                    let isDone = !tasksList[i].done;
                    tasksList[i].done = isDone;

                    if (isDone) {
                        let d = new Date();
                        let yyyy = d.getFullYear();
                        let mm = ("0" + (d.getMonth() + 1)).slice(-2);
                        let dd = ("0" + d.getDate()).slice(-2);
                        tasksList[i].completionDate = yyyy + "-" + mm + "-" + dd;
                    } else {
                        tasksList[i].completionDate = null;
                    }
                    break;
                }
            }
            saveTasks();
        } else if (actionType === "clearDone") {
            tasksList = tasksList.filter(function (t) {
                return !t.done;
            });
            saveTasks();
        } else if (actionType === "clearAll") {
            tasksList = [];
            saveTasks();
        } else if (actionType === "exportData") {
            let md = "";
            let uncompleted = tasksList.filter(function (t) {
                return !t.done;
            });

            if (uncompleted.length > 0) {
                md += root.t("mdCurrent");
                for (let i = 0; i < uncompleted.length; i++) {
                    md += "- [ ] " + uncompleted[i].text + "\n";
                }
            }

            let completed = tasksList.filter(function (t) {
                return t.done;
            });

            if (completed.length > 0) {
                completed.sort(function (a, b) {
                    let dA = a.completionDate || "0000-00-00";
                    let dB = b.completionDate || "0000-00-00";
                    return dB.localeCompare(dA);
                });

                md += root.t("mdCompleted");
                let lastExportDate = "";
                for (let i = 0; i < completed.length; i++) {
                    let cDate = completed[i].completionDate || root.t("oldDate");
                    if (cDate !== lastExportDate) {
                        md += "\n## " + cDate + "\n";
                        lastExportDate = cDate;
                    }
                    md += "- [x] " + completed[i].text + "\n";
                }
            }

            const safeMd = md.replace(/'/g, "'\\''");
            Quickshell.execDetached(["sh", "-c", "printf '%s' '" + safeMd + "' > " + exportPath]);
        }
    }

    onTriggerChanged: {
        if (!pluginService)
            return;
        pluginService.savePluginData(root.pluginName, "trigger", trigger);
        itemsChanged();
    }

    onExportPathChanged: {
        if (!pluginService)
            return;
        pluginService.savePluginData(root.pluginName, "exportPath", exportPath);
    }

    onLanguageChanged: {
        if (!pluginService)
            return;
        pluginService.savePluginData(root.pluginName, "language", language);
        itemsChanged();
    }
}
