import QtQuick
import Quickshell
import qs.Services
import "FolderRouter.js" as Router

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
    property var folders: []

    property string notice: ""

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
            "generalFolder": "General",
            "inFolder": "Folder: ",
            "unknownSuffix": "Unknown folder \"%1\", saved in \"%2\"",
            "ambiguousSuffix": "\"%1\" matches more than one folder (%2), saved in \"%3\"",
            "folderTaskOne": "1 task",
            "folderTaskMany": "%1 tasks",
            "noticeHint": "Write the task name again with a known folder suffix",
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
            "generalFolder": "عام",
            "inFolder": "الفولدر: ",
            "unknownSuffix": "لاحقة غير معروفة \"%1\"، اتحفظت في \"%2\"",
            "ambiguousSuffix": "\"%1\" بتطابق أكتر من فولدر (%2)، اتحفظت في \"%3\"",
            "folderTaskOne": "مهمة واحدة",
            "folderTaskMany": "%1 مهمة",
            "noticeHint": "اكتب اسم المهمة تاني بلاحقة معروفة",
            "mdCurrent": "# المهام الحالية\n\n",
            "mdCompleted": "\n# المهام المكتملة\n"
        }
    }

    function t(key) {
        let lang = i18n[root.language] ? root.language : "en";
        return i18n[lang][key] || key;
    }

    function fmt(template, values) {
        return template.replace(/%([0-9]+)/g, function (match, index) {
            let value = values[index - 1];
            return value === undefined ? match : String(value);
        });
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
        folders = Router.foldersFrom(pluginService.loadPluginData(root.pluginName, "folders", []));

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

    function folderName(folderId) {
        for (let i = 0; i < folders.length; i++) {
            if (folders[i].id === folderId)
                return folders[i].name;
        }
        return root.t("generalFolder");
    }

    function folderOf(task) {
        let id = task && task.folder ? task.folder : Router.GENERAL_ID;
        for (let i = 0; i < folders.length; i++) {
            if (folders[i].id === id)
                return id;
        }
        return Router.GENERAL_ID;
    }

    function routeComment(routed) {
        let target = root.folderName(routed.folderId);
        if (routed.status === "unknown")
            return root.fmt(root.t("unknownSuffix"), [routed.suffix, target]);
        if (routed.status === "ambiguous")
            return root.fmt(root.t("ambiguousSuffix"), [routed.suffix, routed.candidates.join(" / "), target]);
        return root.t("inFolder") + target;
    }

    function matchesQuery(task, folderName, query) {
        if (query === "")
            return true;
        let q = Router.normalize(query);
        return Router.normalize(task.text).indexOf(q) !== -1 || Router.normalize(folderName).indexOf(q) !== -1;
    }

    function folderCountLabel(count) {
        return count === 1 ? root.t("folderTaskOne") : root.fmt(root.t("folderTaskMany"), [count]);
    }

    function getItems(query) {
        query = query.trim();
        const items = [];
        const isCommand = query === root.clearDone || query === root.clearAll || query === root.exportTasks;
        let routed = null;

        if (query !== "" && !isCommand) {
            routed = Router.route(query, root.folders);
            items.push({
                name: root.t("addTask") + routed.text,
                icon: routed.status === "match" ? "material:create_new_folder" : "material:add_task",
                comment: root.routeComment(routed),
                action: "add:" + JSON.stringify(routed),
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

        if (root.notice !== "" && query === "") {
            items.push({
                name: root.notice,
                icon: "material:warning",
                comment: root.t("noticeHint"),
                action: "noop",
                categories: ["Todo"],
                _preScored: 95000
            });
        }

        const matched = routed !== null && routed.status === "match";
        const searchText = matched ? routed.text : (isCommand ? "" : query);
        const folderFilter = matched ? routed.folderId : "";

        let score = 90000;
        for (let f = 0; f < root.folders.length; f++) {
            let folder = root.folders[f];
            if (folderFilter !== "" && folder.id !== folderFilter)
                continue;
            let pending = [];
            for (let i = 0; i < root.tasksList.length; i++) {
                let task = root.tasksList[i];
                if (task.done || root.folderOf(task) !== folder.id || !root.matchesQuery(task, folder.name, searchText))
                    continue;
                pending.push(task);
            }
            if (pending.length === 0)
                continue;

            items.push({
                name: folder.name,
                icon: "material:folder",
                comment: root.folderCountLabel(pending.length),
                action: "noop",
                categories: ["Todo"],
                _preScored: score--
            });

            for (let p = 0; p < pending.length; p++) {
                items.push({
                    name: pending[p].text,
                    icon: "material:radio_button_unchecked",
                    comment: root.t("pressComplete"),
                    action: "toggle:" + pending[p].id,
                    categories: ["Todo"],
                    _preScored: score--
                });
            }
        }

        let completed = root.tasksList.filter(function (t) {
            return t.done;
        });

        completed.sort(function (a, b) {
            let dA = a.completionDate || "0000-00-00";
            let dB = b.completionDate || "0000-00-00";
            return dB.localeCompare(dA);
        });

        let compScore = 80000;
        for (let i = 0; i < completed.length; i++) {
            let task = completed[i];
            let folderLabel = root.folderName(root.folderOf(task));
            if (folderFilter !== "" && root.folderOf(task) !== folderFilter)
                continue;
            if (!root.matchesQuery(task, folderLabel, searchText))
                continue;

            items.push({
                name: task.text,
                icon: "material:check_circle",
                comment: folderLabel + " · " + root.t("pressRestore"),
                action: "toggle:" + task.id,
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
            let routed = {
                text: payload,
                folderId: Router.GENERAL_ID,
                status: "none",
                suffix: "",
                candidates: []
            };
            try {
                let parsed = JSON.parse(payload);
                if (parsed && typeof parsed.text === "string")
                    routed = parsed;
            } catch (e) {}

            tasksList.push({
                id: Date.now().toString(),
                text: routed.text,
                folder: root.folderOf({ folder: routed.folderId }),
                done: false,
                completionDate: null
            });
            root.notice = routed.status === "unknown" || routed.status === "ambiguous" ? root.routeComment(routed) : "";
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
            root.notice = "";
            saveTasks();
        } else if (actionType === "exportData") {
            let md = "";
            let uncompleted = tasksList.filter(function (t) {
                return !t.done;
            });

            if (uncompleted.length > 0) {
                md += root.t("mdCurrent");
                for (let f = 0; f < root.folders.length; f++) {
                    let folder = root.folders[f];
                    let inFolder = uncompleted.filter(function (t) {
                        return root.folderOf(t) === folder.id;
                    });
                    if (inFolder.length === 0)
                        continue;
                    md += "## " + folder.name + "\n";
                    for (let i = 0; i < inFolder.length; i++) {
                        md += "- [ ] " + inFolder[i].text + "\n";
                    }
                    md += "\n";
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
