import QtQuick
import qs.Common
import qs.Widgets
import qs.DCommon.Widgets
import qs.Modules.Plugins
import "FolderRouter.js" as Router
import "VaultStore.js" as Store

PluginSettings {
    id: root
    pluginId: "todoLauncher"

    property var folders: []
    property var fileStatus: ({})
    property string vaultStatus: ""
    property var oldTasks: []
    property string importStatus: ""

    property Vault vault: Vault {
        id: vault
    }

    Component.onCompleted: {
        loadFolders();
        loadOldTasks();
        revalidate();
    }

    onPluginServiceChanged: {
        loadFolders();
        loadOldTasks();
        revalidate();
    }

    function loadFolders() {
        folders = Router.foldersFrom(root.loadValue("folders", []));
    }

    function saveFolders() {
        root.saveValue("folders", folders);
        revalidate();
    }

    function loadOldTasks() {
        try {
            let parsed = JSON.parse(root.loadValue("tasksData", "[]") || "[]");
            oldTasks = Array.isArray(parsed) ? parsed : [];
        } catch (e) {
            oldTasks = [];
        }
    }

    function addFromField() {
        root.addFolder(newFolderField.text);
        newFolderField.text = "";
    }

    function addFolder(name) {
        name = (name || "").trim();
        if (name === "")
            return;
        let list = folders.slice();
        list.push({
            id: "f" + Date.now(),
            name: name,
            aliases: [],
            path: ""
        });
        folders = list;
        saveFolders();
    }

    function renameFolder(index, name) {
        name = (name || "").trim();
        if (name === "" || !folders[index] || folders[index].name === name)
            return;
        let list = folders.slice();
        list[index] = {
            id: list[index].id,
            name: name,
            aliases: list[index].aliases || [],
            path: list[index].path || ""
        };
        folders = list;
        saveFolders();
    }

    function setAliases(index, text) {
        if (!folders[index])
            return;
        let aliases = [];
        let parts = (text || "").split(",");
        for (let i = 0; i < parts.length; i++) {
            let value = parts[i].trim();
            if (value !== "")
                aliases.push(value);
        }
        let list = folders.slice();
        list[index] = {
            id: list[index].id,
            name: list[index].name,
            aliases: aliases,
            path: list[index].path || ""
        };
        folders = list;
        saveFolders();
    }

    function setFolderPath(index, text) {
        if (!folders[index])
            return;
        let value = (text || "").trim();
        if ((folders[index].path || "") === value)
            return;
        let list = folders.slice();
        list[index] = {
            id: list[index].id,
            name: list[index].name,
            aliases: list[index].aliases || [],
            path: value
        };
        folders = list;
        saveFolders();
    }

    function removeFolder(index) {
        if (!folders[index] || folders[index].id === Router.GENERAL_ID)
            return;
        let list = folders.slice();
        list.splice(index, 1);
        folders = list;
        saveFolders();
    }

    // ---------- التحقق من المسارات ----------

    function vaultPath() {
        return String(vaultPathSetting.value || "").trim();
    }

    function subfolder() {
        return String(subfolderSetting.value || "").trim();
    }

    function syncVault() {
        vault.vaultPath = root.vaultPath();
        vault.subfolder = root.subfolder();
        vault.folders = root.folders;
    }

    function pathOf(folder) {
        return vault.pathFor(folder);
    }

    function folderById(id) {
        for (let i = 0; i < root.folders.length; i++) {
            if (root.folders[i].id === id)
                return root.folders[i];
        }
        return {
            id: Router.GENERAL_ID,
            name: Router.GENERAL_NAME,
            aliases: [],
            path: ""
        };
    }

    function revalidate() {
        if (root.vaultPath() === "") {
            fileStatus = ({});
            vaultStatus = "";
            return;
        }
        syncVault();
        let paths = [];
        let ids = [];
        for (let i = 0; i < root.folders.length; i++) {
            ids.push(root.folders[i].id);
            paths.push(root.pathOf(root.folders[i]));
        }
        vault.checkDir(root.vaultPath(), function (code) {
            root.vaultStatus = code === 0 ? "ok" : (code === 3 ? "nodir" : "ro");
        });
        vault.check(paths, function (map) {
            let status = ({});
            for (let i = 0; i < root.folders.length; i++)
                status[ids[i]] = map[paths[i]] || "";
            root.fileStatus = status;
        });
    }

    function statusLabel(id) {
        let st = fileStatus[id];
        if (st === undefined || st === "")
            return "";
        if (st === "ok")
            return "✓ الملف موجود وقابل للقراءة والكتابة";
        if (st === "new")
            return "• الملف لسه مش موجود، هيتعمل أول ما تضيف مهمة";
        if (st === "ro")
            return "✕ الملف مش قابل للكتابة";
        if (st === "dirro")
            return "✕ المجلد مش قابل للكتابة";
        if (st === "nodir")
            return "✕ المجلد مش موجود";
        return "✕ " + st;
    }

    function statusColor(id) {
        let st = fileStatus[id];
        if (st === "ok")
            return Theme.primary;
        if (st === "new")
            return Theme.surfaceVariantText;
        if (st === undefined || st === "")
            return Theme.surfaceVariantText;
        return Theme.error;
    }

    function vaultStatusLabel() {
        if (root.vaultPath() === "")
            return "البلجن هيشتغل على التخزين المحلي لحد ما تحدد مسار الڤولت";
        if (vaultStatus === "ok")
            return "✓ مجلد الڤولت موجود وقابل للكتابة";
        if (vaultStatus === "ro" || vaultStatus === "dirro")
            return "✕ مجلد الڤولت مش قابل للكتابة";
        if (vaultStatus === "nodir")
            return "✕ مجلد الڤولت مش موجود";
        return "";
    }

    function vaultStatusColor() {
        if (root.vaultPath() === "")
            return Theme.surfaceVariantText;
        return vaultStatus === "ok" ? Theme.primary : Theme.error;
    }

    // ---------- استيراد المهام القديمة مرة واحدة ----------

    function folderOfOld(task) {
        let id = task && task.folder ? task.folder : Router.GENERAL_ID;
        for (let i = 0; i < root.folders.length; i++) {
            if (root.folders[i].id === id)
                return id;
        }
        return Router.GENERAL_ID;
    }

    function importOld() {
        if (root.vaultPath() === "") {
            importStatus = "حدد مسار الڤولت الأول";
            return;
        }
        if (root.oldTasks.length === 0)
            return;
        syncVault();

        let groups = ({});
        for (let i = 0; i < root.oldTasks.length; i++) {
            let id = root.folderOfOld(root.oldTasks[i]);
            if (!groups[id])
                groups[id] = [];
            groups[id].push(root.oldTasks[i]);
        }

        let ids = [];
        let list = [];
        for (let id in groups) {
            ids.push(id);
            list.push({
                id: id,
                path: root.pathOf(root.folderById(id))
            });
        }

        importStatus = "جاري الاستيراد...";
        vault.readAll(list, function (map) {
            let writes = [];
            for (let i = 0; i < ids.length; i++) {
                let rec = map[list[i].path];
                if (!rec || rec.status === "unreadable") {
                    importStatus = "مقدرتش أقرا " + list[i].path + "، مفيش حاجة اتغيرت";
                    return;
                }
                let merged = Store.mergeText(rec.text, groups[ids[i]]);
                if (merged !== rec.text)
                    writes.push({
                        id: ids[i],
                        path: list[i].path,
                        content: merged
                    });
            }

            let at = 0;
            function step() {
                if (at >= writes.length) {
                    verify();
                    return;
                }
                let w = writes[at++];
                vault.write(w.path, w.content, vault.canCreate(root.folderById(w.id)), function (code, out, err) {
                    if (code !== 0) {
                        importStatus = "الكتابة فشلت في " + w.path + ": " + (String(err || "").trim() || code) + " — المهام القديمة زي ما هي";
                        return;
                    }
                    step();
                });
            }

            function verify() {
                vault.readAll(list, function (after) {
                    let missing = [];
                    for (let i = 0; i < ids.length; i++) {
                        let rec = after[list[i].path];
                        let text = rec && rec.status === "ok" ? rec.text : "";
                        missing = missing.concat(Store.missingTexts(text, groups[ids[i]]));
                    }
                    if (missing.length > 0) {
                        importStatus = "لسه فيه " + missing.length + " مهمة مش متأكد إنها اتكتبت (مثال: " + missing[0] + ") — المهام القديمة زي ما هي";
                        return;
                    }
                    root.saveValue("tasksData", "[]");
                    importStatus = "تم استيراد " + root.oldTasks.length + " مهمة للڤولت، والتخزين القديم اتفضى";
                    root.oldTasks = [];
                });
            }

            step();
        });
    }

    StyledText {
        width: parent.width
        text: "!!! Reload the plugin after modifying settings !!!"
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    Rectangle {
        width: parent.width
        height: 1
        color: Theme.outline
        opacity: 0.3
    }

    StringSetting {
        id: triggerSetting
        settingKey: "trigger"
        label: "Trigger Prefix"
        description: "Type this prefix to access your to-do list (e.g., ^)"
        placeholder: "^"
        defaultValue: "^"
    }

    SelectionSetting {
        id: language
        settingKey: "language"
        label: "Language (اللغة)"
        description: "The language you type in the launcher"
        defaultValue: "en"
        options: [
            {
                label: "Arabic",
                value: "ar"
            },
            {
                label: "English",
                value: "en"
            },
        ]
    }

    Rectangle {
        width: parent.width
        height: 1
        color: Theme.outline
        opacity: 0.3
    }

    StyledText {
        width: parent.width
        text: "Obsidian vault (الڤولت)"
        font.pixelSize: Theme.fontSizeMedium
        font.weight: Theme.fontWeightMedium
        color: Theme.surfaceText
    }

    StyledText {
        width: parent.width
        text: "المهام بتتقرا وتتكتب في ملفات ماركداون جوّه الڤولت، فأوبسيديان يشوفها كتاسكات. سيب المسار فاضي لو عايز البلجن يشتغل على التخزين المحلي زي الأول."
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    StringSetting {
        id: vaultPathSetting
        settingKey: "vaultPath"
        label: "Vault path (مسار الڤولت)"
        description: "مسار مطلق لمجلد الڤولت، مثال: /home/user/Obsidian/MyVault"
        placeholder: "/home/user/Obsidian/MyVault"
        defaultValue: ""
        onValueChanged: root.revalidate()
    }

    StringSetting {
        id: subfolderSetting
        settingKey: "vaultSubfolder"
        label: "Tasks subfolder (مجلد المهام)"
        description: "مجلد جوّه الڤولت لملفات المهام. فاضي = جذر الڤولت. افتراضي: Tasks"
        placeholder: "Tasks"
        defaultValue: "Tasks"
        onValueChanged: root.revalidate()
    }

    StyledText {
        width: parent.width
        text: root.vaultStatusLabel()
        visible: text !== ""
        font.pixelSize: Theme.fontSizeSmall
        color: root.vaultStatusColor()
        wrapMode: Text.WordWrap
    }

    Rectangle {
        width: parent.width
        height: 1
        color: Theme.outline
        opacity: 0.3
    }

    StyledText {
        width: parent.width
        text: "Folders (الفولدرات)"
        font.pixelSize: Theme.fontSizeMedium
        font.weight: Theme.fontWeightMedium
        color: Theme.surfaceText
    }

    StyledText {
        width: parent.width
        text: "اسم المهمة آخره بيحدد الفولدر: \"صلي - حضور\" بيروح فولدر حضور، \"صلي - ح\" بيروح الفولدر اللي بيبدأ بحرف الحاء، ومن غير لاحقة بيروح عام. الرموز اختيارية وبتتكتب مفصولة بفاصلة. مسار الملف اختياري: فاضي = اسم الفولدر + .md جوّه مجلد المهام، ونسبي بيتحسب من الڤولت."
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    Column {
        id: folderRows
        width: parent.width
        spacing: Theme.spacingM

        Repeater {
            model: root.folders

            Column {
                id: folderRow
                required property var modelData
                required property int index

                width: folderRows.width
                spacing: Theme.spacingXS

                Row {
                    width: parent.width
                    spacing: Theme.spacingS

                    DTextField {
                        width: parent.width - 32
                        text: modelData.name
                        placeholderText: "Folder name"
                        onEditingFinished: {
                            let typed = text.trim();
                            if (typed === "" || typed === root.folders[index].name)
                                text = root.folders[index].name;
                            else
                                root.renameFolder(index, typed);
                        }
                    }

                    Rectangle {
                        width: 24
                        height: 24
                        visible: modelData.id !== "general"
                        color: "transparent"
                        radius: 4
                        border.width: activeFocus ? 1 : 0
                        border.color: Theme.primary
                        activeFocusOnTab: true
                        Accessible.role: Accessible.Button
                        Accessible.name: "Delete folder"
                        Keys.onReturnPressed: root.removeFolder(index)
                        Keys.onSpacePressed: root.removeFolder(index)

                        StyledText {
                            anchors.centerIn: parent
                            text: "✕"
                            font.pixelSize: Theme.fontSizeMedium
                            color: Theme.error
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.removeFolder(index)
                        }
                    }
                }

                DTextField {
                    width: parent.width
                    text: (modelData.aliases || []).join(", ")
                    placeholderText: "Symbols (optional), comma separated"
                    onEditingFinished: root.setAliases(index, text)
                }

                DTextField {
                    width: parent.width
                    text: modelData.path || ""
                    placeholderText: "مسار الملف (اختياري) — مثال: Tasks/حضور.md"
                    onEditingFinished: root.setFolderPath(index, text)
                }

                StyledText {
                    width: parent.width
                    text: root.statusLabel(modelData.id)
                    visible: text !== ""
                    font.pixelSize: Theme.fontSizeSmall
                    color: root.statusColor(modelData.id)
                    wrapMode: Text.WordWrap
                }

                StyledText {
                    width: parent.width
                    visible: root.vaultPath() !== ""
                    text: root.pathOf(modelData)
                    horizontalAlignment: Text.AlignLeft
                    elide: Text.ElideMiddle
                    font.pixelSize: Theme.fontSizeSmall - 1
                    color: Theme.surfaceVariantText
                }
            }
        }
    }

    Row {
        width: parent.width
        spacing: Theme.spacingS

        DTextField {
            id: newFolderField
            width: parent.width - 96
            placeholderText: "New folder name"
        }

        Rectangle {
            width: 88
            height: 32
            color: "transparent"
            radius: 4
            border.width: activeFocus ? 1 : 0
            border.color: Theme.primary
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: "Add folder"
            Keys.onReturnPressed: root.addFromField()
            Keys.onSpacePressed: root.addFromField()

            StyledText {
                anchors.centerIn: parent
                text: "Add folder +"
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceText
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.addFromField()
            }
        }
    }

    Rectangle {
        width: parent.width
        height: 1
        visible: root.oldTasks.length > 0 || root.importStatus !== ""
        color: Theme.outline
        opacity: 0.3
    }

    StyledText {
        width: parent.width
        text: "مهام قديمة في التخزين المحلي: " + root.oldTasks.length
        visible: root.oldTasks.length > 0
        font.pixelSize: Theme.fontSizeMedium
        font.weight: Theme.fontWeightMedium
        color: Theme.surfaceText
    }

    StyledText {
        width: parent.width
        text: "دول متسجلين قبل الڤولت. الاستيراد بيضيفهم لملفات الفولدرات ومبيمسحش القديم غير لما يتأكد إن الكتابة نجحت."
        visible: root.oldTasks.length > 0
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    Rectangle {
        width: 160
        height: 34
        visible: root.oldTasks.length > 0
        color: Theme.surfaceContainerHigh
        radius: 8
        border.width: 1
        border.color: Theme.primary
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: "Import old tasks to the vault"
        Keys.onReturnPressed: root.importOld()
        Keys.onSpacePressed: root.importOld()

        StyledText {
            anchors.centerIn: parent
            text: "استيراد للڤولت"
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceText
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.importOld()
        }
    }

    StyledText {
        width: parent.width
        text: root.importStatus
        visible: root.importStatus !== ""
        font.pixelSize: Theme.fontSizeSmall
        color: root.importStatus.indexOf("تم") === 0 ? Theme.primary : Theme.error
        wrapMode: Text.WordWrap
    }
}
