import QtQuick

QtObject {
    id: reveal

    required property bool open
    required property bool motionEnabled
    property int openDuration: 220
    property int closeDuration: 150
    property real progress: open ? 1 : 0

    Behavior on progress {
        enabled: reveal.motionEnabled
        NumberAnimation {
            duration: reveal.open ? reveal.openDuration : reveal.closeDuration
            easing.type: Easing.OutCubic
        }
    }
}
