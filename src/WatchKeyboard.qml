import QtQuick 2.9
import org.asteroid.controls 1.0

Rectangle {
    id: kb
    color: "#000000"

    property string text: ""
    property string placeholder: "Type here..."
    property string title: ""
    property string appName: "Watch App"
    property string hintText: ""
    property string hintUrl: ""
    property string hintLinkLabel: ""
    property bool passwordMode: false
    property bool showPassword: true
    property int mode: 0 // 0 = lower, 1 = UPPER, 2 = digits/symbols, 3 = extra symbols
    property bool waitingForPhone: false
    property bool showingChoice: true
    property string phoneStatusText: ""
    property var activePhoneXhr: null

    signal accepted(string value)
    signal canceled()

    function requestFromPhone() {
        kb.showingChoice = false
        kb.waitingForPhone = true
        kb.phoneStatusText = "Tap notification on phone..."
        var xhr = new XMLHttpRequest()
        kb.activePhoneXhr = xhr
        xhr.onreadystatechange = function() {
            if (xhr.readyState === XMLHttpRequest.DONE) {
                kb.activePhoneXhr = null
                if (!kb.waitingForPhone) return
                kb.waitingForPhone = false
                if (xhr.status === 200) {
                    kb.phoneStatusText = ""
                    try {
                        var res = JSON.parse(xhr.responseText)
                        if (res.status === "ok" && res.value !== undefined) {
                            kb.text = res.value
                            kb.accepted(kb.text)
                            return
                        }
                    } catch (e) {}
                    kb.showingChoice = true
                } else {
                    kb.showingChoice = true
                    kb.phoneStatusText = "Phone bridge offline"
                    phoneNoticeTimer.restart()
                }
            }
        }
        xhr.open("POST", "http://127.0.0.1:8765/input")
        xhr.setRequestHeader("Content-Type", "application/json")
        xhr.send(JSON.stringify({
            app: kb.appName,
            title: kb.title.length > 0 ? kb.title : kb.placeholder,
            hint: kb.hintText,
            hint_url: kb.hintUrl,
            hint_link_label: kb.hintLinkLabel,
            secret: kb.passwordMode
        }))
    }

    function cancelPhoneRequest() {
        kb.waitingForPhone = false
        kb.phoneStatusText = ""
        kb.showingChoice = true
        if (kb.activePhoneXhr) {
            try { kb.activePhoneXhr.abort() } catch (e) {}
            kb.activePhoneXhr = null
        }
    }

    Timer {
        id: phoneNoticeTimer
        interval: 2200
        onTriggered: kb.phoneStatusText = ""
    }

    readonly property var rowsLower: [
        ["q","w","e","r","t","y","u","i","o","p"],
        ["a","s","d","f","g","h","j","k","l"],
        ["z","x","c","v","b","n","m"]
    ]
    readonly property var rowsUpper: [
        ["Q","W","E","R","T","Y","U","I","O","P"],
        ["A","S","D","F","G","H","J","K","L"],
        ["Z","X","C","V","B","N","M"]
    ]
    readonly property var rowsDigits: [
        ["1","2","3","4","5","6","7","8","9","0"],
        ["-","/",".","_",":",";","(",")","$","&"],
        ["@","!","?","'","\"","+","="]
    ]
    readonly property var rowsSymbols: [
        ["[","]","{","}","#","%","^","*","+","="],
        ["\\","|","~","<",">","€","£","¥","•"],
        [",",".","?","!","'","_","-"]
    ]

    readonly property var currentRows: {
        if (mode === 1) return rowsUpper
        if (mode === 2) return rowsDigits
        if (mode === 3) return rowsSymbols
        return rowsLower
    }

    function backspace() {
        if (kb.text.length > 0) {
            kb.text = kb.text.slice(0, -1)
        }
    }

    Timer {
        id: repeatBackspace
        interval: 90
        repeat: true
        onTriggered: kb.backspace()
    }

    // Top text display (tucked into top curve of circle)
    Column {
        id: topArea
        anchors.top: parent.top
        anchors.topMargin: Dims.h(7.5)
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width * 0.70
        spacing: Dims.h(1.0)

        // Typed text
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideLeft
            font.pixelSize: Dims.l(5.4)
            font.bold: kb.text.length > 0
            color: kb.text.length > 0 ? "#FFFFFF" : "#6B7280"
            text: {
                if (kb.text.length === 0) return kb.title.length > 0 ? kb.title : kb.placeholder
                if (!kb.passwordMode || kb.showPassword) return kb.text
                return new Array(kb.text.length + 1).join("•")
            }
        }

        // Action pills row: [123/abc]  [optional #/eye]  [✓]
        Item {
            width: parent.width
            height: Dims.h(11)

            // Mode switch pill (left)
            Rectangle {
                id: modePill
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: Dims.w(17)
                height: Dims.h(9.5)
                radius: height / 2
                color: modeArea.pressed ? "#60A5FA" : "#3B82F6"

                Label {
                    anchors.centerIn: parent
                    font.pixelSize: Dims.l(4.0)
                    font.bold: true
                    color: "#FFFFFF"
                    text: kb.mode >= 2 ? "abc" : "123"
                }

                MouseArea {
                    id: modeArea
                    anchors.fill: parent
                    onClicked: kb.mode = (kb.mode >= 2) ? 0 : 2
                }
            }

            // Secondary pill (center): extra symbols when in 123 mode, or show/hide eye in password mode
            Row {
                anchors.centerIn: parent
                spacing: Dims.w(2)

                Rectangle {
                    visible: kb.mode >= 2
                    width: Dims.w(14)
                    height: Dims.h(9.0)
                    radius: height / 2
                    color: symArea.pressed ? "#4B5563" : "#1F2937"
                    Label {
                        anchors.centerIn: parent
                        font.pixelSize: Dims.l(3.8)
                        color: "#E5E7EB"
                        text: kb.mode === 3 ? "123" : "#+="
                    }
                    MouseArea {
                        id: symArea
                        anchors.fill: parent
                        onClicked: kb.mode = (kb.mode === 3) ? 2 : 3
                    }
                }

                Rectangle {
                    visible: kb.passwordMode
                    width: Dims.w(15)
                    height: Dims.h(9.0)
                    radius: height / 2
                    color: eyeArea.pressed ? "#4B5563" : "#1F2937"
                    Label {
                        anchors.centerIn: parent
                        font.pixelSize: Dims.l(3.6)
                        color: "#93C5FD"
                        text: kb.showPassword ? "abc" : "•••"
                    }
                    MouseArea {
                        id: eyeArea
                        anchors.fill: parent
                        onClicked: kb.showPassword = !kb.showPassword
                    }
                }
            }

            // Circular confirm button (right)
            Rectangle {
                id: okBtn
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: Dims.h(10.5)
                height: Dims.h(10.5)
                radius: height / 2
                color: okArea.pressed ? "#BFDBFE" : "#EFF6FF"

                Label {
                    anchors.centerIn: parent
                    font.pixelSize: Dims.l(5.4)
                    font.bold: true
                    color: "#2563EB"
                    text: "✓"
                }

                MouseArea {
                    id: okArea
                    anchors.fill: parent
                    anchors.margins: -Dims.w(1.5)
                    onClicked: kb.accepted(kb.text)
                }
            }
        }
    }

    // 3 Borderless letter rows fitted to the circular bezel
    Column {
        id: keysArea
        anchors.top: topArea.bottom
        anchors.topMargin: Dims.h(3.5)
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width * 0.94
        spacing: Dims.h(0.8)

        Repeater {
            model: kb.currentRows
            delegate: Row {
                id: keyRow
                anchors.horizontalCenter: parent.horizontalCenter
                height: Dims.h(13.8)
                readonly property int keyCount: modelData.length
                // Row 0 sits above the equator so keep it inset from the curved bezel
                readonly property real rowMaxWidth: (index === 0) ? (kb.width * 0.86) : (index === 1 ? (kb.width * 0.90) : (kb.width * 0.74))
                readonly property real keyWidth: rowMaxWidth / Math.max(keyCount, 1)

                Repeater {
                    model: modelData
                    delegate: Item {
                        width: keyRow.keyWidth
                        height: keyRow.height

                        // Subtle circular press highlight
                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.min(parent.width, parent.height) * 0.95
                            height: width
                            radius: width / 2
                            color: "#3B82F6"
                            opacity: letterArea.pressed ? 0.45 : 0.0
                        }

                        Label {
                            anchors.centerIn: parent
                            text: modelData
                            font.pixelSize: Dims.l(5.8)
                            font.weight: Font.Medium
                            color: "#FFFFFF"
                        }

                        MouseArea {
                            id: letterArea
                            anchors.fill: parent
                            onClicked: kb.text += modelData
                        }
                    }
                }
            }
        }
    }

    // Bottom curve row: [⇧]  [  ␣  ]  [⌫]
    Row {
        anchors.top: keysArea.bottom
        anchors.topMargin: Dims.h(1.5)
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Dims.w(5)
        height: Dims.h(12)

        // Shift button
        Item {
            width: Dims.w(14)
            height: parent.height
            Rectangle {
                anchors.centerIn: parent
                width: Dims.h(10)
                height: width
                radius: width / 2
                color: kb.mode === 1 ? "#3B82F6" : (shiftArea.pressed ? "#374151" : "transparent")
            }
            Label {
                anchors.centerIn: parent
                font.pixelSize: Dims.l(6.2)
                color: "#FFFFFF"
                text: "⇧"
            }
            MouseArea {
                id: shiftArea
                anchors.fill: parent
                onClicked: {
                    if (kb.mode === 1) kb.mode = 0
                    else kb.mode = 1
                }
            }
        }

        // Blue rounded spacebar
        Rectangle {
            width: Dims.w(24)
            height: Dims.h(10)
            anchors.verticalCenter: parent.verticalCenter
            radius: Dims.w(3.5)
            color: spaceArea.pressed ? "#60A5FA" : "#3B82F6"

            Label {
                anchors.centerIn: parent
                font.pixelSize: Dims.l(5.5)
                color: "#FFFFFF"
                text: "␣"
            }

            MouseArea {
                id: spaceArea
                anchors.fill: parent
                onClicked: kb.text += " "
            }
        }

        // Backspace button (tap or press-and-hold)
        Item {
            width: Dims.w(14)
            height: parent.height
            Rectangle {
                anchors.centerIn: parent
                width: Dims.h(10)
                height: width
                radius: width / 2
                color: bsArea.pressed ? "#374151" : "transparent"
            }
            Label {
                anchors.centerIn: parent
                font.pixelSize: Dims.l(6.0)
                color: "#FFFFFF"
                text: "⌫"
            }
            MouseArea {
                id: bsArea
                anchors.fill: parent
                onClicked: kb.backspace()
                onPressAndHold: repeatBackspace.start()
                onReleased: repeatBackspace.stop()
                onCanceled: repeatBackspace.stop()
            }
        }
    }

    // Brief status notice (e.g. "Phone bridge offline")
    Rectangle {
        visible: !kb.waitingForPhone && kb.phoneStatusText.length > 0
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Dims.h(14)
        anchors.horizontalCenter: parent.horizontalCenter
        width: noticeLbl.implicitWidth + Dims.w(8)
        height: Dims.h(8.5)
        radius: height / 2
        color: "#E61F1714"
        border.width: 1
        border.color: "#88FB923C"
        z: 10
        Label {
            id: noticeLbl
            anchors.centerIn: parent
            text: kb.phoneStatusText
            color: "#FDBA74"
            font.pixelSize: Dims.l(3.5)
            font.bold: true
        }
    }

    // Clean Choice Screen before showing keyboard: [Enter on Phone] / [Use Watch Keyboard]
    Rectangle {
        visible: kb.showingChoice && !kb.waitingForPhone
        anchors.fill: parent
        color: "#070D17"
        z: 15

        Column {
            anchors.centerIn: parent
            width: parent.width * 0.78
            spacing: Dims.h(3.0)

            Column {
                width: parent.width
                spacing: 2
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: kb.appName.toUpperCase()
                    color: "#7DD3FC"
                    font.pixelSize: Dims.l(3.4)
                    font.bold: true
                    font.letterSpacing: 1.2
                }
                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    text: kb.title.length > 0 ? kb.title : kb.placeholder
                    color: "#FFFFFF"
                    font.pixelSize: Dims.l(4.8)
                    font.bold: true
                }
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width * 0.92
                height: Dims.h(13.5)
                radius: height / 2
                color: enterPhoneArea.pressed ? "#0EA5E9" : "#0284C7"
                Label {
                    anchors.centerIn: parent
                    text: "Enter on Phone"
                    color: "#FFFFFF"
                    font.pixelSize: Dims.l(4.2)
                    font.bold: true
                }
                MouseArea {
                    id: enterPhoneArea
                    anchors.fill: parent
                    onClicked: kb.requestFromPhone()
                }
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width * 0.92
                height: Dims.h(12.5)
                radius: height / 2
                color: useKbArea.pressed ? "#26364A" : "#152130"
                border.width: 1
                border.color: "#337DD3FC"
                Label {
                    anchors.centerIn: parent
                    text: "Use Watch Keyboard"
                    color: "#D1D5DB"
                    font.pixelSize: Dims.l(3.8)
                    font.bold: true
                }
                MouseArea {
                    id: useKbArea
                    anchors.fill: parent
                    onClicked: kb.showingChoice = false
                }
            }
        }
    }

    // Full-screen "Continue on Phone" overlay while POST /input is pending
    Rectangle {
        visible: kb.waitingForPhone
        anchors.fill: parent
        color: "#F009080A"
        z: 20

        Column {
            anchors.centerIn: parent
            width: parent.width * 0.78
            spacing: Dims.h(3.5)

            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "CONTINUE ON PHONE"
                color: "#FB923C"
                font.pixelSize: Dims.l(3.8)
                font.bold: true
                font.letterSpacing: 1.2
            }

            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: kb.title.length > 0 ? kb.title : kb.placeholder
                color: "#FFFFFF"
                font.pixelSize: Dims.l(5.0)
                font.bold: true
            }

            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: "Tap the AsteroidSync+ notification on your phone to paste & send."
                color: "#99FFFFFF"
                font.pixelSize: Dims.l(3.5)
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Dims.w(36)
                height: Dims.h(11)
                radius: height / 2
                color: cancelPhoneArea.pressed ? "#374151" : "#1F2937"
                border.width: 1
                border.color: "#44FFFFFF"
                Label {
                    anchors.centerIn: parent
                    text: "Cancel"
                    color: "#FFFFFF"
                    font.pixelSize: Dims.l(4.0)
                    font.bold: true
                }
                MouseArea {
                    id: cancelPhoneArea
                    anchors.fill: parent
                    onClicked: kb.cancelPhoneRequest()
                }
            }
        }
    }
}
