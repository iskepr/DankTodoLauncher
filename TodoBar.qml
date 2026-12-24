import QtQuick
import Quickshell
import qs.Common
import qs.Widgets
import qs.Modules.Plugins
import "FolderRouter.js" as Router
import "VaultStore.js" as Store
import "BarStore.js" as Bar

// زرار البار: بيعرض أول مهمة مش مكتملة، والضغط عليه بيفتح اللانشر على قائمة المهام
PluginComponent {
    id: root

    property var popoutService: null

    // الإعدادات اللي بتيجي من نفس صفحة إعدادات البلجن
    property bool barEnabled: true
    property string barFolder: ""
    property int maxLength: 24
    property string language: "en"
    property string trigger: "^"
    property string vaultPath: ""
    property string vaultSubfolder: "Tasks"
    property var folders: []
    property var localTasks: []

    property bool vaultMode: false
    property bool reading: false
    property var folderTexts: ({})
    property int readToken: 0
    property string nextText: ""
    property int pendingCount: 0

    property var settings: root.pluginData

    property Vault vault: Vault {
        id: vault
    }

    property var i18n: {
        "en": {
            "noTasks": "No tasks"
        },
        "ar": {
            "noTasks": "مفيش مهام"
        }
    }

    function t(key) {
        var lang = root.i18n[root.language] ? root.language : "en";
        return root.i18n[lang][key] || key;
    }

    function boolOf(value, fallback) {
        if (value === undefined || value === null)
            return fallback;
        if (value === true || value === "true" || value === 1 || value === "1")
            return true;
        if (value === false || value === "false" || value === 0 || value === "0")
            return false;
        return fallback;
    }

    function intOf(value, fallback) {
        var n = parseInt(value, 10);
        return isNaN(n) ? fallback : n;
    }

    function parseLocal(raw) {
        try {
            var parsed = JSON.parse(raw === undefined || raw === null || raw === "" ? "[]" : raw);
            return Array.isArray(parsed) ? parsed : [];
        } catch (e) {
            return [];
        }
    }

    Component.onCompleted: root.applySettings()

    // pluginData بيتحدّث لوحده لما أي إعداد يتغيّر
    onSettingsChanged: root.applySettings()

    function applySettings() {
        var data = root.pluginData || ({});
        root.barEnabled = root.boolOf(data.barEnabled, true);
        root.barFolder = data.barFolder === undefined || data.barFolder === null ? "" : String(data.barFolder);
        root.maxLength = root.intOf(data.barTextLength, 24);
        root.language = data.language ? String(data.language) : "en";
        root.trigger = data.trigger === undefined || data.trigger === null || data.trigger === "" ? "^" : String(data.trigger);
        root.vaultPath = data.vaultPath === undefined || data.vaultPath === null ? "" : String(data.vaultPath);
        root.vaultSubfolder = data.vaultSubfolder === undefined || data.vaultSubfolder === null ? "Tasks" : String(data.vaultSubfolder);
        root.folders = Router.foldersFrom(data.folders || []);
        root.localTasks = root.parseLocal(data.tasksData);
        root.applyVisibility();
        root.refresh();
    }

    // تشغيل/إيقاف الزرار: DMS بيخفي الـpill من غير ما نشيله من البار
    function applyVisibility() {
        if (typeof root.setVisibilityOverride !== "function")
            return;
        if (root.barEnabled)
            root.clearVisibilityOverride();
        else
            root.setVisibilityOverride(false);
    }

    // ---------- قراءة المهام ----------

    function refresh() {
        if (String(root.vaultPath || "").trim() === "") {
            root.vaultMode = false;
            root.reading = false;
            root.folderTexts = ({});
            root.recompute();
            return;
        }
        root.vaultMode = true;
        vault.vaultPath = root.vaultPath;
        vault.subfolder = root.vaultSubfolder;
        vault.folders = root.folders;

        var list = [];
        for (var i = 0; i < root.folders.length; i++)
            list.push({
                id: root.folders[i].id,
                path: vault.pathFor(root.folders[i])
            });

        root.readToken = root.readToken + 1;
        var token = root.readToken;
        root.reading = true;

        vault.readAll(list, function (map, code) {
            if (token !== root.readToken)
                return;
            root.reading = false;
            var texts = ({});
            if (code === 0 && map) {
                for (var j = 0; j < list.length; j++) {
                    var rec = map[list[j].path];
                    // ملف مش موجود = فولدر فاضي، وملف مش مقروء بيتجاهل
                    texts[list[j].id] = rec && rec.status === "ok" ? rec.text : "";
                }
            }
            root.folderTexts = texts;
            root.recompute();
        });
    }

    // نفس قاعدة اللانشر: فولدر اتشال بيرجع للعام
    function tasksOf(list, folderId) {
        var out = [];
        for (var i = 0; i < list.length; i++) {
            var task = list[i];
            if (!task || Router.folderIdOf(task.folder, root.folders) !== folderId)
                continue;
            out.push(task);
        }
        return out;
    }

    // نفس قاعدة اللانشر: مهمة فاضية أو مكتملة مش مهمة
    function pendingOf(tasks) {
        var out = [];
        for (var i = 0; i < tasks.length; i++) {
            if (Store.isPending(tasks[i]))
                out.push(tasks[i]);
        }
        return out;
    }

    function recompute() {
        var lists = [];
        for (var i = 0; i < root.folders.length; i++) {
            var folder = root.folders[i];
            var tasks = root.vaultMode ? Store.parse(root.folderTexts[folder.id] || "", folder.id) : root.tasksOf(root.localTasks, folder.id);
            lists.push({
                id: folder.id,
                name: folder.name,
                tasks: root.pendingOf(tasks)
            });
        }
        var picked = Bar.pick(lists, root.barFolder);
        root.pendingCount = picked.count;
        root.nextText = picked.text === "" ? "" : Bar.shorten(picked.text, root.maxLength);
    }

    function label() {
        return root.nextText === "" ? root.t("noTasks") : root.nextText;
    }

    // ---------- الفتح ----------

    // اللانشر على قائمة المهام: نفس شاشة البلجن، من غير أي واجهة جديدة
    function openTasks() {
        var query = root.trigger === "" ? "^" : root.trigger;
        if (root.popoutService) {
            if (typeof root.popoutService.toggleDankLauncherV2WithQuery === "function") {
                root.popoutService.toggleDankLauncherV2WithQuery(query);
                return;
            }
            if (typeof root.popoutService.openDankLauncherV2WithQuery === "function") {
                root.popoutService.openDankLauncherV2WithQuery(query);
                return;
            }
        }
        // مسار الـIPC بياخد نفس الاستعلام، فاللانشر بيفتح على القائمة مش على شاشة فاضية
        Quickshell.execDetached(["dms", "ipc", "call", "launcher", "toggleQuery", query]);
    }

    // المهام بتتغير من اللانشر أو من أوبسيديان، فبنقرا الملفات كل شوية
    Timer {
        interval: 5000
        repeat: true
        running: root.vaultMode && root.visible
        onTriggered: {
            if (!root.reading)
                root.refresh();
        }
    }

    pillClickAction: function () {
        root.openTasks();
    }

    pillRightClickAction: function () {
        if (!root.reading)
            root.refresh();
    }

    horizontalBarPill: Component {
        StyledRect {
            width: root.barEnabled ? content.implicitWidth + Theme.spacingM * 2 : 0
            height: root.barEnabled ? parent.widgetThickness : 0
            visible: root.barEnabled
            radius: Theme.cornerRadius
            color: Theme.surfaceContainerHigh

            Row {
                id: content
                anchors.centerIn: parent
                spacing: Theme.spacingS

                DIcon {
                    name: "checklist_rtl"
                    color: root.pendingCount > 0 ? (Theme.widgetActiveIconColor ?? Theme.widgetIconColor ?? Theme.surfaceText) : (Theme.widgetIconColor ?? Theme.surfaceText)
                    font.pixelSize: root.iconSize || Theme.fontSizeMedium
                    anchors.verticalCenter: parent.verticalCenter
                }

                StyledText {
                    text: root.label()
                    color: root.pendingCount > 0 ? (Theme.widgetActiveTextColor ?? Theme.widgetTextColor ?? Theme.surfaceText) : (Theme.widgetTextColor ?? Theme.surfaceText)
                    font.pixelSize: root.textSize || Theme.fontSizeMedium
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
    }

    verticalBarPill: Component {
        StyledRect {
            width: root.barEnabled ? parent.widgetThickness : 0
            height: root.barEnabled ? content.implicitHeight + Theme.spacingM * 2 : 0
            visible: root.barEnabled
            radius: Theme.cornerRadius
            color: Theme.surfaceContainerHigh

            Column {
                id: content
                anchors.centerIn: parent
                spacing: Theme.spacingS

                DIcon {
                    name: "checklist_rtl"
                    color: root.pendingCount > 0 ? (Theme.widgetActiveIconColor ?? Theme.widgetIconColor ?? Theme.surfaceText) : (Theme.widgetIconColor ?? Theme.surfaceText)
                    font.pixelSize: root.iconSize || Theme.fontSizeMedium
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                StyledText {
                    visible: root.pendingCount > 0
                    text: String(root.pendingCount)
                    color: Theme.widgetActiveTextColor ?? Theme.widgetTextColor ?? Theme.surfaceText
                    font.pixelSize: Theme.fontSizeSmall
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }
    }
}
