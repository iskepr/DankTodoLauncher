import QtQuick
import Quickshell
import "FolderRouter.js" as Router
import "VaultStore.js" as Store

QtObject {
    id: root

    property var pluginService: null
    property string trigger: "^"
    property string pluginName: "todoLauncher"

    property string exportPath: "~/Downloads/tasks.md"

    property string language: "en"

    // إعدادات الڤولت: مسار مجلد الڤولت، ومجلد المهام جوّاه
    property string vaultPath: ""
    property string vaultSubfolder: "Tasks"
    property bool vaultMode: false
    property bool vaultReady: false
    property var vaultContents: ({})
    property var vaultErrors: ({})
    property var pendingWrite: null
    property double lastRead: 0
    // كل قراءة بتاخد رقم، ونتيجة القراءة القديمة مش بتكتب فوق الأحدث
    property int readToken: 0
    // أي كتابة بتبطل أي قراءة بدأت قبلها
    property int writeSeq: 0

    property string clearDone: language === "en" ? "clear" : "مسح"
    property string clearAll: language === "en" ? "clear all" : "مسح الكل"
    property string exportTasks: language === "en" ? "export" : "تصدير"

    property var tasksList: []
    property var folders: []

    property string notice: ""
    property string vaultError: ""

    signal itemsChanged

    property Vault vault: Vault {
        id: vault
    }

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
            "writeFailed": "Could not write: ",
            "readFailed": "Could not read the file",
            "staleTask": "The file changed, the list was reloaded",
            "vaultErrorHint": "Check the vault path in the plugin settings",
            "blockedWrite": "File is not readable, nothing was written: ",
            "vaultMissing": "Vault folder does not exist, check the path in the settings",
            "vaultNotWritable": "Vault folder is not writable, check the path in the settings",
            "vaultNotReady": "The vault is still being read, nothing was written. Try again",
            "outsideVault": "File path is outside the vault",
            "writeDropped": "The vault did not answer, the task was not saved",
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
            "writeFailed": "مقدرتش أكتب: ",
            "readFailed": "مقدرتش أقرا الملف",
            "staleTask": "الملف اتغيّر، القائمة اتحدثت",
            "vaultErrorHint": "راجع مسار الڤولت في إعدادات البلجن",
            "blockedWrite": "الملف مش مقروء، مفيش حاجة اتكتبت: ",
            "vaultMissing": "مجلد الڤولت مش موجود، راجع المسار في الإعدادات",
            "vaultNotWritable": "مجلد الڤولت مش قابل للكتابة، راجع المسار في الإعدادات",
            "vaultNotReady": "الملف لسه بيتقرا، مفيش حاجة اتكتبت. جرّب تاني",
            "outsideVault": "مسار الملف برّه الڤولت",
            "writeDropped": "القراءة مخلصتش، المهمة ماحفظتش",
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
        vaultPath = pluginService.loadPluginData(root.pluginName, "vaultPath", "");
        vaultSubfolder = pluginService.loadPluginData(root.pluginName, "vaultSubfolder", "Tasks");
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

        refreshVault();
    }

    function saveTasks() {
        if (pluginService) {
            pluginService.savePluginData(root.pluginName, "tasksData", JSON.stringify(tasksList));
        }
        root.itemsChanged();
    }

    // ---------- الڤولت ----------

    function folderById(folderId) {
        for (let i = 0; i < folders.length; i++) {
            if (folders[i].id === folderId)
                return folders[i];
        }
        return {
            id: Router.GENERAL_ID,
            name: root.t("generalFolder"),
            aliases: [],
            path: ""
        };
    }

    function syncVaultSettings() {
        vault.vaultPath = root.vaultPath;
        vault.subfolder = root.vaultSubfolder;
        vault.folders = root.folders;
    }

    function rebuildFromVault() {
        let list = [];
        for (let i = 0; i < root.folders.length; i++) {
            let id = root.folders[i].id;
            if (root.vaultContents[id] === undefined)
                continue;
            list = list.concat(Store.parse(root.vaultContents[id], id));
        }
        tasksList = list;
        root.itemsChanged();
    }

    // حالة الكتابة: مفيش كتابة قبل قراءة ناجحة
    function vaultState() {
        return {
            ready: root.vaultReady,
            errors: root.vaultErrors,
            contents: root.vaultContents
        };
    }

    function firstVaultError() {
        for (let id in root.vaultErrors)
            return root.vaultErrors[id];
        return "";
    }

    // بنقرا كل ملفات الفولدرات مرة واحدة، والكتابة مقفولة لحد ما تنجح
    function refreshVault() {
        syncVaultSettings();
        root.lastRead = Date.now();
        if (String(root.vaultPath || "").trim() === "") {
            let hadError = root.vaultError !== "";
            root.vaultMode = false;
            root.vaultReady = false;
            root.vaultContents = ({});
            root.vaultErrors = ({});
            root.vaultError = "";
            if (hadError)
                root.itemsChanged();
            return;
        }
        root.vaultMode = true;
        root.vaultReady = false;

        root.readToken = root.readToken + 1;
        let token = root.readToken;
        let seq = root.writeSeq;

        vault.checkDir(root.vaultPath, function (code) {
            if (token !== root.readToken)
                return;
            if (code !== 0) {
                root.vaultContents = ({});
                root.vaultErrors = ({});
                root.vaultError = root.t(code === 3 ? "vaultMissing" : "vaultNotWritable");
                root.rebuildFromVault();
                return;
            }
            readFolders(token, seq);
        });
    }

    function readFolders(token, seq) {
        let list = [];
        for (let i = 0; i < root.folders.length; i++)
            list.push({
                id: root.folders[i].id,
                path: vault.pathFor(root.folders[i])
            });

        vault.readAll(list, function (map, code) {
            if (token !== root.readToken)
                return;
            if (code !== 0 || !map) {
                // القراءة نفسها فشلت: بنسيب اللي في الذاكرة زي ما هو
                root.vaultReady = false;
                root.vaultError = root.t("readFailed");
                root.itemsChanged();
                return;
            }
            if (seq !== root.writeSeq) {
                // اتكتب في الڤولت والقراءة دي بدأت قبل الكتابة، فبنقرا تاني
                root.refreshVault();
                return;
            }
            let contents = ({});
            let errors = ({});
            for (let i = 0; i < list.length; i++) {
                let rec = map[list[i].path];
                if (!vault.canCreatePath(list[i].path)) {
                    errors[list[i].id] = root.t("outsideVault") + " · " + root.folderById(list[i].id).name;
                    continue;
                }
                if (!rec || rec.status === "unreadable") {
                    // مش بنكتب فوق ملف مش مقروء، عشان مفيش مهمة تضيع
                    errors[list[i].id] = root.t("readFailed") + " · " + root.folderById(list[i].id).name;
                    continue;
                }
                contents[list[i].id] = rec.text;
            }
            root.vaultContents = contents;
            root.vaultErrors = errors;
            root.vaultReady = true;
            root.vaultError = root.firstVaultError();
            root.rebuildFromVault();
            root.flushPendingWrite();
        });
    }

    function flushPendingWrite() {
        let pending = root.pendingWrite;
        if (!pending)
            return;
        root.pendingWrite = null;
        if (Date.now() - pending.at > 15000) {
            root.vaultError = root.t("writeDropped");
            root.itemsChanged();
            return;
        }
        root.vaultWrite(pending.folder, pending.change);
    }

    // change(text) بترجع النص الجديد، أو null لو المهمة اتغيّرت من برّه
    function vaultWrite(folderId, change) {
        let folder = root.folderById(folderId);
        let gate = Store.writeGate(root.vaultState(), folderId);
        if (gate === "notReady") {
            // لسه بنقرا: بنستنى القراءة وننفّذ نفس التغيير بعدها
            if (root.pendingWrite === null)
                root.pendingWrite = {
                    folder: folderId,
                    change: change,
                    at: Date.now()
                };
            root.refreshVault();
            return;
        }
        if (gate !== "") {
            root.vaultError = gate === "unreadable" ? root.t("blockedWrite") + folder.name : root.t("vaultNotReady");
            root.itemsChanged();
            return;
        }

        let previous = root.vaultContents[folderId];
        let content = change(previous);
        if (content === null || content === undefined) {
            root.vaultError = root.t("staleTask");
            root.refreshVault();
            return;
        }

        root.writeSeq = root.writeSeq + 1;
        root.vaultContents[folderId] = content;
        root.rebuildFromVault();

        let path = vault.pathFor(folder);
        vault.write(path, content, vault.canCreate(folder), function (code, out, err) {
            if (code !== 0) {
                // نرجّع اللي كان في الذاكرة، عشان الشاشة متبقاش بتقول اتكتب وهو مكتوبش
                root.vaultContents[folderId] = previous;
                root.rebuildFromVault();
                root.vaultError = root.t("writeFailed") + (String(err || "").trim() || code);
                root.itemsChanged();
                return;
            }
            root.vaultError = root.firstVaultError();
            vault.readAll([{
                id: folderId,
                path: path
            }], function (map, rcode) {
                if (rcode !== 0 || !map)
                    return;
                let rec = map[path];
                if (!rec || rec.status !== "ok")
                    return;
                // الملف هو الحقيقة بعد الكتابة
                root.vaultContents[folderId] = rec.text;
                root.rebuildFromVault();
            });
        });
    }

    function clearVault(onlyDone) {
        for (let i = 0; i < root.folders.length; i++) {
            let id = root.folders[i].id;
            let content = root.vaultContents[id];
            if (content === undefined)
                continue;
            let tasks = Store.parse(content, id);
            let drop = [];
            for (let j = 0; j < tasks.length; j++) {
                if (!onlyDone || tasks[j].done)
                    drop.push(tasks[j].index);
            }
            if (drop.length === 0)
                continue;
            root.vaultWrite(id, function (text) {
                return Store.removeIndexes(text, drop);
            });
        }
    }

    // ---------- العرض ----------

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

    function taskById(id) {
        for (let i = 0; i < tasksList.length; i++) {
            if (tasksList[i].id === id)
                return tasksList[i];
        }
        return null;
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
        if (root.vaultMode && Date.now() - root.lastRead > 1500)
            root.refreshVault();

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

        if (root.vaultError !== "" && query === "") {
            items.push({
                name: root.vaultError,
                icon: "material:error",
                comment: root.t("vaultErrorHint"),
                action: "noop",
                categories: ["Todo"],
                _preScored: 94000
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

            let taskText = String(routed.text || "").trim();
            if (taskText === "")
                return;
            let target = root.folderOf({ folder: routed.folderId });
            root.notice = routed.status === "unknown" || routed.status === "ambiguous" ? root.routeComment(routed) : "";

            if (root.vaultMode) {
                root.vaultWrite(target, function (text) {
                    return Store.appendTask(text === undefined ? "" : text, taskText, false);
                });
                return;
            }

            tasksList.push({
                id: Date.now().toString(),
                text: taskText,
                folder: target,
                done: false,
                completionDate: null
            });
            saveTasks();
        } else if (actionType === "toggle") {
            if (root.vaultMode) {
                let task = root.taskById(payload);
                if (!task) {
                    root.vaultError = root.t("staleTask");
                    root.refreshVault();
                    return;
                }
                let at = task.index;
                let expected = task.text;
                root.vaultWrite(task.folder, function (content) {
                    return Store.toggleAt(content === undefined ? "" : content, at, expected, Store.today());
                });
                return;
            }

            for (let i = 0; i < tasksList.length; i++) {
                if (tasksList[i].id === payload) {
                    let isDone = !tasksList[i].done;
                    tasksList[i].done = isDone;

                    if (isDone) {
                        tasksList[i].completionDate = Store.today();
                    } else {
                        tasksList[i].completionDate = null;
                    }
                    break;
                }
            }
            saveTasks();
        } else if (actionType === "clearDone") {
            if (root.vaultMode) {
                root.clearVault(true);
                return;
            }
            tasksList = tasksList.filter(function (t) {
                return !t.done;
            });
            saveTasks();
        } else if (actionType === "clearAll") {
            if (root.vaultMode) {
                root.clearVault(false);
                root.notice = "";
                return;
            }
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
