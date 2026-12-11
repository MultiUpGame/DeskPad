// DeskPad — шпаргалка й налаштування геймпада (makima) для Omarchy.
// Відкрити/закрити: omarchy-shell shell toggle multi-man.deskpad  (кнопка View на геймпаді)
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Item {
    id: root

    property var shell: null
    property var manifest: null
    property bool opened: false

    readonly property string helper: Qt.resolvedUrl("bin/deskpad").toString().replace("file://", "")
    property var model: ({ items: [], settings: {}, theme: {}, active: true })
    property string expandedStick: ""        // "LSTICK" / "RSTICK" — розкрита панель налаштувань
    property string hintMode: "none"         // "xbox" / "lt" — підказка внизу, поки кнопку тримають
    readonly property bool hintEnabled: !model.prefs || model.prefs.hint !== false

    // Кольори й розміри Omarchy (ті ж, що в меню й емодзі)
    readonly property color bg: Commons.Color.menu.background
    readonly property color fg: Commons.Color.menu.text
    readonly property color accent: Commons.Color.accent
    readonly property color muted: Commons.Color.muted
    readonly property color subtle: Commons.Color.menu.selectedBackground
    readonly property color scrim: Commons.Color.menu.scrim
    readonly property var borderSpec: Border.surfaceSpec("menu", "border", Commons.Color.menu.border, Math.max(1, Style.space(2)))
    readonly property int corner: Style.cornerRadius
    readonly property string font: Style.font.menuFamily
    function theme(name, fallback) { return (model.theme && model.theme[name]) || fallback }

    readonly property var chips: ({
        "BTN_SOUTH": ["A", theme("green", "#5f875f")],
        "BTN_EAST": ["B", theme("red", "#a55555")],
        "BTN_NORTH": ["X", theme("blue", "#5f7f9f")],
        "BTN_WEST": ["Y", theme("yellow", "#b3a043")],
        "BTN_TL": ["LB", ""], "BTN_TR": ["RB", ""], "ABS_Z": ["LT", ""], "ABS_RZ": ["RT", ""],
        "BTN_THUMBL": ["LS ⬇", ""], "BTN_THUMBR": ["RS ⬇", ""], "LSTICK": ["LS", ""], "RSTICK": ["RS", ""],
        "BTN_DPAD_UP": ["󰁝", ""], "BTN_DPAD_DOWN": ["󰁅", ""], "BTN_DPAD_LEFT": ["󰁍", ""], "BTN_DPAD_RIGHT": ["󰁔", ""],
        "DPAD": ["✚", ""], "BTN_SELECT": ["View", ""], "BTN_START": ["Menu", ""], "BTN_MODE": ["Xbox", ""],
        "KEY_RECORD": ["Share", ""]
    })

    function item(key) {
        const list = model.items || []
        for (let i = 0; i < list.length; i++) if (list[i].key === key) return list[i]
        return null
    }
    function pick(keys) { return keys.map(k => item(k)).filter(x => x !== null) }
    function layerOf(prefix) { return (model.items || []).filter(x => x.key.indexOf(prefix + "-") === 0) }
    function setting(key, fallback) {
        const v = model.settings ? model.settings[key] : undefined
        return v === undefined ? fallback : parseInt(v)
    }

    readonly property var leftItems: pick(["ABS_Z", "BTN_TL", "LSTICK", "BTN_THUMBL", "BTN_DPAD_UP",
        "BTN_DPAD_DOWN", "BTN_DPAD_LEFT", "BTN_DPAD_RIGHT", "BTN_SELECT", "KEY_RECORD"])
    readonly property var rightItems: pick(["ABS_RZ", "BTN_TR", "BTN_WEST", "BTN_NORTH", "BTN_EAST",
        "BTN_SOUTH", "RSTICK", "BTN_THUMBR", "BTN_START"])
    readonly property var ltItems: layerOf("ABS_Z")
    readonly property var xboxItems: layerOf("BTN_MODE")

    // --- життєвий цикл оверлею ---
    function open(payloadJson) {
        root.expandedStick = ""
        loader.running = true
        root.opened = true
        Qt.callLater(function() { keyCatcher.forceActiveFocus() })
    }
    function close() { root.opened = false }
    function dismiss() {
        root.opened = false
        if (root.shell && typeof root.shell.hide === "function")
            root.shell.hide((root.manifest && root.manifest.id) || "multi-man.deskpad")
    }
    function toggle() { if (root.opened) root.dismiss(); else root.open("{}") }

    function showHint(mode) {
        if (mode !== "xbox" && mode !== "lt") mode = "none"
        if (mode !== "none" && (root.model.items || []).length === 0) loader.running = true
        root.hintMode = mode
    }

    function setPref(name, value) {
        const p = Object.assign({}, root.model.prefs || {})
        p[name] = value
        root.model = Object.assign({}, root.model, { prefs: p })
        Quickshell.execDetached([root.helper, "pref", name, value ? "true" : "false"])
    }

    ShellIpc {
        target: "deskpad"
        function toggle(): void { root.toggle() }
        function hint(mode: string): void { root.showHint(mode) }
    }

    Component.onCompleted: loader.running = true

    function applySetting(key, value) {
        const s = Object.assign({}, root.model.settings || {})
        s[key] = String(Math.round(value))
        root.model = Object.assign({}, root.model, { settings: s })
        Quickshell.execDetached([root.helper, "set", key, String(Math.round(value))])
    }

    Process {
        id: loader
        command: [root.helper, "data"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.model = JSON.parse(text) } catch (e) { console.warn("deskpad: bad data", e) }
            }
        }
    }

    // --- дрібні компоненти ---
    component Label: Text {
        textFormat: Text.PlainText
        color: root.fg
        font.family: root.font
        font.pixelSize: Style.font.title
    }

    component Chip: Rectangle {
        property string key
        readonly property var spec: root.chips[key] || [key, ""]
        readonly property bool face: spec[1] !== ""
        implicitWidth: Math.max(Style.space(34), chipText.implicitWidth + Style.space(16))
        implicitHeight: Style.space(26)
        radius: face ? height / 2 : root.corner
        color: face ? spec[1] : root.subtle
        border.width: 1
        border.color: face ? spec[1] : Util.alpha(root.accent, 0.6)
        Text {
            id: chipText
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: parent.spec[0]
            color: parent.face ? root.bg : root.fg
            font.family: root.font
            font.pixelSize: Style.font.subtitle
            font.bold: true
        }
    }

    component BindRow: Row {
        property var entry
        property bool mirrored: false
        property bool clickable: entry && (entry.key === "LSTICK" || entry.key === "RSTICK")
        spacing: Style.spacing.lg
        layoutDirection: mirrored ? Qt.RightToLeft : Qt.LeftToRight
        Item {
            width: Style.space(62); height: Style.space(26)
            Chip {
                key: entry.key.replace(/^(BTN_MODE|ABS_Z)-/, "")
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: mirrored ? undefined : parent.left
                anchors.right: mirrored ? parent.right : undefined
            }
        }
        Text {
            textFormat: Text.PlainText
            text: entry.icon
            color: root.accent
            font.family: root.font
            font.pixelSize: Style.font.iconLarge
            width: Style.space(20)
            horizontalAlignment: Text.AlignHCenter
            anchors.verticalCenter: parent.verticalCenter
        }
        Label {
            text: entry.label + (clickable ? "  󰒓" : "")
            anchors.verticalCenter: parent.verticalCenter
            color: clickable && root.expandedStick === entry.key ? root.accent : root.fg
            MouseArea {
                anchors.fill: parent
                enabled: clickable
                cursorShape: Qt.PointingHandCursor
                onClicked: root.expandedStick = root.expandedStick === entry.key ? "" : entry.key
            }
        }
    }

    component SectionTitle: Row {
        property string chipKey
        property string text
        spacing: Style.spacing.lg
        Chip { key: chipKey; anchors.verticalCenter: parent.verticalCenter }
        Label {
            text: parent.text
            font.pixelSize: Style.font.heading
            font.bold: true
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    component SettingSlider: Column {
        property string title
        property string settingKey
        property real minimum
        property real maximum
        property bool inverted: false        // для швидкості: менше число в makima = швидше
        property real raw
        spacing: Style.spacing.sm
        width: Style.space(240)
        Row {
            spacing: Style.spacing.md
            Label { text: title; font.pixelSize: Style.font.body; color: root.muted }
            Label {
                text: inverted ? String(Math.round(maximum + minimum - raw)) : String(Math.round(raw))
                font.pixelSize: Style.font.body
                font.bold: true
            }
        }
        PanelSlider {
            width: parent.width
            minimum: parent.minimum
            maximum: parent.maximum
            integer: true
            step: 1
            value: inverted ? maximum + minimum - raw : raw
            onReleased: v => root.applySetting(settingKey, inverted ? maximum + minimum - v : v)
        }
    }

    // --- вікно ---
    OverlayWindow {
        id: panel
        shown: root.opened
        WlrLayershell.namespace: "deskpad"

        Rectangle { anchors.fill: parent; color: root.scrim }
        MouseArea { anchors.fill: parent; onClicked: root.dismiss() }

        BorderSurface {
            id: card
            anchors.centerIn: parent
            width: content.implicitWidth + Style.spacing.panelPadding * 2 + contentLeftInset + contentRightInset
            height: content.implicitHeight + Style.spacing.panelPadding * 2 + contentTopInset + contentBottomInset
            radius: root.corner
            color: root.bg
            borderSpec: root.borderSpec
            padding: Style.spacing.panelPadding

            opacity: panel.contentRevealed ? 1 : 0
            scale: panel.contentRevealed ? 1 : 0.97
            Behavior on opacity { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: Style.duration(180); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }

            MouseArea { anchors.fill: parent; onClicked: {} }

            Item {
                id: keyCatcher
                anchors.fill: parent
                focus: true
                Keys.onPressed: function(event) {
                    if (event.key === Qt.Key_Escape) { root.dismiss(); event.accepted = true }
                }
            }

            Column {
                id: content
                anchors.centerIn: parent
                spacing: Style.spacing.huge

                // Заголовок
                Row {
                    spacing: Style.spacing.xxl
                    Text {
                        text: "󰊴"
                        color: root.accent
                        font.family: root.font
                        font.pixelSize: Style.font.displayLarge
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        Label { text: "DeskPad"; font.pixelSize: Style.font.display; font.bold: true }
                        Label {
                            text: root.model.active
                                ? "Геймпад керує ПК  ·  клікни на стік, щоб налаштувати  ·  View — закрити"
                                : "Ігровий режим: керування вимкнено  ·  Xbox + View — увімкнути"
                            color: root.model.active ? root.muted : root.accent
                            font.pixelSize: Style.font.body
                        }
                    }
                }

                Rectangle { width: content.width; height: 1; color: root.subtle }

                // Кнопки навколо малюнка
                Row {
                    spacing: Style.space(26)
                    Column {
                        spacing: Style.spacing.md
                        anchors.verticalCenter: parent.verticalCenter
                        Repeater { model: root.leftItems; delegate: BindRow { entry: modelData; mirrored: true; anchors.right: parent ? parent.right : undefined } }
                    }

                    Item {
                        width: Style.space(420); height: Style.space(300)
                        anchors.verticalCenter: parent.verticalCenter
                        Canvas {
                            id: pad
                            anchors.fill: parent
                            property color bodyFill: root.subtle
                            property color line: root.accent
                            property color dark: root.bg
                            property var faces: [root.chips.BTN_WEST[1], root.chips.BTN_NORTH[1], root.chips.BTN_EAST[1], root.chips.BTN_SOUTH[1]]
                            property string hot: root.expandedStick
                            onBodyFillChanged: requestPaint()
                            onFacesChanged: requestPaint()
                            onHotChanged: requestPaint()
                            onPaint: {
                                const k = width / 420
                                const ctx = getContext("2d")
                                ctx.reset()
                                ctx.scale(k, k)
                                ctx.lineWidth = 2
                                const soft = Util.alpha(line, 0.55)
                                ctx.fillStyle = dark; ctx.strokeStyle = soft
                                ctx.beginPath(); ctx.rect(62, 26, 96, 16); ctx.fill(); ctx.stroke()
                                ctx.beginPath(); ctx.rect(262, 26, 96, 16); ctx.fill(); ctx.stroke()
                                ctx.beginPath()
                                ctx.moveTo(115, 44); ctx.lineTo(305, 44)
                                ctx.bezierCurveTo(370, 44, 398, 78, 408, 140)
                                ctx.bezierCurveTo(420, 225, 414, 285, 372, 290)
                                ctx.bezierCurveTo(342, 293, 322, 255, 298, 222)
                                ctx.lineTo(122, 222)
                                ctx.bezierCurveTo(98, 255, 78, 293, 48, 290)
                                ctx.bezierCurveTo(6, 285, 0, 225, 12, 140)
                                ctx.bezierCurveTo(22, 78, 50, 44, 115, 44)
                                ctx.closePath()
                                ctx.fillStyle = bodyFill; ctx.fill()
                                ctx.strokeStyle = line; ctx.stroke()
                                function circle(x, y, r, fill, stroke) {
                                    ctx.beginPath(); ctx.arc(x, y, r, 0, Math.PI * 2)
                                    ctx.fillStyle = fill; ctx.fill()
                                    if (stroke) { ctx.strokeStyle = stroke; ctx.stroke() }
                                }
                                circle(108, 118, 28, dark, hot === "LSTICK" ? line : soft)
                                circle(108, 118, 16, hot === "LSTICK" ? line : bodyFill, null)
                                circle(268, 182, 28, dark, hot === "RSTICK" ? line : soft)
                                circle(268, 182, 16, hot === "RSTICK" ? line : bodyFill, null)
                                ctx.fillStyle = dark
                                ctx.fillRect(143, 170, 46, 16); ctx.fillRect(158, 155, 16, 46)
                                circle(176, 112, 9, dark, soft); circle(244, 112, 9, dark, soft)
                                circle(210, 84, 16, line, null); circle(210, 132, 6, dark, soft)
                                const pos = [["Y", 322, 86], ["X", 296, 112], ["B", 348, 112], ["A", 322, 138]]
                                ctx.font = "bold 13px '" + root.font + "'"
                                ctx.textAlign = "center"; ctx.textBaseline = "middle"
                                for (let i = 0; i < 4; i++) {
                                    circle(pos[i][1], pos[i][2], 13, faces[i], null)
                                    ctx.fillStyle = dark
                                    ctx.fillText(pos[i][0], pos[i][1], pos[i][2] + 1)
                                }
                                ctx.fillStyle = Util.alpha(line, 0.8)
                                ctx.font = "11px '" + root.font + "'"
                                ctx.fillText("LB", 110, 34); ctx.fillText("RB", 310, 34)
                                ctx.fillText("LT", 110, 14); ctx.fillText("RT", 310, 14)
                            }
                        }
                        // Клік по стіку на малюнку — налаштування
                        Repeater {
                            model: [["LSTICK", 108, 118], ["RSTICK", 268, 182]]
                            delegate: MouseArea {
                                readonly property real k: pad.width / 420
                                x: (modelData[1] - 32) * k; y: (modelData[2] - 32) * k
                                width: 64 * k; height: 64 * k
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.expandedStick = root.expandedStick === modelData[0] ? "" : modelData[0]
                            }
                        }
                    }

                    Column {
                        spacing: Style.spacing.md
                        anchors.verticalCenter: parent.verticalCenter
                        Repeater { model: root.rightItems; delegate: BindRow { entry: modelData } }
                    }
                }

                // Налаштування стіка (розкривається кліком)
                BorderSurface {
                    visible: root.expandedStick !== ""
                    width: content.width
                    height: stickRow.implicitHeight + Style.spacing.xxl * 2
                    radius: root.corner
                    color: root.subtle
                    Row {
                        id: stickRow
                        anchors.centerIn: parent
                        spacing: Style.space(40)
                        readonly property string s: root.expandedStick
                        SectionTitle {
                            chipKey: stickRow.s || "RSTICK"
                            text: (root.item(stickRow.s) || { label: "" }).label
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        SettingSlider {
                            title: "Швидкість"
                            settingKey: stickRow.s + "_SENSITIVITY"
                            minimum: 1; maximum: 40; inverted: true
                            raw: root.setting(stickRow.s + "_SENSITIVITY", 12)
                        }
                        SettingSlider {
                            title: "Мертва зона"
                            settingKey: stickRow.s + "_DEADZONE"
                            minimum: 0; maximum: 60
                            raw: root.setting(stickRow.s + "_DEADZONE", 8)
                        }
                    }
                }

                Rectangle { width: content.width; height: 1; color: root.subtle }

                Row {
                    spacing: Style.space(60)
                    Column {
                        spacing: Style.spacing.md
                        SectionTitle { chipKey: "ABS_Z"; text: "тримай LT — режим вікна" }
                        Repeater { model: root.ltItems; delegate: BindRow { entry: modelData } }
                    }
                    Column {
                        spacing: Style.spacing.md
                        SectionTitle { chipKey: "BTN_MODE"; text: "тримай Xbox + кнопка" }
                        Grid {
                            columns: 2
                            columnSpacing: Style.space(34)
                            rowSpacing: Style.spacing.md
                            Repeater { model: root.xboxItems; delegate: BindRow { entry: modelData } }
                        }
                    }
                }

                Row {
                    spacing: Style.spacing.lg
                    Rectangle {
                        width: Style.space(18); height: width
                        anchors.verticalCenter: parent.verticalCenter
                        radius: root.corner
                        color: root.hintEnabled ? root.accent : "transparent"
                        border.width: 1
                        border.color: root.accent
                        Text {
                            anchors.centerIn: parent
                            text: "󰄬"
                            visible: root.hintEnabled
                            color: root.bg
                            font.family: root.font
                            font.pixelSize: Style.font.body
                        }
                    }
                    Label {
                        text: "Підказка внизу екрана, поки тримаєш Xbox або LT"
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    TapHandler { onTapped: root.setPref("hint", !root.hintEnabled) }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                }

                Label {
                    text: "Змінити кнопки: скажи Claude, що хочеш  ·  конфіг ~/.config/makima/"
                    color: root.muted
                    font.pixelSize: Style.font.bodySmall
                }
            }
        }
    }

    // --- підказка внизу, поки тримаєш Xbox або LT ---
    PanelWindow {
        id: hintWindow
        visible: root.hintEnabled && root.hintMode !== "none" && !root.opened
        anchors.bottom: true
        margins.bottom: Style.space(6)
        implicitWidth: hintCard.width
        implicitHeight: hintCard.height
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "deskpad-hint"
        mask: Region {}

        readonly property var entries: root.hintMode === "lt" ? root.ltItems : root.xboxItems

        BorderSurface {
            id: hintCard
            width: hintFlow.width + Style.spacing.panelPadding * 2
            height: hintFlow.height + Style.spacing.xxl * 2
            radius: root.corner
            color: root.bg
            borderSpec: root.borderSpec

            Row {   // невидимий замір: ширина в один рядок
                id: measure
                opacity: 0
                enabled: false
                spacing: hintFlow.spacing
                SectionTitle { chipKey: "BTN_MODE"; text: "+" }
                Repeater {
                    model: hintWindow.entries
                    delegate: Row {
                        spacing: Style.spacing.md
                        Chip { key: modelData.key.replace(/^(BTN_MODE|ABS_Z)-/, "") }
                        Label { text: modelData.label.replace(/ — .*/, ""); font.pixelSize: Style.font.subtitle }
                    }
                }
            }
            Flow {
                id: hintFlow
                anchors.centerIn: parent
                width: Math.min(measure.implicitWidth, (hintWindow.screen ? hintWindow.screen.width : 1920) - Style.space(80))
                spacing: Style.space(18)
                SectionTitle {
                    chipKey: root.hintMode === "lt" ? "ABS_Z" : "BTN_MODE"
                    text: "+"
                }
                Repeater {
                    model: hintWindow.entries
                    delegate: Row {
                        spacing: Style.spacing.md
                        Chip { key: modelData.key.replace(/^(BTN_MODE|ABS_Z)-/, ""); anchors.verticalCenter: parent.verticalCenter }
                        Label {
                            text: modelData.label.replace(/ — .*/, "")
                            font.pixelSize: Style.font.subtitle
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }
            }
        }
    }
}
