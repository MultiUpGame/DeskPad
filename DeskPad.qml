// DeskPad — шпаргалка, налаштування й редактор кнопок геймпада (makima) для Omarchy.
// Відкрити/закрити: omarchy-shell deskpad toggle  (кнопка View на геймпаді)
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
    property var model: ({ buttons: [], layers: { lt: "ABS_Z", xbox: "BTN_MODE" }, bindings: { base: {}, lt: {}, xbox: {} },
                           sticks: {}, settings: {}, prefs: {}, catalog: [], groups: [], theme: {}, active: true })
    property bool editing: false
    property string expandedStick: ""        // "LSTICK" / "RSTICK"
    property string hintMode: "none"         // "xbox" / "lt"
    property string hotCode: ""              // кнопка під курсором — її лінія підсвічується
    readonly property bool hintEnabled: !model.prefs || model.prefs.hint !== false

    // вікно вибору: pick = { layer, code }, pickMode = "action" | "modifier" | "keys" | "command"
    property var pick: null
    property string pickMode: "action"
    property string pickGroup: ""
    property string search: ""
    property int navCol: 0                   // 0 = групи, 1 = дії
    property int navIndex: 0                 // рядок у діях / кнопка у виборі шару
    property var confirm: null               // { text, yes, yesLabel, alt, altLabel }
    property bool busy: false
    property string message: ""
    property bool confirmReset: false

    // Кольори, розміри й анімації — з теми Omarchy
    readonly property color bg: Commons.Color.menu.background
    readonly property color fg: Commons.Color.menu.text
    readonly property color accent: Commons.Color.accent
    readonly property color muted: Commons.Color.muted
    readonly property color subtle: Commons.Color.menu.selectedBackground
    readonly property color scrim: Commons.Color.menu.scrim
    readonly property color urgent: Commons.Color.urgent
    readonly property var borderSpec: Border.surfaceSpec("menu", "border", Commons.Color.menu.border, Math.max(1, Style.space(2)))
    readonly property int corner: Style.cornerRadius
    readonly property string font: Style.font.menuFamily
    function theme(name, fallback) { return (model.theme && model.theme[name]) || fallback }

    readonly property var chips: ({
        "BTN_SOUTH": ["A", theme("green", "#5f875f")], "BTN_EAST": ["B", theme("red", "#a55555")],
        "BTN_NORTH": ["X", theme("blue", "#5f7f9f")], "BTN_WEST": ["Y", theme("yellow", "#b3a043")],
        "BTN_TL": ["LB", ""], "BTN_TR": ["RB", ""], "ABS_Z": ["LT", ""], "ABS_RZ": ["RT", ""],
        "BTN_THUMBL": ["LS ⬇", ""], "BTN_THUMBR": ["RS ⬇", ""], "LSTICK": ["LS", ""], "RSTICK": ["RS", ""],
        "BTN_DPAD_UP": ["󰁝", ""], "BTN_DPAD_DOWN": ["󰁅", ""], "BTN_DPAD_LEFT": ["󰁍", ""], "BTN_DPAD_RIGHT": ["󰁔", ""],
        "BTN_SELECT": ["View", ""], "BTN_START": ["Menu", ""], "BTN_MODE": ["Xbox", ""], "KEY_RECORD": ["Share", ""]
    })
    function chipName(code) { return (chips[code] || [code])[0] }

    // де кнопка на малюнку (координати малюнка 420×300) і радіус зони кліку
    readonly property var padSpots: ({
        "LSTICK": [108, 118, 30], "BTN_THUMBL": [108, 118, 30], "RSTICK": [268, 182, 30], "BTN_THUMBR": [268, 182, 30],
        "BTN_WEST": [322, 86, 14], "BTN_NORTH": [296, 112, 14], "BTN_EAST": [348, 112, 14], "BTN_SOUTH": [322, 138, 14],
        "BTN_SELECT": [176, 112, 11], "BTN_START": [244, 112, 11], "BTN_MODE": [210, 84, 17], "KEY_RECORD": [210, 132, 8],
        "BTN_DPAD_UP": [166, 160, 9], "BTN_DPAD_DOWN": [166, 196, 9], "BTN_DPAD_LEFT": [148, 178, 9], "BTN_DPAD_RIGHT": [184, 178, 9],
        "BTN_TL": [110, 34, 12], "BTN_TR": [310, 34, 12], "ABS_Z": [110, 12, 12], "ABS_RZ": [310, 12, 12]
    })
    readonly property var clickSpots: ["LSTICK", "RSTICK", "BTN_WEST", "BTN_NORTH", "BTN_EAST", "BTN_SOUTH", "BTN_SELECT",
        "BTN_START", "BTN_MODE", "KEY_RECORD", "BTN_DPAD_UP", "BTN_DPAD_DOWN", "BTN_DPAD_LEFT", "BTN_DPAD_RIGHT",
        "BTN_TL", "BTN_TR", "ABS_Z", "ABS_RZ"]

    readonly property var layerTitles: ({ lt: tr("layer.lt"), xbox: tr("layer.xbox") })
    readonly property var roleNames: ({ cursor: tr("role.cursor"), scroll: tr("role.scroll"), off: tr("role.off") })

    // --- мова: вибрана в DeskPad, інакше та, що в Omarchy (Setup > Language) ---
    readonly property string omPath: Quickshell.env("OMARCHY_PATH") || "/usr/share/omarchy"
    readonly property string sysLang: Commons.I18n.language
    readonly property string lang: (model.prefs && model.prefs.lang) || sysLang
    readonly property string baseLang: lang.split("-")[0]
    readonly property string i18nDir: Qt.resolvedUrl("i18n").toString().replace("file://", "")
    function parseJson(raw) { try { const v = JSON.parse(raw || "{}"); return v && typeof v === "object" ? v : ({}) } catch (e) { return ({}) } }
    readonly property var enStrings: parseJson(enFile.text())
    readonly property var baseStrings: parseJson(baseFile.text())
    readonly property var langStrings: parseJson(langFile.text())
    readonly property var locales: parseJson(localesFile.text())
    readonly property var languages: Object.keys(locales).sort((a, b) =>
        (locales[a].englishName || a).localeCompare(locales[b].englishName || b))
    FileView { id: enFile; path: root.i18nDir + "/en.json"; blockLoading: true; printErrors: false }
    FileView { id: baseFile; path: root.baseLang !== root.lang && root.baseLang !== "en" ? root.i18nDir + "/" + root.baseLang + ".json" : ""; blockLoading: true; printErrors: false }
    FileView { id: langFile; path: root.lang !== "en" ? root.i18nDir + "/" + root.lang + ".json" : ""; blockLoading: true; printErrors: false }
    FileView { id: localesFile; path: root.omPath + "/default/i18n/locales.json"; blockLoading: true; printErrors: false }
    function tr(key, fallback) {
        const v = root.langStrings[key] || root.baseStrings[key] || root.enStrings[key]
        return (typeof v === "string" && v.length) ? v : (fallback !== undefined ? fallback : key)
    }
    function actionLabel(a) { return !a ? "" : (a.id === "custom" ? a.label : tr("action." + a.id, a.label)) }
    // найширший підпис серед рядків, які є зараз (Repeater, а не children: видалені рядки там ще висять якийсь час)
    function maxLabelOf(rep) {
        let m = 0
        for (let i = 0; i < rep.count; i++) { const it = rep.itemAt(i); if (it) m = Math.max(m, it.labelNeed) }
        return m
    }
    function langName(code) { const l = root.locales[code]; return l ? l.name : code }

    // --- дані ---
    function bindingOf(layer, code) { return ((model.bindings || {})[layer] || {})[code] || null }
    function layerOfModifier(code) { return code === model.layers.lt ? "lt" : (code === model.layers.xbox ? "xbox" : "") }

    function rowsFor(codes) {
        const out = []
        for (const code of codes) {
            if (code === "LSTICK" || code === "RSTICK") {
                const role = (model.sticks || {})[code] || (code === "RSTICK" ? "cursor" : "scroll")
                out.push({ layer: "stick", code: code, icon: code === "RSTICK" ? "󰆽" : "󰡏",
                           label: tr(code === "RSTICK" ? "row.rstick" : "row.lstick").arg(roleNames[role])
                                  + (code === "LSTICK" && role !== "cursor" ? tr("row.lstick.lt") : ""), empty: false })
                continue
            }
            const mod = layerOfModifier(code)
            if (mod) {
                out.push({ layer: "mod", code: code, which: mod, icon: mod === "lt" ? "󰖲" : "󰕮",
                           label: tr("row.layer").arg(chipName(code)), empty: false })
                continue
            }
            const b = bindingOf("base", code)
            if (b) out.push({ layer: "base", code: code, icon: b.icon, label: actionLabel(b), id: b.id, empty: false })
            else if (editing) out.push({ layer: "base", code: code, icon: "", label: tr("row.empty"), empty: true })
        }
        return out
    }
    // порядок — згори вниз, як кнопки на геймпаді, щоб лінії не перехрещувались
    readonly property var leftRows: rowsFor(["ABS_Z", "BTN_TL", "BTN_SELECT", "LSTICK", "BTN_THUMBL", "KEY_RECORD",
                                             "BTN_DPAD_UP", "BTN_DPAD_LEFT", "BTN_DPAD_RIGHT", "BTN_DPAD_DOWN"])
    readonly property var rightRows: rowsFor(["ABS_RZ", "BTN_TR", "BTN_MODE", "BTN_WEST", "BTN_START", "BTN_NORTH",
                                              "BTN_EAST", "BTN_SOUTH", "RSTICK", "BTN_THUMBR"])
    function layerRows(layer, forceAll) {
        const out = []
        for (const btn of (model.buttons || [])) {
            if (btn.code === model.layers[layer]) continue
            const b = bindingOf(layer, btn.code)
            if (b) out.push({ layer: layer, code: btn.code, icon: b.icon, label: actionLabel(b), id: b.id, empty: false })
            else if (editing || forceAll) out.push({ layer: layer, code: btn.code, icon: "", label: tr("row.empty"), empty: true })
        }
        return out
    }
    readonly property var ltRows: layerRows("lt", false)
    readonly property var xboxRows: layerRows("xbox", false)

    function placesOf(actionId) {
        const out = []
        for (const layer of ["base", "lt", "xbox"])
            for (const code in ((model.bindings || {})[layer] || {}))
                if (model.bindings[layer][code].id === actionId) out.push({ layer: layer, code: code })
        return out
    }
    function placeText(p) {
        return p.layer === "base" ? chipName(p.code) : chipName(model.layers[p.layer]) + "+" + chipName(p.code)
    }
    function setting(key, fallback) {
        const v = model.settings ? model.settings[key] : undefined
        return v === undefined ? fallback : parseInt(v)
    }

    readonly property string currentGroup: root.pickGroup || (model.groups || [])[0] || ""
    readonly property var shownActions: {
        const q = root.search.trim().toLowerCase()
        const list = model.catalog || []
        if (q) return list.filter(a => root.actionLabel(a).toLowerCase().indexOf(q) >= 0 || a.label.toLowerCase().indexOf(q) >= 0
                                       || root.tr("group." + a.group, a.group).toLowerCase().indexOf(q) >= 0)
        return list.filter(a => a.group === root.currentGroup)
    }

    // --- життєвий цикл ---
    function open(payloadJson) {
        root.expandedStick = ""; root.closePick(); root.message = ""; root.confirmReset = false
        reload()
        root.opened = true
        Qt.callLater(function() { keyCatcher.forceActiveFocus() })
    }
    function close() { root.opened = false; root.editing = false }
    function dismiss() {
        root.opened = false; root.editing = false
        if (root.shell && typeof root.shell.hide === "function")
            root.shell.hide((root.manifest && root.manifest.id) || "multi-man.deskpad")
    }
    function toggle() { if (root.opened) root.dismiss(); else root.open("{}") }
    function reload() { loader.running = false; loader.running = true }
    function showHint(mode) { root.hintMode = (mode === "xbox" || mode === "lt") ? mode : "none" }

    // --- запис змін через helper ---
    // записи йдуть по черзі, по одному (helper ще й тримає файлове блокування)
    property var queue: []
    function run(args) {
        if (root.busy) {   // та сама настройка вже в черзі (повзунок тягнуть) — лишаємо тільки останнє значення
            const same = q => q[0] === args[0] && q[1] === args[1] && (args[0] === "set" || args[0] === "pref")
            root.queue = root.queue.filter(q => !same(q)).concat([args]); return
        }
        root.busy = true; root.message = tr("ui.saving")
        writer.command = [root.helper].concat(args)
        writer.running = true
    }
    function runNext() {
        if (!root.queue.length) return false
        const next = root.queue[0]; root.queue = root.queue.slice(1)
        root.busy = false; root.run(next)
        return true
    }
    Process {
        id: writer
        stdout: StdioCollector {
            onStreamFinished: {
                let res = { ok: false, code: "no_answer", error: "no answer" }
                try { res = JSON.parse(text) } catch (e) {}
                root.message = res.ok ? "" : ("⚠ " + tr("err." + (res.code || "unknown"), res.error || "error"))
                if (!root.runNext()) { root.busy = false; root.reload() }
            }
        }
    }
    Process {
        id: loader
        command: [root.helper, "data"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text)
                    if (d.ok) root.model = d   // служби тут не чіпаємо: оновлення — тільки кнопкою (setup)
                } catch (e) { console.warn("deskpad: bad data", e) }
            }
        }
    }

    function setPref(name, value) {
        const p = Object.assign({}, root.model.prefs || {}); p[name] = value
        root.model = Object.assign({}, root.model, { prefs: p })
        root.run(["pref", name, typeof value === "string" ? (value || "system") : (value ? "true" : "false")])
    }
    readonly property var setupState: root.model.setup || ({ packages: true, installed: true, current: true })
    readonly property bool needsSetup: !root.setupState.packages || !root.setupState.installed
    readonly property bool needsUpdate: !root.needsSetup && root.setupState.current === false
    function doSetup() {
        if (root.setupState.packages) { root.run(["setup"]); return }
        // пакетів нема — ставимо в терміналі (там пароль), потім одразу setup
        Quickshell.execDetached(["omarchy-launch-floating-terminal-with-presentation",
            "omarchy pkg add makima-bin python-evdev && '" + root.helper + "' setup >/dev/null && echo DeskPad is ready"])
        root.dismiss()
    }
    function applySetting(key, value) { run(["set", key, String(Math.round(value))]) }

    function openPick(layer, code) {
        const b = bindingOf(layer, code)
        const cur = b ? (model.catalog || []).find(a => a.id === b.id) : null
        root.pickGroup = cur ? cur.group : ((model.groups || [])[0] || "")
        root.search = ""; root.confirm = null; keysModel.reset()
        root.navCol = cur ? 1 : 0
        root.navIndex = cur ? Math.max(0, (model.catalog || []).filter(a => a.group === cur.group).findIndex(a => a.id === cur.id)) : 0
        root.pickMode = "action"
        root.pick = { layer: layer, code: code }
        Qt.callLater(function() { searchField.focusInput() })
    }
    function openModifierPick(layer) {
        root.confirm = null
        root.navIndex = Math.max(0, (model.buttons || []).findIndex(b => b.code === model.layers[layer]))
        root.pickMode = "modifier"
        root.pick = { layer: layer, code: model.layers[layer] }
        Qt.callLater(function() { navKeys.forceActiveFocus() })
    }
    function openLangPick() {
        root.confirm = null
        const list = [""].concat(root.languages)
        root.navIndex = Math.max(0, list.indexOf((model.prefs && model.prefs.lang) || ""))
        root.pickMode = "lang"
        root.pick = { layer: "base", code: "" }
        Qt.callLater(function() { navKeys.forceActiveFocus() })
    }
    function chooseLang(code) { setPref("lang", code); closePick() }
    function closePick() {
        root.pick = null; root.confirm = null; root.search = ""
        Qt.callLater(function() { keyCatcher.forceActiveFocus() })
    }

    function chooseAction(a) {
        if (!a || !root.pick) return
        const p = root.pick
        if (a.id === "cheatsheet" && p.layer !== "base") { root.message = "⚠ " + tr("err.cheatsheet_base"); return }
        const elsewhere = placesOf(a.id).filter(x => !(x.layer === p.layer && x.code === p.code))
        if (elsewhere.length && a.id !== "cheatsheet") {
            root.confirm = {
                text: tr("confirm.move").arg(actionLabel(a)).arg(elsewhere.map(placeText).join(", ")),
                yesLabel: tr("confirm.move.yes"), yes: function() { root.run(["bind", p.layer, p.code, a.id, "move"]); root.closePick() },
                altLabel: tr("confirm.move.alt"), alt: function() { root.run(["bind", p.layer, p.code, a.id]); root.closePick() }
            }
            Qt.callLater(function() { navKeys.forceActiveFocus() })
            return
        }
        root.run(["bind", p.layer, p.code, a.id]); root.closePick()
    }
    function modifierLocked(code) {
        const layer = root.pick ? root.pick.layer : "lt"
        const b = bindingOf("base", code)
        return code === model.layers[layer === "lt" ? "xbox" : "lt"] || (!!b && b.id === "cheatsheet")
    }
    function chooseModifier(code) {
        if (!root.pick || modifierLocked(code) || code === model.layers[root.pick.layer]) return
        const layer = root.pick.layer
        const b = bindingOf("base", code)
        const go = function() { root.run(["modifier", layer, code]); root.closePick() }
        if (b) {
            root.confirm = { text: tr("confirm.mod").arg(chipName(code)).arg(actionLabel(b)).arg(chipName(model.layers[layer])),
                             yesLabel: tr("confirm.mod.yes"), yes: go, altLabel: "", alt: null }
            Qt.callLater(function() { navKeys.forceActiveFocus() })
        } else go()
    }

    // стрілки / Enter / Esc у вікні вибору (хрестовина геймпада теж шле стрілки)
    function pickKey(event) {
        const k = event.key
        if (k === Qt.Key_Escape) { if (root.confirm) root.confirm = null; else root.closePick(); event.accepted = true; return }
        if (root.confirm) {
            if (k === Qt.Key_Return || k === Qt.Key_Enter) { root.confirm.yes(); event.accepted = true }
            return
        }
        if (root.pickMode === "modifier") {
            const n = (model.buttons || []).length
            let step = 0
            if (k === Qt.Key_Left) step = -1; else if (k === Qt.Key_Right) step = 1
            else if (k === Qt.Key_Up) step = -3; else if (k === Qt.Key_Down) step = 3
            if (step) { root.navIndex = Math.max(0, Math.min(n - 1, root.navIndex + step)); event.accepted = true }
            else if (k === Qt.Key_Return || k === Qt.Key_Enter) { chooseModifier(model.buttons[root.navIndex].code); event.accepted = true }
            return
        }
        if (root.pickMode === "lang") {
            const n = root.languages.length + 1
            let step = 0
            if (k === Qt.Key_Left) step = -1; else if (k === Qt.Key_Right) step = 1
            else if (k === Qt.Key_Up) step = -4; else if (k === Qt.Key_Down) step = 4
            if (step) { root.navIndex = Math.max(0, Math.min(n - 1, root.navIndex + step)); event.accepted = true }
            else if (k === Qt.Key_Return || k === Qt.Key_Enter) { chooseLang(root.navIndex === 0 ? "" : root.languages[root.navIndex - 1]); event.accepted = true }
            return
        }
        if (root.pickMode !== "action") return
        const groups = model.groups || []
        if (k === Qt.Key_Up || k === Qt.Key_Down) {
            const d = k === Qt.Key_Up ? -1 : 1
            if (root.navCol === 0 && !root.search) {
                const gi = Math.max(0, Math.min(groups.length - 1, groups.indexOf(root.currentGroup) + d))
                root.pickGroup = groups[gi]; root.navIndex = 0
            } else {
                root.navCol = 1
                root.navIndex = Math.max(0, Math.min(root.shownActions.length - 1, root.navIndex + d))
            }
            event.accepted = true
        } else if (k === Qt.Key_Right || k === Qt.Key_Tab) {
            if (root.navCol === 0) { root.navCol = 1; root.navIndex = 0; event.accepted = true }
        } else if (k === Qt.Key_Left) {
            if (!root.search && root.navCol === 1) { root.navCol = 0; event.accepted = true }
        } else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
            if (root.navCol === 0 && !root.search) { root.navCol = 1; root.navIndex = 0 }
            else chooseAction(root.shownActions[root.navIndex])
            event.accepted = true
        }
    }

    // --- запис своєї комбінації ---
    QtObject {
        id: keysModel
        property bool ctrl: false
        property bool shift: false
        property bool alt: false
        property bool sup: false
        property int scancode: 0
        property string keyText: ""
        property bool listening: false
        function reset() { ctrl = shift = alt = sup = false; scancode = 0; keyText = ""; listening = false }
        function value() {
            const m = []
            if (ctrl) m.push("KEY_LEFTCTRL"); if (shift) m.push("KEY_LEFTSHIFT")
            if (alt) m.push("KEY_LEFTALT"); if (sup) m.push("KEY_LEFTMETA")
            return m.concat([String(scancode)]).join("+")
        }
        function text() {
            const m = []
            if (sup) m.push("Super"); if (ctrl) m.push("Ctrl"); if (alt) m.push("Alt"); if (shift) m.push("Shift")
            return m.concat([keyText || "?"]).join("+")
        }
    }
    readonly property var usKeys: ({ 2: "1", 3: "2", 4: "3", 5: "4", 6: "5", 7: "6", 8: "7", 9: "8", 10: "9", 11: "0", 12: "-", 13: "=",
        14: "Backspace", 15: "Tab", 16: "Q", 17: "W", 18: "E", 19: "R", 20: "T", 21: "Y", 22: "U", 23: "I", 24: "O", 25: "P",
        26: "[", 27: "]", 28: "Enter", 30: "A", 31: "S", 32: "D", 33: "F", 34: "G", 35: "H", 36: "J", 37: "K", 38: "L", 39: ";",
        40: "'", 41: "`", 43: "\\", 44: "Z", 45: "X", 46: "C", 47: "V", 48: "B", 49: "N", 50: "M", 51: ",", 52: ".", 53: "/",
        57: "Space", 1: "Esc", 59: "F1", 60: "F2", 61: "F3", 62: "F4", 63: "F5", 64: "F6", 65: "F7", 66: "F8", 67: "F9", 68: "F10",
        87: "F11", 88: "F12", 102: "Home", 103: "↑", 104: "PgUp", 105: "←", 106: "→", 107: "End", 108: "↓", 109: "PgDn",
        110: "Insert", 111: "Delete", 99: "Print" })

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

    // логотип: ромб (повернутий квадрат) з геймпадом
    component Logo: Item {
        id: logo
        property real size: Style.space(46)
        width: size; height: size
        Rectangle {
            anchors.centerIn: parent
            width: logo.size * 0.72; height: width
            rotation: 45
            radius: root.corner
            color: root.accent
        }
        Text {
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: "󰊴"
            color: root.bg
            font.family: root.font
            font.pixelSize: logo.size * 0.62
        }
    }

    component Btn: Rectangle {
        id: btn
        property string text
        property bool primary: false
        property bool danger: false
        property bool enabledBtn: true
        signal clicked()
        implicitWidth: btnText.implicitWidth + Style.space(24)
        implicitHeight: Style.space(30)
        radius: root.corner
        opacity: enabledBtn ? 1 : 0.4
        color: primary ? root.accent : (btnArea.containsMouse && enabledBtn ? root.subtle : "transparent")
        border.width: 1
        border.color: danger ? root.urgent : root.accent
        Text {
            id: btnText
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: btn.text
            color: btn.primary ? root.bg : (btn.danger ? root.urgent : root.fg)
            font.family: root.font
            font.pixelSize: Style.font.body
            font.bold: btn.primary
        }
        MouseArea {
            id: btnArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: btn.enabledBtn ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: if (btn.enabledBtn && !root.busy) btn.clicked()
        }
    }

    component BindRow: Rectangle {
        id: rowItem
        property var entry
        property bool mirrored: false
        property real labelWidth: 0
        readonly property real labelNeed: lbl.implicitWidth
        readonly property bool isStick: entry.layer === "stick"
        readonly property bool isMod: entry.layer === "mod"
        readonly property bool editable: root.editing && !isStick
        readonly property bool clickable: editable || isStick
        readonly property bool active: !!root.pick && root.pick.layer === entry.layer && root.pick.code === entry.code
        implicitWidth: inner.implicitWidth + Style.space(10)
        implicitHeight: Style.space(28)
        radius: root.corner
        color: active ? Util.alpha(root.accent, 0.25) : (clickable && rowArea.containsMouse ? root.subtle : "transparent")
        Row {
            id: inner
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: rowItem.mirrored ? undefined : parent.left
            anchors.right: rowItem.mirrored ? parent.right : undefined
            anchors.leftMargin: Style.space(5); anchors.rightMargin: Style.space(5)
            spacing: Style.spacing.lg
            layoutDirection: rowItem.mirrored ? Qt.RightToLeft : Qt.LeftToRight
            Item {
                width: Style.space(62); height: Style.space(26)
                Chip {
                    key: rowItem.entry.code
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: rowItem.mirrored ? undefined : parent.left
                    anchors.right: rowItem.mirrored ? parent.right : undefined
                }
            }
            Text {
                textFormat: Text.PlainText
                text: rowItem.entry.icon
                color: root.accent
                font.family: root.font
                font.pixelSize: Style.font.iconLarge
                width: Style.space(20)
                horizontalAlignment: Text.AlignHCenter
                anchors.verticalCenter: parent.verticalCenter
            }
            Label {
                id: lbl
                width: Math.max(implicitWidth, rowItem.labelWidth)
                horizontalAlignment: rowItem.mirrored ? Text.AlignRight : Text.AlignLeft
                text: rowItem.entry.label
                anchors.verticalCenter: parent.verticalCenter
                color: rowItem.entry.empty ? root.muted : ((rowItem.isStick && root.expandedStick === rowItem.entry.code) ? root.accent : root.fg)
                font.italic: rowItem.entry.empty
            }
            Text {   // однакове місце в кінці: ✎ у режимі редагування, ⚙ у стіка
                textFormat: Text.PlainText
                text: rowItem.isStick ? "󰒓" : (rowItem.editable ? "✎" : "")
                color: rowItem.isStick ? root.fg : root.accent
                font.family: root.font
                font.pixelSize: Style.font.title
                width: Style.space(18)
                horizontalAlignment: Text.AlignHCenter
                anchors.verticalCenter: parent.verticalCenter
            }
        }
        MouseArea {
            id: rowArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: rowItem.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
            onContainsMouseChanged: root.hotCode = containsMouse ? rowItem.entry.code : (root.hotCode === rowItem.entry.code ? "" : root.hotCode)
            onClicked: {
                if (!rowItem.clickable || root.busy) return
                if (rowItem.isStick) root.expandedStick = root.expandedStick === rowItem.entry.code ? "" : rowItem.entry.code
                else if (rowItem.isMod) root.openModifierPick(rowItem.entry.which)
                else root.openPick(rowItem.entry.layer, rowItem.entry.code)
            }
        }
    }

    component LayerTitle: Row {
        id: lt
        property string which
        spacing: Style.spacing.lg
        Item {
            implicitWidth: titleChip.implicitWidth + (root.editing ? Style.space(26) : 0)
            implicitHeight: titleChip.implicitHeight
            anchors.verticalCenter: parent.verticalCenter
            Chip { id: titleChip; key: root.model.layers[lt.which] }
            Text {
                visible: root.editing
                anchors.left: titleChip.right; anchors.leftMargin: Style.space(6)
                anchors.verticalCenter: titleChip.verticalCenter
                text: "✎"; color: root.accent
                font.family: root.font; font.pixelSize: Style.font.title
            }
            MouseArea {
                anchors.fill: parent
                enabled: root.editing
                cursorShape: Qt.PointingHandCursor
                onClicked: if (!root.busy) root.openModifierPick(lt.which)
            }
        }
        Label {
            text: root.tr("layer.title").arg(root.chipName(root.model.layers[lt.which])).arg(root.layerTitles[lt.which])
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
        property bool inverted: false        // для швидкості: менше число = швидше
        property real raw
        spacing: Style.spacing.sm
        width: Style.space(220)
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

    component Field: Rectangle {
        id: field
        property alias text: input.text
        property string placeholder
        property var keyHandler: null
        function focusInput() { input.forceActiveFocus() }
        implicitWidth: Style.space(420)
        implicitHeight: Style.space(32)
        radius: root.corner
        color: "transparent"
        border.width: 1
        border.color: input.activeFocus ? root.accent : Util.alpha(root.accent, 0.5)
        TextInput {
            id: input
            anchors.fill: parent
            anchors.leftMargin: Style.space(10); anchors.rightMargin: Style.space(10)
            verticalAlignment: TextInput.AlignVCenter
            color: root.fg
            font.family: root.font
            font.pixelSize: Style.font.title
            clip: true
            selectByMouse: true
            Keys.onPressed: function(event) { if (field.keyHandler) field.keyHandler(event) }
        }
        Text {
            visible: input.text === ""
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left; anchors.leftMargin: Style.space(10)
            textFormat: Text.PlainText
            text: field.placeholder
            color: root.muted
            font.family: root.font
            font.pixelSize: Style.font.title
        }
    }

    // --- вікно ---
    OverlayWindow {
        id: panel
        shown: root.opened
        WlrLayershell.namespace: "deskpad"

        Rectangle { anchors.fill: parent; color: root.scrim }
        MouseArea { anchors.fill: parent; onClicked: { if (root.pick) root.closePick(); else root.dismiss() } }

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
                    if (root.pick) { root.pickKey(event); return }   // вікно вибору відкрите, а фокус тут — віддаємо йому
                    if (event.key === Qt.Key_Escape) { root.dismiss(); event.accepted = true }
                }
            }

            Column {
                id: content
                anchors.centerIn: parent
                spacing: Style.spacing.huge
                // ширина — з самого вмісту; рядки з width: content.width її не розпирають (інакше картка не звужується назад)
                width: Math.max(topArea.width, layersRow.implicitWidth, hintItem.implicitWidth,
                                headerRow.implicitWidth + headerButtons.implicitWidth + Style.space(40))

                // Заголовок
                Item {
                    width: content.width
                    height: Math.max(headerRow.implicitHeight, headerButtons.implicitHeight)
                    Row {
                        id: headerRow
                        spacing: Style.spacing.xxl
                        anchors.verticalCenter: parent.verticalCenter
                        Logo { anchors.verticalCenter: parent.verticalCenter }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            Label { text: "DeskPad"; font.pixelSize: Style.font.display; font.bold: true }
                            Label {
                                text: root.editing
                                    ? root.tr("ui.subtitle.editing")
                                    : (root.model.active
                                        ? root.tr("ui.subtitle")
                                        : root.tr("ui.subtitle.game"))
                                color: root.editing ? root.accent : (root.model.active ? root.muted : root.accent)
                                font.pixelSize: Style.font.body
                            }
                        }
                    }
                    Row {
                        id: headerButtons
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Style.spacing.lg
                        Label {
                            visible: root.message !== ""
                            text: root.message
                            color: root.message.indexOf("⚠") === 0 ? root.urgent : root.muted
                            font.pixelSize: Style.font.body
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Btn {
                            visible: root.editing && !root.confirmReset
                            text: root.tr("ui.reset")
                            danger: true
                            onClicked: root.confirmReset = true
                        }
                        Label { visible: root.confirmReset; text: root.tr("ui.reset.ask"); anchors.verticalCenter: parent.verticalCenter }
                        Btn {
                            visible: root.confirmReset
                            text: root.tr("ui.reset.yes")
                            danger: true
                            onClicked: { root.confirmReset = false; root.closePick(); root.run(["reset"]) }
                        }
                        Btn { visible: root.confirmReset; text: root.tr("ui.no"); onClicked: root.confirmReset = false }
                        Btn {
                            text: "󰗊  " + root.langName(root.lang)
                            onClicked: root.openLangPick()
                        }
                        Btn {
                            text: root.editing ? "✓ " + root.tr("ui.done") : "✎ " + root.tr("ui.edit")
                            primary: root.editing
                            onClicked: { root.editing = !root.editing; root.closePick(); root.confirmReset = false }
                        }
                    }
                }

                BorderSurface {   // служби геймпада ще не встановлені
                    visible: root.needsSetup || root.needsUpdate
                    width: content.width
                    height: setupRow.implicitHeight + Style.spacing.xxl * 2
                    radius: root.corner
                    color: Util.alpha(root.accent, 0.12)
                    Row {
                        id: setupRow
                        anchors.centerIn: parent
                        spacing: Style.spacing.xxl
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            text: !root.setupState.packages ? root.tr("setup.textPackages")
                                : root.needsUpdate ? root.tr((root.setupState.modified || []).length ? "setup.textUpdateModified" : "setup.textUpdate")
                                : root.tr("setup.text")
                        }
                        Btn {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.tr(!root.setupState.packages ? "setup.buttonPackages" : root.needsUpdate ? "setup.buttonUpdate" : "setup.button")
                            onClicked: root.doSetup()
                        }
                    }
                }
                Rectangle { width: content.width; height: 1; color: root.subtle }

                // Кнопки навколо малюнка: обидві колонки однакової ширини — малюнок по центру
                Item {
                    id: topArea
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: padRow.implicitWidth
                    height: padRow.implicitHeight
                    readonly property real colWidth: Math.max(leftCol.implicitWidth, rightCol.implicitWidth)

                    Row {
                        id: padRow
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: Style.space(44)
                        Column {
                            id: leftCol
                            width: topArea.colWidth
                            spacing: Style.spacing.xs
                            anchors.verticalCenter: parent.verticalCenter
                            property real maxLabel: root.maxLabelOf(leftRep)
                            Repeater {
                                id: leftRep
                                model: root.leftRows
                                delegate: BindRow { entry: modelData; mirrored: true; labelWidth: leftCol.maxLabel; anchors.right: parent ? parent.right : undefined }
                            }
                        }

                        Item {
                            id: padBox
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
                            // Клік по кнопці на малюнку
                            Repeater {
                                model: root.clickSpots
                                delegate: MouseArea {
                                    readonly property real k: pad.width / 420
                                    readonly property var spot: root.padSpots[modelData]
                                    readonly property bool stick: modelData === "LSTICK" || modelData === "RSTICK"
                                    x: (spot[0] - spot[2]) * k; y: (spot[1] - spot[2]) * k
                                    width: spot[2] * 2 * k; height: width
                                    enabled: stick || root.editing
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onContainsMouseChanged: root.hotCode = containsMouse ? modelData : (root.hotCode === modelData ? "" : root.hotCode)
                                    onClicked: {
                                        if (root.busy) return
                                        if (stick) { root.expandedStick = root.expandedStick === modelData ? "" : modelData; return }
                                        const mod = root.layerOfModifier(modelData)
                                        if (mod) root.openModifierPick(mod); else root.openPick("base", modelData)
                                    }
                                }
                            }
                        }

                        Column {
                            id: rightCol
                            width: topArea.colWidth
                            spacing: Style.spacing.xs
                            anchors.verticalCenter: parent.verticalCenter
                            property real maxLabel: root.maxLabelOf(rightRep)
                            Repeater {
                                id: rightRep
                                model: root.rightRows
                                delegate: BindRow { entry: modelData; labelWidth: rightCol.maxLabel }
                            }
                        }
                    }

                    // лінії від підписів до кнопок на малюнку
                    Canvas {
                        id: lines
                        anchors.fill: parent
                        z: 2
                        property color line: root.accent
                        property string hot: root.hotCode
                        onHotChanged: requestPaint()
                        onWidthChanged: repaintTimer.kick()
                        onHeightChanged: repaintTimer.kick()
                        onPaint: {
                            const ctx = getContext("2d")
                            ctx.reset()
                            const k = padBox.width / 420
                            const draw = (rep, leftSide) => {
                                for (let i = 0; i < rep.count; i++) {
                                    const it = rep.itemAt(i)
                                    if (!it || !it.entry) continue
                                    const spot = root.padSpots[it.entry.code]
                                    if (!spot) continue
                                    const hot = root.hotCode === it.entry.code
                                    const a = it.mapToItem(lines, leftSide ? it.width + Style.space(4) : -Style.space(4), it.height / 2)
                                    const b = padBox.mapToItem(lines, spot[0] * k, spot[1] * k)
                                    const edge = padBox.mapToItem(lines, leftSide ? 0 : padBox.width, 0).x
                                    ctx.strokeStyle = Util.alpha(line, hot ? 0.95 : 0.28)
                                    ctx.fillStyle = ctx.strokeStyle
                                    ctx.lineWidth = hot ? 2 : 1
                                    ctx.beginPath(); ctx.moveTo(a.x, a.y); ctx.lineTo(edge, a.y); ctx.lineTo(b.x, b.y); ctx.stroke()
                                    ctx.beginPath(); ctx.arc(b.x, b.y, hot ? 3.5 : 2.5, 0, Math.PI * 2); ctx.fill()
                                }
                            }
                            draw(leftRep, true)
                            draw(rightRep, false)
                        }
                        Timer {   // кілька разів, поки рядки стають на місце
                            id: repaintTimer
                            property int left: 0
                            interval: 70
                            function kick() { left = 6; restart() }
                            onTriggered: { lines.requestPaint(); if (--left > 0) restart() }
                        }
                        Connections {
                            target: padRow
                            function onImplicitWidthChanged() { repaintTimer.kick() }
                            function onImplicitHeightChanged() { repaintTimer.kick() }
                        }
                        Connections {
                            target: root
                            function onModelChanged() { repaintTimer.kick() }
                            function onEditingChanged() { repaintTimer.kick() }
                            function onOpenedChanged() { repaintTimer.kick() }
                        }
                    }
                }

                // Налаштування стіка
                BorderSurface {
                    visible: root.expandedStick !== ""
                    width: content.width
                    height: stickRow.implicitHeight + Style.spacing.xxl * 2
                    radius: root.corner
                    color: root.subtle
                    Row {
                        id: stickRow
                        anchors.centerIn: parent
                        spacing: Style.space(34)
                        readonly property string s: root.expandedStick
                        Chip { key: stickRow.s || "RSTICK"; anchors.verticalCenter: parent.verticalCenter }
                        Row {
                            spacing: Style.spacing.md
                            anchors.verticalCenter: parent.verticalCenter
                            Repeater {
                                model: ["cursor", "scroll", "off"]
                                delegate: Btn {
                                    text: root.roleNames[modelData]
                                    primary: ((root.model.sticks || {})[stickRow.s] || "") === modelData
                                    onClicked: root.run(["stick", stickRow.s, modelData])
                                }
                            }
                        }
                        SettingSlider {
                            title: root.tr("stick.speed")
                            settingKey: stickRow.s + "_SENSITIVITY"
                            minimum: 1; maximum: 40; inverted: true
                            raw: root.setting(stickRow.s + "_SENSITIVITY", 12)
                        }
                        SettingSlider {
                            title: root.tr("stick.deadzone")
                            settingKey: stickRow.s + "_DEADZONE"
                            minimum: 0; maximum: 60
                            raw: root.setting(stickRow.s + "_DEADZONE", 8)
                        }
                    }
                }

                Rectangle { width: content.width; height: 1; color: root.subtle }

                // Шари: по колонках згори вниз — A B X Y LB RB … потім хрестовина, View, Menu
                Row {
                    id: layersRow
                    spacing: Style.space(50)
                    Column {
                        spacing: Style.spacing.xs
                        LayerTitle { which: "lt" }
                        Grid {
                            id: ltGrid
                            flow: Grid.TopToBottom
                            rows: root.editing ? Math.max(1, Math.ceil(root.ltRows.length / 2)) : Math.max(1, root.ltRows.length)
                            columnSpacing: Style.space(20)
                            property real maxLabel: root.maxLabelOf(ltRep)
                            Repeater { id: ltRep; model: root.ltRows; delegate: BindRow { entry: modelData; labelWidth: ltGrid.maxLabel } }
                        }
                    }
                    Column {
                        spacing: Style.spacing.xs
                        LayerTitle { which: "xbox" }
                        Grid {
                            id: xboxGrid
                            flow: Grid.TopToBottom
                            rows: Math.max(1, Math.ceil(root.xboxRows.length / 2))
                            columnSpacing: Style.space(20)
                            property real maxLabel: root.maxLabelOf(xboxRep)
                            Repeater { id: xboxRep; model: root.xboxRows; delegate: BindRow { entry: modelData; labelWidth: xboxGrid.maxLabel } }
                        }
                    }
                }

                Item {
                    id: hintItem
                    implicitWidth: hintRow.implicitWidth
                    implicitHeight: hintRow.implicitHeight
                    Row {
                        id: hintRow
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
                            text: root.tr("ui.hintToggle").arg(root.chipName(root.model.layers.xbox)).arg(root.chipName(root.model.layers.lt))
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.setPref("hint", !root.hintEnabled)
                    }
                }
            }

            // ---------------- вікно вибору (дія / кнопка шару) ----------------
            Rectangle {
                anchors.fill: parent
                visible: opacity > 0
                opacity: root.pick !== null ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }
                color: Util.alpha(root.bg, 0.6)
                MouseArea { anchors.fill: parent; onClicked: root.closePick() }
            }

            BorderSurface {
                id: picker
                visible: opacity > 0
                opacity: root.pick !== null ? 1 : 0
                scale: root.pick !== null ? 1 : 0.97
                Behavior on opacity { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: Style.duration(140); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }
                anchors.centerIn: parent
                width: Style.space(780)
                height: pickCol.implicitHeight + Style.spacing.panelPadding * 2
                radius: root.corner
                color: root.bg
                borderSpec: root.borderSpec
                MouseArea { anchors.fill: parent; onClicked: {} }

                Item {   // клавіші, коли поле пошуку не у фокусі (вибір шару, підтвердження)
                    id: navKeys
                    Keys.onPressed: function(event) { root.pickKey(event) }
                }

                Column {
                    id: pickCol
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                    anchors.margins: Style.spacing.panelPadding
                    spacing: Style.spacing.xl

                    Row {
                        spacing: Style.spacing.lg
                        Chip {
                            visible: !!root.pick && root.pick.layer !== "base" && root.pickMode !== "modifier"
                            key: root.pick ? (root.model.layers[root.pick.layer] || "") : ""
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Label {
                            visible: !!root.pick && root.pick.layer !== "base" && root.pickMode !== "modifier"
                            text: "+"; anchors.verticalCenter: parent.verticalCenter
                        }
                        Chip { visible: root.pickMode !== "lang"; key: root.pick ? root.pick.code : ""; anchors.verticalCenter: parent.verticalCenter }
                        Label {
                            text: root.pickMode === "modifier" ? root.tr("pick.title.modifier")
                                : root.pickMode === "keys" ? root.tr("pick.title.keys")
                                : root.pickMode === "command" ? root.tr("pick.title.command")
                                : root.pickMode === "lang" ? root.tr("lang.title")
                                : root.tr("pick.title.action")
                            font.pixelSize: Style.font.heading
                            font.bold: true
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    // підтвердження
                    BorderSurface {
                        visible: root.confirm !== null
                        width: parent.width
                        height: confirmCol.implicitHeight + Style.spacing.xl * 2
                        radius: root.corner
                        color: root.subtle
                        Column {
                            id: confirmCol
                            anchors.centerIn: parent
                            width: parent.width - Style.spacing.xl * 2
                            spacing: Style.spacing.lg
                            Label { text: root.confirm ? root.confirm.text : ""; width: parent.width; wrapMode: Text.WordWrap }
                            Row {
                                spacing: Style.spacing.lg
                                Btn { text: root.confirm ? root.confirm.yesLabel + "  ⏎" : ""; primary: true; onClicked: root.confirm.yes() }
                                Btn {
                                    visible: !!root.confirm && !!root.confirm.alt
                                    text: root.confirm ? root.confirm.altLabel : ""
                                    onClicked: root.confirm.alt()
                                }
                                Btn { text: root.tr("ui.cancel"); onClicked: root.confirm = null }
                            }
                        }
                    }

                    // --- вибір дії ---
                    Item {
                        visible: root.pickMode === "action" && root.confirm === null
                        width: parent.width
                        height: visible ? Style.space(420) : 0

                        Field {
                            id: searchField
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                            placeholder: "󰍉  " + root.tr("pick.search")
                            keyHandler: root.pickKey
                            onTextChanged: { root.search = text; if (text) { root.navCol = 1; root.navIndex = 0 } }
                        }
                        Connections {
                            target: root
                            function onPickChanged() { if (root.pick) searchField.text = "" }
                        }
                        ListView {
                            id: groupList
                            anchors.top: searchField.bottom; anchors.topMargin: Style.spacing.lg
                            anchors.left: parent.left; anchors.bottom: parent.bottom
                            width: Style.space(190)
                            clip: true
                            model: root.model.groups || []
                            delegate: Rectangle {
                                id: gRow
                                width: groupList.width; height: Style.space(30)
                                radius: root.corner
                                readonly property bool sel: !root.search && root.currentGroup === modelData
                                color: sel ? Util.alpha(root.accent, root.navCol === 0 ? 0.4 : 0.18) : (gArea.containsMouse ? root.subtle : "transparent")
                                border.width: sel && root.navCol === 0 ? 1 : 0
                                border.color: root.accent
                                Label {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left; anchors.leftMargin: Style.space(10)
                                    text: root.tr("group." + modelData, modelData)
                                    color: gRow.sel ? root.accent : root.fg
                                }
                                MouseArea {
                                    id: gArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { searchField.text = ""; root.pickGroup = modelData; root.navCol = 0; root.navIndex = 0; searchField.focusInput() }
                                }
                            }
                        }
                        ListView {
                            id: actionList
                            anchors.top: searchField.bottom; anchors.topMargin: Style.spacing.lg
                            anchors.left: groupList.right; anchors.leftMargin: Style.spacing.lg
                            anchors.right: parent.right; anchors.bottom: parent.bottom
                            clip: true
                            model: root.shownActions
                            currentIndex: root.navIndex
                            onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
                            delegate: Rectangle {
                                id: aRow
                                width: actionList.width; height: Style.space(32)
                                radius: root.corner
                                readonly property var cur: root.pick ? root.bindingOf(root.pick.layer, root.pick.code) : null
                                readonly property bool isCurrent: !!cur && cur.id === modelData.id
                                readonly property bool focused: root.navCol === 1 && index === root.navIndex
                                readonly property var where: root.placesOf(modelData.id)
                                    .filter(p => !(root.pick && p.layer === root.pick.layer && p.code === root.pick.code))
                                color: focused ? Util.alpha(root.accent, 0.4) : (isCurrent ? Util.alpha(root.accent, 0.18) : (aArea.containsMouse ? root.subtle : "transparent"))
                                border.width: focused ? 1 : 0
                                border.color: root.accent
                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left; anchors.leftMargin: Style.space(10)
                                    spacing: Style.spacing.lg
                                    Text {
                                        textFormat: Text.PlainText
                                        text: modelData.icon; color: root.accent
                                        font.family: root.font; font.pixelSize: Style.font.iconLarge
                                        width: Style.space(20); horizontalAlignment: Text.AlignHCenter
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    Label { text: root.actionLabel(modelData) + (aRow.isCurrent ? "  ✓" : ""); anchors.verticalCenter: parent.verticalCenter }
                                    Label {
                                        visible: aRow.where.length > 0
                                        text: root.tr("pick.already").arg(aRow.where.map(root.placeText).join(", "))
                                        color: root.muted; font.pixelSize: Style.font.body
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    Label {
                                        visible: !!root.search
                                        text: "· " + root.tr("group." + modelData.group, modelData.group)
                                        color: root.muted; font.pixelSize: Style.font.body
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                                MouseArea {
                                    id: aArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (!root.busy) root.chooseAction(modelData)
                                }
                            }
                        }
                    }

                    // --- вибір кнопки шару ---
                    Grid {
                        visible: root.pickMode === "modifier" && root.confirm === null
                        columns: 3
                        columnSpacing: Style.spacing.lg
                        rowSpacing: Style.spacing.lg
                        Repeater {
                            model: root.model.buttons || []
                            delegate: Rectangle {
                                id: mCell
                                readonly property string code: modelData.code
                                readonly property string which: root.pick ? root.pick.layer : "lt"
                                readonly property bool isCurrent: code === root.model.layers[which]
                                readonly property bool otherLayer: code === root.model.layers[which === "lt" ? "xbox" : "lt"]
                                readonly property var b: root.bindingOf("base", code)
                                readonly property bool locked: root.modifierLocked(code)
                                readonly property bool focused: index === root.navIndex
                                width: Style.space(238); height: Style.space(34)
                                radius: root.corner
                                opacity: locked ? 0.45 : 1
                                color: focused ? Util.alpha(root.accent, 0.4) : (isCurrent ? Util.alpha(root.accent, 0.18) : (mArea.containsMouse && !locked ? root.subtle : "transparent"))
                                border.width: 1
                                border.color: Util.alpha(root.accent, focused || isCurrent ? 1 : 0.3)
                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left; anchors.leftMargin: Style.space(6)
                                    spacing: Style.spacing.md
                                    Chip { key: mCell.code; anchors.verticalCenter: parent.verticalCenter }
                                    Label {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: Style.space(170); elide: Text.ElideRight
                                        font.pixelSize: Style.font.body
                                        color: mCell.b && !mCell.isCurrent ? root.muted : root.accent
                                        text: mCell.isCurrent ? root.tr("mod.current")
                                            : mCell.otherLayer ? root.tr("mod.otherLayer")
                                            : mCell.b ? (mCell.b.id === "cheatsheet" ? root.tr("mod.cheatsheet") : root.actionLabel(mCell.b))
                                            : root.tr("mod.free")
                                    }
                                }
                                MouseArea {
                                    id: mArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: mCell.locked || mCell.isCurrent ? Qt.ArrowCursor : Qt.PointingHandCursor
                                    onClicked: if (!root.busy) root.chooseModifier(mCell.code)
                                }
                            }
                        }
                    }

                    // --- вибір мови ---
                    Grid {
                        visible: root.pickMode === "lang"
                        columns: 4
                        columnSpacing: Style.spacing.md
                        rowSpacing: Style.spacing.md
                        Repeater {
                            model: [""].concat(root.languages)
                            delegate: Rectangle {
                                id: lCell
                                readonly property bool chosen: ((root.model.prefs && root.model.prefs.lang) || "") === modelData
                                readonly property bool focused: index === root.navIndex
                                width: (pickCol.width - Style.spacing.md * 3) / 4; height: Style.space(30)
                                radius: root.corner
                                color: focused ? Util.alpha(root.accent, 0.4) : (chosen ? Util.alpha(root.accent, 0.18) : (lArea.containsMouse ? root.subtle : "transparent"))
                                border.width: 1
                                border.color: Util.alpha(root.accent, focused || chosen ? 1 : 0.3)
                                Label {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left; anchors.leftMargin: Style.space(10)
                                    width: parent.width - Style.space(20); elide: Text.ElideRight
                                    horizontalAlignment: Text.AlignLeft
                                    font.pixelSize: Style.font.body
                                    color: lCell.chosen ? root.accent : root.fg
                                    text: modelData === "" ? root.tr("lang.system").arg(root.langName(root.sysLang)) : root.langName(modelData)
                                }
                                MouseArea { id: lArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.chooseLang(modelData) }
                            }
                        }
                    }
                    Row {
                        visible: root.pickMode === "lang"
                        Btn { text: root.tr("ui.cancel"); onClicked: root.closePick() }
                    }

                    // --- своя комбінація ---
                    Column {
                        visible: root.pickMode === "keys"
                        width: parent.width
                        spacing: Style.spacing.lg
                        Label { text: root.tr("keys.modifiers"); color: root.muted; font.pixelSize: Style.font.body }
                        Row {
                            spacing: Style.spacing.md
                            Btn { text: "Ctrl"; primary: keysModel.ctrl; onClicked: keysModel.ctrl = !keysModel.ctrl }
                            Btn { text: "Shift"; primary: keysModel.shift; onClicked: keysModel.shift = !keysModel.shift }
                            Btn { text: "Alt"; primary: keysModel.alt; onClicked: keysModel.alt = !keysModel.alt }
                            Btn { text: "Super"; primary: keysModel.sup; onClicked: keysModel.sup = !keysModel.sup }
                        }
                        Row {
                            spacing: Style.spacing.lg
                            Btn {
                                text: keysModel.listening ? root.tr("keys.listen") : (keysModel.scancode ? root.tr("keys.key").arg(keysModel.keyText) : root.tr("keys.choose"))
                                primary: keysModel.listening
                                onClicked: { keysModel.listening = true; keyGrab.forceActiveFocus() }
                            }
                            Label { text: "→  " + keysModel.text(); anchors.verticalCenter: parent.verticalCenter; color: root.accent }
                        }
                        Item {
                            id: keyGrab
                            width: 1; height: 1
                            Keys.onPressed: function(event) {
                                if (!keysModel.listening) return
                                const sc = event.nativeScanCode - 8
                                if (sc <= 0 || [29, 42, 54, 56, 97, 100, 125, 126].indexOf(sc) >= 0) return  // самі модифікатори
                                keysModel.scancode = sc
                                keysModel.keyText = root.usKeys[sc] || (event.text ? event.text.toUpperCase() : "#" + sc)
                                keysModel.listening = false
                                event.accepted = true
                            }
                        }
                        Field { id: keysLabel; placeholder: root.tr("ui.labelOptional") }
                        Row {
                            spacing: Style.spacing.lg
                            Btn {
                                text: root.tr("ui.save"); primary: true; enabledBtn: keysModel.scancode > 0
                                onClicked: {
                                    root.run(["custom", root.pick.layer, root.pick.code, "keys", keysModel.value(), keysLabel.text || keysModel.text()])
                                    keysLabel.text = ""; root.closePick()
                                }
                            }
                            Btn { text: root.tr("ui.back"); onClicked: { root.pickMode = "action"; searchField.focusInput() } }
                        }
                    }

                    // --- своя команда ---
                    Column {
                        visible: root.pickMode === "command"
                        width: parent.width
                        spacing: Style.spacing.lg
                        Field { id: cmdField; width: parent.width; placeholder: root.tr("cmd.placeholder") }
                        Field { id: cmdLabel; width: parent.width; placeholder: root.tr("ui.labelOptional") }
                        Row {
                            spacing: Style.spacing.lg
                            Btn {
                                text: root.tr("ui.save"); primary: true; enabledBtn: cmdField.text.trim() !== ""
                                onClicked: {
                                    root.run(["custom", root.pick.layer, root.pick.code, "command", cmdField.text.trim(), cmdLabel.text || cmdField.text.trim()])
                                    cmdField.text = ""; cmdLabel.text = ""; root.closePick()
                                }
                            }
                            Btn { text: root.tr("ui.back"); onClicked: { root.pickMode = "action"; searchField.focusInput() } }
                        }
                    }

                    // нижні кнопки
                    Row {
                        id: pickFooter
                        visible: root.pickMode === "action" && root.confirm === null
                        spacing: Style.spacing.lg
                        readonly property var cur: root.pick ? root.bindingOf(root.pick.layer, root.pick.code) : null
                        Btn {
                            text: root.tr("pick.clear")
                            danger: true
                            enabledBtn: !!pickFooter.cur && pickFooter.cur.id !== "cheatsheet"
                            onClicked: { root.run(["unbind", root.pick.layer, root.pick.code]); root.closePick() }
                        }
                        Btn { text: root.tr("pick.customKeys"); onClicked: { keysModel.reset(); root.pickMode = "keys" } }
                        Btn { text: root.tr("pick.customCommand"); onClicked: { root.pickMode = "command"; cmdField.focusInput() } }
                        Btn { text: root.tr("ui.cancel"); onClicked: root.closePick() }
                        Label {
                            visible: !!pickFooter.cur && pickFooter.cur.id === "cheatsheet"
                            text: root.tr("pick.cheatsheetLocked")
                            color: root.muted; font.pixelSize: Style.font.body
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                    Row {
                        visible: root.pickMode === "modifier" && root.confirm === null
                        spacing: Style.spacing.lg
                        Btn { text: root.tr("ui.cancel"); onClicked: root.closePick() }
                        Label {
                            text: root.tr("pick.modifierHelp")
                            color: root.muted; font.pixelSize: Style.font.body
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }
            }
        }
    }

    // --- підказка внизу, поки тримаєш кнопку шару ---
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

        readonly property var entries: root.hintMode === "lt" ? root.layerRows("lt", false) : root.layerRows("xbox", false)
        readonly property string modCode: root.model.layers[root.hintMode === "lt" ? "lt" : "xbox"] || "BTN_MODE"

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
                Row { spacing: Style.spacing.lg; Chip { key: hintWindow.modCode } Label { text: "+" } }
                Repeater {
                    model: hintWindow.entries
                    delegate: Row {
                        spacing: Style.spacing.md
                        Chip { key: modelData.code }
                        Label { text: modelData.label.replace(/ \(.*\)$/, ""); font.pixelSize: Style.font.subtitle }
                    }
                }
            }
            Flow {
                id: hintFlow
                anchors.centerIn: parent
                width: Math.min(measure.implicitWidth, (hintWindow.screen ? hintWindow.screen.width : 1920) - Style.space(80))
                spacing: Style.space(18)
                Row {
                    spacing: Style.spacing.lg
                    Chip { key: hintWindow.modCode; anchors.verticalCenter: parent.verticalCenter }
                    Label { text: "+"; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
                }
                Repeater {
                    model: hintWindow.entries
                    delegate: Row {
                        spacing: Style.spacing.md
                        Chip { key: modelData.code; anchors.verticalCenter: parent.verticalCenter }
                        Label {
                            text: modelData.label.replace(/ \(.*\)$/, "")
                            font.pixelSize: Style.font.subtitle
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }
            }
        }
    }

    ShellIpc {
        target: "deskpad"
        function toggle(): void { root.toggle() }
        function hint(mode: string): void { root.showHint(mode) }
    }

    Component.onCompleted: reload()
}
