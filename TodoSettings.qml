import QtQuick
import qs.Common
import qs.Widgets
import qs.Modules.Plugins

PluginSettings {
id: root
pluginId: "todoLauncher"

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
}
