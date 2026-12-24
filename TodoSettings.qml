import QtQuick
import qs.Common
import qs.Widgets
import qs.DCommon.Widgets
import qs.Modules.Plugins
import "FolderRouter.js" as Router

PluginSettings {
id: root
pluginId: "todoLauncher"

property var folders: []

Component.onCompleted: loadFolders()

onPluginServiceChanged: loadFolders()

function loadFolders() {
    folders = Router.foldersFrom(root.loadValue("folders", []));
}

function saveFolders() {
    root.saveValue("folders", folders);
}

function addFolder(name) {
    name = (name || "").trim();
    if (name === "")
        return;
    let list = folders.slice();
    list.push({
        id: "f" + Date.now(),
        name: name,
        aliases: []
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
        aliases: list[index].aliases || []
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
        aliases: aliases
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
    text: "Folders (الفولدرات)"
    font.pixelSize: Theme.fontSizeMedium
    font.weight: Theme.fontWeightMedium
    color: Theme.surfaceText
}

StyledText {
    width: parent.width
    text: "اسم المهمة آخره بيحدد الفولدر: \"صلي - حضور\" بيروح فولدر حضور، \"صلي - ح\" بيروح الفولدر اللي بيبدأ بحرف الحاء، ومن غير لاحقة بيروح عام. الرموز اختيارية وبتتكتب مفصولة بفاصلة."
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
                    onEditingFinished: root.renameFolder(index, text)
                }

                Item {
                    width: 24
                    height: 24
                    visible: modelData.id !== "general"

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

    Item {
        width: 88
        height: 32

        StyledText {
            anchors.centerIn: parent
            text: "Add folder +"
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceText
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                root.addFolder(newFolderField.text);
                newFolderField.text = "";
            }
        }
    }
}
}
