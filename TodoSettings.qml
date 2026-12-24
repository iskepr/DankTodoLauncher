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
    property string folderStatus: ""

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
        if (root.addFolder(newFolderField.text))
            newFolderField.text = "";
    }

    // اسمين متكررين = نفس مسار الملف الافتراضي = مهام فولدر بتكتب فوق التاني
    function nameTaken(name, skipIndex) {
        let wanted = String(name || "").trim().toLowerCase();
        for (let i = 0; i < root.folders.length; i++) {
            if (i === skipIndex)
                continue;
            if (String(root.folders[i].name || "").trim().toLowerCase() === wanted)
                return root.folders[i].name;
        }
        return "";
    }

    function pathClash(candidate, skipIndex) {
        for (let i = 0; i < root.folders.length; i++) {
            if (i === skipIndex)
                continue;
            if (Store.normalize(root.pathOf(root.folders[i])) === Store.normalize(candidate))
                return root.folders[i].name;
        }
        return "";
    }

    function addFolder(name) {
        name = (name || "").trim();
        if (name === "")
            return false;
        if (root.nameTaken(name, -1) !== "") {
            folderStatus = "فيه فولدر بنفس الاسم بالفعل";
            return false;
        }
        syncVault();
        let folder = {
            id: "f" + Date.now(),
            name: name,
            aliases: [],
            path: ""
        };
        let clash = root.pathClash(root.pathOf(folder), -1);
        if (clash !== "") {
            folderStatus = "مسار الملف بتاعه مستخدم في فولدر \"" + clash + "\"";
            return false;
        }
        let list = folders.slice();
        list.push(folder);
        folders = list;
        folderStatus = "";
        saveFolders();
        return true;
    }

    // اسم الفولدر هو اسم الملف، فبننقل الملف الأول وبعدها بنحفظ الاسم
    function renameFolder(index, name, done) {
        name = (name || "").trim();
        if (!folders[index] || name === "" || folders[index].name === name) {
            if (done)
                done(false, "");
            return;
        }
        if (root.nameTaken(name, index) !== "") {
            folderStatus = "فيه فولدر بنفس الاسم بالفعل";
            if (done)
                done(false, folderStatus);
            return;
        }
        let old = folders[index];
        let next = {
            id: old.id,
            name: name,
            aliases: old.aliases || [],
            path: old.path || ""
        };
        let apply = function () {
            let list = folders.slice();
            for (let i = 0; i < list.length; i++) {
                if (list[i].id === old.id)
                    list[i] = next;
            }
            folders = list;
            folderStatus = "";
            saveFolders();
            if (done)
                done(true, "");
        };
        syncVault();
        let from = root.pathOf(old);
        let to = root.pathOf(next);
        if (root.vaultPath() === "" || Store.normalize(from) === Store.normalize(to)) {
            apply();
            return;
        }
        let clash = root.pathClash(to, index);
        if (clash !== "") {
            folderStatus = "مسار الملف الجديد مستخدم في فولدر \"" + clash + "\"";
            if (done)
                done(false, folderStatus);
            return;
        }
        vault.rename(from, to, function (code) {
            if (code !== 0) {
                folderStatus = code === 6 ? "فيه ملف بنفس الاسم في الڤولت، الاسم ماتغيّرش" : (code === 4 ? "مكان ملف الفولدر فيه مجلد مش ملف، الاسم ماتغيّرش" : "نقل الملف فشل، الاسم ماتغيّرش");
                if (done)
                    done(false, folderStatus);
                return;
            }
            apply();
        });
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
        syncVault();
        let candidate = {
            id: folders[index].id,
            name: folders[index].name,
            aliases: folders[index].aliases || [],
            path: value
        };
        let clash = root.pathClash(root.pathOf(candidate), index);
        if (clash !== "") {
            // نفس المسار لفولدرين = كتابة فوق بعض، فبنرفض ونرجّع الحقل
            folderStatus = "المسار ده مستخدم في فولدر \"" + clash + "\"، ماتحفظش";
            folders = folders.slice();
            return;
        }
        let list = folders.slice();
        list[index] = candidate;
        folders = list;
        folderStatus = "";
        saveFolders();
    }

    // شيل الفولدر: مهامه بتتنقل لملف الفولدر الافتراضي والملف القديم بيتأرشف
    function removeFolder(index) {
        if (!folders[index] || folders[index].id === Router.GENERAL_ID)
            return;
        let folder = folders[index];
        let drop = function () {
            let list = folders.slice();
            for (let i = 0; i < list.length; i++) {
                if (list[i].id === folder.id) {
                    list.splice(i, 1);
                    break;
                }
            }
            folders = list;
            saveFolders();
        };
        syncVault();
        if (root.vaultPath() === "") {
            drop();
            return;
        }
        let general = root.folderById(Router.GENERAL_ID);
        folderStatus = "بننقل مهام " + folder.name + " لـ" + general.name + "...";
        Store.mergeFolder(vault.io, root.pathOf(folder), root.pathOf(general), function (res) {
            if (!res.ok) {
                folderStatus = res.error === "unreadable" ? "مش هنشيل الفولدر: فيه ملف مش مقروء" : (res.error === "verify" ? "مش هنشيل الفولدر: مش متأكد إن المهام اتنقلت" : "مش هنشيل الفولدر: الكتابة فشلت");
                return;
            }
            folderStatus = res.empty ? "" : "اتنقلت " + res.count + " مهمة لـ" + general.name;
            drop();
        });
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
        if (st === "outside")
            return "✕ مسار الملف برّه الڤولت";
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

    function folderStatusColor() {
        return root.folderStatus.indexOf("اتنقلت") === 0 ? Theme.primary : Theme.error;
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

        let entries = [];
        for (let id in groups)
            entries.push({
                id: id,
                path: root.pathOf(root.folderById(id)),
                tasks: groups[id]
            });

        importStatus = "جاري الاستيراد...";
        // ممنوع نكتب قبل ما نتأكد إن مجلد الڤولت موجود
        vault.checkDir(root.vaultPath(), function (code) {
            if (code !== 0) {
                importStatus = "مجلد الڤولت " + (code === 3 ? "مش موجود" : "مش قابل للكتابة") + "، مفيش حاجة اتكتبت";
                return;
            }
            Store.importTasks(vault.io, entries, function (res) {
                if (!res.ok) {
                    if (res.error === "unreadable")
                        importStatus = "مقدرتش أقرا " + res.path + "، مفيش حاجة اتغيرت";
                    else if (res.error === "write")
                        importStatus = "الكتابة فشلت في " + res.path + " — المهام القديمة زي ما هي";
                    else if (res.error === "verify")
                        importStatus = "لسه فيه " + (res.missing ? res.missing.length : 0) + " مهمة مش متأكد إنها اتكتبت — المهام القديمة زي ما هي";
                    else
                        importStatus = "القراءة فشلت، مفيش حاجة اتغيرت";
                    return;
                }
                root.saveValue("tasksData", "[]");
                importStatus = "تم استيراد " + res.count + " مهمة للڤولت، والتخزين القديم اتفضى";
                root.oldTasks = [];
            });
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
        text: "Bar widget (زرار البار)"
        font.pixelSize: Theme.fontSizeMedium
        font.weight: Theme.fontWeightMedium
        color: Theme.surfaceText
    }

    StyledText {
        width: parent.width
        text: "الزرار بيعرض أول مهمة مش مكتملة في البار العلوي، والضغط عليه بيفتح اللانشر على قائمة المهام. ضيفه من إعدادات البار في DMS."
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    ToggleSetting {
        id: barEnabledSetting
        settingKey: "barEnabled"
        label: "Show the next task in the bar"
        description: "إظهار/إخفاء زرار البار"
        defaultValue: true
    }

    SelectionSetting {
        id: barFolderSetting
        settingKey: "barFolder"
        label: "Bar folder (فولدر البار)"
        description: "الفولدر اللي الزرار بيعرض منه. افتراضي: كل الفولدرات"
        defaultValue: "__all__"
        options: {
            var list = [{
                label: "All folders (كل الفولدرات)",
                value: "__all__"
            }];
            for (var i = 0; i < root.folders.length; i++)
                list.push({
                    label: root.folders[i].name,
                    value: root.folders[i].id
                });
            return list;
        }
    }

    SliderSetting {
        settingKey: "barTextLength"
        label: "Max text length (أقصى طول للنص)"
        description: "عدد الحروف اللي تظهر في البار قبل القص"
        defaultValue: 24
        minimum: 8
        maximum: 60
        unit: "chars"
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
                        id: nameField
                        width: parent.width - 32
                        text: modelData.name
                        placeholderText: "Folder name"
                        onEditingFinished: {
                            let typed = text.trim();
                            if (typed === "" || typed === root.folders[index].name) {
                                text = root.folders[index].name;
                                return;
                            }
                            let field = nameField;
                            root.renameFolder(index, typed, function (ok, msg) {
                                if (!ok) {
                                    field.text = root.folders[index].name;
                                    folderStatus = msg;
                                }
                            });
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

    StyledText {
        width: parent.width
        text: root.folderStatus
        visible: text !== ""
        font.pixelSize: Theme.fontSizeSmall
        color: root.folderStatusColor()
        wrapMode: Text.WordWrap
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
