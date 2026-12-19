import QtQuick

RowAction {
    property bool active: false
    iconTint: active ? Theme.accent : Theme.muted
    accessory: "right"
}
