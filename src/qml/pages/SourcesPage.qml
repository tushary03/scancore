import QtQuick
import QtQuick.Controls.Basic
import Scancore

// Mihon-style source management: every source SCANCORE can read from,
// grouped by its extension (or the built-in sites), with an on/off switch
// each, pins, health, settings and browsing. A search and media/state
// filters narrow the list; a group or the whole list switches on or off
// at once.
Item {
    id: page
    property string query: ""
    // "": every medium; otherwise "comic", "novel" or "anime".
    property string media: ""
    // "": all sources; "on", "off" or "pinned".
    property string state: ""

    readonly property var allRows: {
        App.dependOn(Extensions.revision)
        return Extensions.sourceRows("")
    }
    readonly property var filtered: {
        const q = page.query.trim().toLowerCase()
        return page.allRows.filter(r => {
            if (page.media && r.media !== page.media) return false
            if (page.state === "on" && !(r.enabled && !r.blocked)) return false
            if (page.state === "off" && r.enabled && !r.blocked) return false
            if (page.state === "pinned" && r.pinned !== true) return false
            if (!q) return true
            return [r.label, r.package, r.base, r.languageName, r.error, r.blocked]
                .filter(s => s).join(" ").toLowerCase().indexOf(q) >= 0
        })
    }
    readonly property int enabledCount: page.allRows.filter(r => r.enabled && !r.blocked).length
    readonly property int filteredOn: page.filtered.filter(r => r.enabled && !r.blocked).length
    function host(url) {
        return String(url || "").replace(/^https?:\/\//, "").replace(/\/.*$/, "")
    }
    function mediaTitle(m) {
        return m === "comic" ? qsTr("Comics") : m === "novel" ? qsTr("Novels") : qsTranslate("ShowsPage", "Shows")
    }
    function detailOf(r) {
        const parts = []
        if (r.languageName) parts.push(r.languageName)
        if (r.media) parts.push(page.mediaTitle(r.media))
        if (r.base) parts.push(page.host(r.base))
        if (r.blocked) parts.push(r.blocked)
        else if (r.error) parts.push(r.error)
        return parts.join(" · ")
    }
    readonly property var groups: {
        const map = {}
        const order = []
        for (const r of page.filtered) {
            const builtin = r.extension !== true
            const key = builtin ? "builtin:" + r.media : "ext:" + (r.package || String(r.key).split(":")[0])
            if (!map[key]) {
                map[key] = {
                    key: key,
                    builtin: builtin,
                    title: builtin ? qsTr("Built-in") + (r.media ? " · " + page.mediaTitle(r.media) : "")
                                   : (r.package || String(r.key).split(":")[0]),
                    rows: []
                }
                order.push(map[key])
            }
            map[key].rows.push(r)
        }
        for (const g of order) {
            g.rows.sort((a, b) => (b.pinned === true ? 1 : 0) - (a.pinned === true ? 1 : 0)
                || String(a.label).localeCompare(String(b.label)))
            g.keys = Array.from(new Set(g.rows.map(r => r.key)))
            g.onCount = g.rows.filter(r => r.enabled && !r.blocked).length
            g.allOn = g.rows.length > 0 && g.rows.every(r => r.enabled && !r.blocked)
        }
        order.sort((a, b) => (a.builtin ? 1 : 0) - (b.builtin ? 1 : 0)
            || String(a.title).localeCompare(String(b.title)))
        return order
    }
    function toggleGroup(g) {
        Extensions.setSourcesEnabled(g.keys, !g.allOn)
    }

    component Badge: Rectangle {
        property string text
        property color tint: Theme.textMuted
        width: badgeText.implicitWidth + 12
        height: 20
        radius: 10
        color: Theme.alpha(tint, 0.14)
        Text {
            id: badgeText
            anchors.centerIn: parent
            text: parent.text
            color: parent.tint
            font.family: Theme.fontSans
            font.pixelSize: Theme.textXs
            font.weight: Font.DemiBold
        }
    }

    SourceSettingsDialog { id: settingsDialog }

    SmoothFlickable {
        id: flick
        anchors.fill: parent
        contentHeight: column.height + 60

        Column {
            id: column
            width: parent.width
            spacing: 16

            PageHeader {
                title: qsTr("Sources")
                subtitle: qsTr("%1 of %2 on").arg(page.enabledCount).arg(page.allRows.length)
                showBack: true
                keepBeside: true
                IconButton {
                    iconName: "puzzle"
                    tip: qsTr("Extensions")
                    onClicked: Router.openExtensions()
                }
            }

            SearchField {
                x: Theme.gutter
                width: Math.min(parent.width - 2 * Theme.gutter, 720)
                placeholderText: qsTr("Search sources, sites or languages")
                onTextChanged: page.query = text
            }

            Segmented {
                x: Theme.gutter
                width: Theme.compact ? parent.width - 2 * Theme.gutter : implicitWidth
                fill: Theme.compact
                options: [
                    { value: "", label: qsTr("All") },
                    { value: "comic", label: qsTr("Comics"), icon: Theme.compact ? "" : "book-open" },
                    { value: "novel", label: qsTr("Novels"), icon: Theme.compact ? "" : "book-text" },
                    { value: "anime", label: qsTranslate("ShowsPage", "Shows"), icon: Theme.compact ? "" : "tv" }
                ]
                value: page.media
                onPicked: (v) => page.media = v
            }

            ChipRow {
                padding: Theme.gutter
                Chip {
                    text: qsTr("All")
                    selected: page.state === ""
                    onClicked: page.state = ""
                }
                Chip {
                    text: qsTr("On")
                    detail: String(page.allRows.filter(r => r.enabled && !r.blocked).length)
                    selected: page.state === "on"
                    onClicked: page.state = "on"
                }
                Chip {
                    text: qsTr("Off")
                    detail: String(page.allRows.filter(r => !r.enabled || r.blocked).length)
                    selected: page.state === "off"
                    onClicked: page.state = "off"
                }
                Chip {
                    text: qsTr("Pinned")
                    iconName: "pin"
                    selected: page.state === "pinned"
                    onClicked: page.state = "pinned"
                }
            }

            Row {
                x: Theme.gutter
                width: parent.width - 2 * Theme.gutter
                spacing: 8
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - bulkRight.width - parent.spacing
                    text: page.filtered.length === 1 ? qsTr("1 source shown") : qsTr("%1 sources shown").arg(page.filtered.length)
                    color: Theme.textMuted
                    font.family: Theme.fontSans
                    font.pixelSize: Theme.textSm
                    elide: Text.ElideRight
                }
                Row {
                    id: bulkRight
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    ScButton {
                        compact: true
                        text: qsTr("Enable all")
                        enabled: page.filteredOn < page.filtered.length
                        onClicked: Extensions.setSourcesEnabled(page.filtered.map(r => r.key), true)
                    }
                    ScButton {
                        compact: true
                        text: qsTr("Disable all")
                        visible: !Theme.compact
                        enabled: page.filteredOn > 0
                        onClicked: Extensions.setSourcesEnabled(page.filtered.map(r => r.key), false)
                    }
                }
            }

            // No source at all: where to get some.
            Column {
                visible: page.allRows.length === 0
                x: Theme.gutter
                width: parent.width - 2 * Theme.gutter
                topPadding: 36
                spacing: 12
                Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "globe"; size: 28; color: Theme.textMuted }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: qsTr("No sources yet")
                    color: Theme.text
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.textLg
                    font.weight: Font.DemiBold
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: qsTr("Install extensions from a repository to add their sources. Your own servers and files on this device are sources too.")
                    color: Theme.textMuted
                    font.family: Theme.fontSans
                    font.pixelSize: Theme.textSm
                }
                ScButton {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: qsTr("Extensions")
                    iconName: "puzzle"
                    onClicked: Router.openExtensions()
                }
            }

            Text {
                visible: page.allRows.length > 0 && page.filtered.length === 0
                x: Theme.gutter
                width: parent.width - 2 * Theme.gutter
                topPadding: 24
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: qsTr("No source matches these filters.")
                color: Theme.textMuted
                font.family: Theme.fontSans
                font.pixelSize: Theme.textMd
            }

            Repeater {
                model: page.groups
                Column {
                    id: group
                    required property var modelData
                    width: parent.width
                    spacing: 8

                    // Extension / built-in heading, with all its sources on
                    // or off at once.
                    Item {
                        width: parent.width
                        height: 44
                        Text {
                            x: Theme.gutter
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - groupAction.width - 2 * Theme.gutter
                            text: group.modelData.title
                            color: Theme.text
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.textLg
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }
                        ScButton {
                            id: groupAction
                            anchors.right: parent.right
                            anchors.rightMargin: Theme.gutter
                            anchors.verticalCenter: parent.verticalCenter
                            compact: true
                            variant: group.modelData.allOn ? "ghost" : "secondary"
                            text: (group.modelData.allOn ? qsTr("Disable all") : qsTr("Enable all"))
                                + " (" + group.modelData.onCount + "/" + group.modelData.rows.length + ")"
                            onClicked: page.toggleGroup(group.modelData)
                        }
                    }

                    Repeater {
                        model: group.modelData.rows
                        Rectangle {
                            required property var modelData
                            readonly property var row: modelData
                            x: Theme.gutter
                            width: parent.width - 2 * Theme.gutter
                            height: 76
                            radius: Theme.radiusLg
                            color: Theme.surface
                            border.width: 1
                            border.color: Theme.border

                            Rectangle {
                                id: statusDot
                                anchors.left: parent.left
                                anchors.leftMargin: 14
                                anchors.verticalCenter: parent.verticalCenter
                                width: 10
                                height: 10
                                radius: 5
                                color: row.error ? Theme.danger
                                    : row.blocked ? Theme.warning
                                    : row.enabled ? Theme.success : Theme.textFaint
                            }

                            Column {
                                anchors.left: statusDot.right
                                anchors.leftMargin: 12
                                anchors.right: actions.left
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 3
                                Row {
                                    width: parent.width
                                    spacing: 6
                                    Text {
                                        text: row.label
                                        color: Theme.text
                                        font.family: Theme.fontSans
                                        font.pixelSize: Theme.textMd
                                        font.weight: Font.Medium
                                        elide: Text.ElideRight
                                        width: Math.min(implicitWidth, parent.width - (badges.visible ? badges.width + 6 : 0))
                                    }
                                    Row {
                                        id: badges
                                        visible: children.length > 0
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 6
                                        Badge { visible: row.nsfw === true; text: "18+"; tint: Theme.danger }
                                        Icon {
                                            visible: row.pinned === true
                                            name: "pin"
                                            size: 13
                                            color: Theme.accent
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }
                                }
                                Text {
                                    width: parent.width
                                    text: page.detailOf(row)
                                    color: row.blocked || row.error ? Theme.danger : Theme.textMuted
                                    font.family: Theme.fontSans
                                    font.pixelSize: Theme.textSm
                                    elide: Text.ElideRight
                                }
                            }

                            Row {
                                id: actions
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 0
                                IconButton {
                                    // On a phone the row stays readable:
                                    // the site's check is on the source page too.
                                    visible: !Theme.compact && !!row.base && row.extension === true
                                    iconName: "shield-check"
                                    diameter: 34
                                    tip: qsTr("Open the site (browser check, sign in)")
                                    onClicked: Router.openSiteCheck(String(row.base).replace(/\/?$/, "/"))
                                }
                                IconButton {
                                    visible: row.extension === true
                                    iconName: "sliders-horizontal"
                                    diameter: 34
                                    tip: qsTr("Source settings")
                                    enabled: !row.blocked
                                    onClicked: settingsDialog.start(row.key, row.label)
                                }
                                IconButton {
                                    iconName: "pin"
                                    diameter: 34
                                    active: row.pinned === true
                                    tip: row.pinned ? qsTr("Unpin") : qsTr("Pin: it comes first")
                                    onClicked: Extensions.setPinned(row.key, row.pinned !== true)
                                }
                                IconButton {
                                    visible: row.canBrowse === true
                                    iconName: "compass"
                                    diameter: 34
                                    tip: qsTr("Browse this source")
                                    enabled: row.enabled && !row.blocked
                                    onClicked: Router.openSource(row.key)
                                }
                                Toggle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    checked: row.enabled && !row.blocked
                                    enabled: !row.blocked
                                    onToggled: Extensions.setSourceEnabled(row.key, checked)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    BackToTop { flick: flick }
}
