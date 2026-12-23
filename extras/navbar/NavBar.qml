import QtQuick 2.12
import Lomiri.Components 1.3

// Android-style navigation bar for Lomiri: Back / Home / Recents.
Rectangle {
    id: root

    signal homeClicked()
    signal recentsClicked()

    height: units.gu(5)
    color: "#E6101010"

    function sendBack() {
        var x = new XMLHttpRequest();
        x.open("GET", "http://127.0.0.1:8765/back");
        x.send();
    }

    Row {
        anchors.centerIn: parent
        spacing: units.gu(10)

        NavButton { glyph: "back"; onTriggered: root.sendBack() }
        NavButton { glyph: "home"; onTriggered: root.homeClicked() }
        NavButton { glyph: "recents"; onTriggered: root.recentsClicked() }
    }

    component NavButton: Item {
        id: btn
        property string glyph
        signal triggered()
        width: units.gu(7)
        height: root.height

        Rectangle {
            anchors.centerIn: parent
            width: units.gu(5); height: width; radius: width / 2
            color: "white"
            opacity: mouse.pressed ? 0.18 : 0
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }

        // back: triangle pointing left
        Canvas {
            visible: btn.glyph === "back"
            anchors.centerIn: parent
            width: units.gu(2.2); height: width
            onPaint: {
                var c = getContext("2d");
                c.reset();
                c.strokeStyle = "white"; c.lineWidth = units.dp(2); c.lineJoin = "round";
                c.beginPath();
                c.moveTo(width * 0.85, height * 0.1);
                c.lineTo(width * 0.15, height * 0.5);
                c.lineTo(width * 0.85, height * 0.9);
                c.closePath();
                c.stroke();
            }
        }
        // home: circle
        Rectangle {
            visible: btn.glyph === "home"
            anchors.centerIn: parent
            width: units.gu(2.2); height: width; radius: width / 2
            color: "transparent"; border.color: "white"; border.width: units.dp(2)
        }
        // recents: rounded square
        Rectangle {
            visible: btn.glyph === "recents"
            anchors.centerIn: parent
            width: units.gu(2); height: width; radius: units.dp(3)
            color: "transparent"; border.color: "white"; border.width: units.dp(2)
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            onClicked: btn.triggered()
        }
    }
}
