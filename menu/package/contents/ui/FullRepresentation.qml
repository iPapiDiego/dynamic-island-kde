/*
    SPDX-FileCopyrightText: 2011 Martin Gräßlin <mgraesslin@kde.org>
    SPDX-FileCopyrightText: 2012 Gregor Taetzner <gregor@freenet.de>
    SPDX-FileCopyrightText: 2012 Marco Martin <mart@kde.org>
    SPDX-FileCopyrightText: 2013 2014 David Edmundson <davidedmundson@kde.org>
    SPDX-FileCopyrightText: 2014 Sebastian Kügler <sebas@kde.org>
    SPDX-FileCopyrightText: 2021 Mikel Johnson <mikel5764@gmail.com>
    SPDX-FileCopyrightText: 2021 Noah Davis <noahadvs@gmail.com>

    SPDX-License-Identifier: GPL-2.0-or-later
*/
// Menú Isla: copy of Kickoff (plasma-desktop v6.8.4). Changed on 2026-12-13: translations and the island's style.

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.private.kicker as Kicker
import org.kde.kirigami as Kirigami
import org.kde.plasma.extras as PlasmaExtras

EmptyPage {
    id: root

    // kickoff is Kickoff.qml
    readonly property var appletInterface: kickoff

    // The island's colours for every text and icon (they inherit from here).
    Kirigami.Theme.inherit: false
    Kirigami.Theme.textColor: kickoff.isla.colors.windowText
    Kirigami.Theme.disabledTextColor: kickoff.isla.colors.placeholderText
    Kirigami.Theme.backgroundColor: kickoff.isla.colors.window
    Kirigami.Theme.highlightColor: kickoff.isla.accent
    Kirigami.Theme.highlightedTextColor: kickoff.isla.accentText
    Kirigami.Theme.hoverColor: kickoff.isla.accent
    Kirigami.Theme.focusColor: kickoff.isla.accent

    // The island's shape and fill (IslaShape.qml) in place of the frame Plasma draws from its theme,
    // drawn across the whole popup. In a plain window (plasmawindowed) there is no frame to replace.
    readonly property var popup: Window.window
    readonly property bool framed: popup !== null && popup.topPadding !== undefined
    // Kickoff's content reaches into the frame's margins; in a popup it fills the shape's body, clear
    // of the ears, whatever margins the frame has on the sides that don't touch an edge.
    leftPadding: framed ? kickoff.isla.ears - popup.leftPadding : -kickoff.backgroundMetrics.leftPadding
    rightPadding: framed ? kickoff.isla.ears - popup.rightPadding : -kickoff.backgroundMetrics.rightPadding
    topPadding: 0
    bottomPadding: framed ? -popup.bottomPadding : -kickoff.backgroundMetrics.bottomPadding

    // Blur behind that outline, only as see-through as the island is set to be.
    // The shape's changes are gathered (Qt.callLater), so its region goes to KWin once a frame at most.
    Loader {
        id: effects
        source: "IslaEffectsHost.qml"
        onLoaded: root.updateEffects()
    }
    function updateEffects() {
        if (framed && effects.item) {
            effects.item.apply(popup, kickoff.isla.blur, Qt.rect(islandShape.bodyX, 0, islandShape.bodyWidth, islandShape.bodyHeight),
                               islandShape.radius, islandShape.ears, islandShape.pill)
        }
    }

    // Opening: the outline grows out of the menu's icon while the content fades in and settles, as the
    // island's panel does (Island.qml, revealPanel). At rest nothing here ticks.
    IslaGrow {
        id: grow
        fullX: kickoff.isla.ears
        fullWidth: islandShape.width - 2 * kickoff.isla.ears
        fullHeight: islandShape.height
    }
    property real settle: 1
    transform: Scale {
        origin.x: root.width / 2
        origin.y: 0
        xScale: root.settle
        yScale: root.settle
    }
    ParallelAnimation {
        id: reveal
        SequentialAnimation {
            // The outline gets ahead first, so the content doesn't show outside it.
            PauseAnimation { duration: 60 }
            NumberAnimation { target: root; property: "opacity"; from: 0; to: 1; duration: 260; easing.type: Easing.OutCubic }
        }
        NumberAnimation { target: root; property: "settle"; from: 0.94; to: 1; duration: 450; easing.type: Easing.OutQuint }
    }
    // The shape that folds away when the menu closes (IslaClose.qml). Put up, empty, while the menu is
    // open, so closing only has to draw in it, and destroyed once folded.
    property var ghost: null
    Component {
        id: ghostComponent
        IslaClose { isla: kickoff.isla }
    }
    function closeAnimation() {
        reveal.stop()
        if (ghost && ghost.start(popup, grow.bodyWidth, grow.bodyHeight, grow.originX, grow.originWidth))
            ghost.finished.connect(dropGhost)
    }
    function dropGhost() {
        if (ghost) {
            // Gone at once: destroy() waits a turn, and the popup may be drawing again by then.
            ghost.visible = false
            ghost.destroy()
        }
        ghost = null
    }
    function openAnimation() {
        // Opened again while still folding: it grows back from where it had got to.
        let from = null
        if (ghost && ghost.grow.closing)
            from = Qt.size(ghost.grow.bodyWidth, ghost.grow.bodyHeight)
        dropGhost()
        if (effects.item)
            effects.item.noFade(popup)
        const icon = kickoff.compactRepresentationItem
        if (icon) {
            grow.originWidth = icon.width
            grow.originX = Math.max(0, Math.min(popup.width, icon.mapToGlobal(icon.width / 2, 0).x - popup.x))
        }
        root.opacity = 0
        if (from)
            grow.open(from.width, from.height)
        else
            grow.open()
        reveal.restart()
        ghost = ghostComponent.createObject(root)
        ghost.prepare(popup)
    }
    Connections {
        target: root.popup
        enabled: root.framed
        // Every way of closing ends here: a click outside, Escape, the Meta key, the icon, launching an app.
        function onVisibleChanged() {
            if (root.popup.visible)
                root.openAnimation()
            else
                root.closeAnimation()
        }
    }

    IslaShape {
        id: islandShape
        bodyX: grow.bodyX
        bodyWidth: grow.bodyWidth
        bodyHeight: grow.bodyHeight
        onBodyXChanged: Qt.callLater(root.updateEffects)
        onBodyWidthChanged: Qt.callLater(root.updateEffects)
        onBodyHeightChanged: Qt.callLater(root.updateEffects)
        onRadiusChanged: Qt.callLater(root.updateEffects)
        onEarsChanged: Qt.callLater(root.updateEffects)
        onPillChanged: Qt.callLater(root.updateEffects)
        parent: root.framed ? root.popup.contentItem : root
        anchors.fill: parent
        z: -1
        radius: kickoff.isla.radius
        ears: kickoff.isla.ears
        pill: kickoff.isla.pill
        fill: Qt.alpha(kickoff.isla.colors.window, kickoff.isla.fillOpacity)
        edge: kickoff.isla.lightLook
    }

    onFramedChanged: dressPopup()
    Connections {
        target: kickoff.isla
        function onBlurChanged() { root.updateEffects() }
    }
    function dressPopup() {
        if (!framed)
            return
        for (const child of popup.contentItem.children) {
            if (String(child).startsWith("PlasmaQuick::DialogBackground"))
                child.opacity = 0
            // Plasma may rule a line along the popup's panel side.
            for (const item of child.children) {
                if (item.elementId === "horizontal-line" || item.elementId === "vertical-line")
                    item.opacity = 0
            }
        }
        // It floats a little below the panel, as the island's pill does, so its top corners show.
        popup.margin = kickoff.isla.gap
        // Or Plasma asks KWin to slide it in and out on every open and close, over the menu's own growing.
        popup.animated = false
        // Early, so the effect that keeps KWin's fade off is there for the first opening.
        if (effects.item)
            effects.item.noFade(popup)
        updateEffects()
    }
    // A spare pixel: the frame's margins are fractions, and a content a hair under 4 grid columns
    // wide would drop one.
    Layout.minimumWidth: Math.ceil(implicitWidth) + 1
    Layout.minimumHeight: {
        const stackView = normalPage.contentItem as HorizontalStackView
        const basePage = stackView.currentItem as BasePage
        const contentAreaItem = basePage.contentAreaItem as Item

        return root.calculateTotalHeightForContentHeight(
            normalPage.calculateTotalHeightForContentHeight(contentAreaItem.implicitHeight))
    }

    property alias normalPage: normalPage
    property bool blockingHoverFocus: true
    property var interceptedPosition: null

    /* NOTE: Important things to know about keyboard input handling:
     *
     * - Key events are passed up to parent items until the end is reached.
     * Be mindful of this when using `Keys.forwardTo`.
     *
     * - Keys defaults to BeforeItem while KeyNavigation defaults to AfterItem.
     *
     * - When Keys and KeyNavigation are using the same priority, it seems like
     * the one declared first in the QML file gets priority over the other.
     *
     * - Except for Keys.onPressed, all Keys.on*Pressed signals automatically
     * set `event.accepted = true`.
     *
     * - If you do `item.forceActiveFocus()` and `item` is a focus scope, the
     * children of `item` won't necessarily get focus. It seems like
     * `forceActiveFocus()` is better for forcing a specific thing to be focused
     * while KeyNavigation is better at passing focus down to children of the
     * thing you want to focus when dealing with focus scopes.
     *
     * - KeyNavigation uses BacktabFocusReason (TabFocusReason if mirrored) for left,
     * TabFocusReason (BacktabFocusReason if mirrored) for right,
     * BacktabFocusReason for up and TabFocusReason for down.
     *
     * - KeyNavigation does not seem to respect dynamic changes to focus chain
     * rules in the reverse direction, which can lead to confusing results.
     * It is therefore safer to use Keys for items whose position in the Tab
     * order must be changed on demand. (Tested with Qt 5.15.8 on X11.)
     */

    header: Header {
        id: header
        preferredNameAndIconWidth: normalPage.preferredSideBarWidth
        Binding {
            target: kickoff
            property: "header"
            value: header
            restoreMode: Binding.RestoreBinding
        }
    }

    contentItem: VerticalStackView {
        id: contentItemStackView
        focus: true
        movementTransitionsEnabled: true
        implicitHeight: normalPage.implicitHeight + topPadding + bottomPadding
        implicitWidth: normalPage.implicitWidth + leftPadding + rightPadding
        // Not using a component to prevent it from being destroyed
        initialItem: NormalPage {
            id: normalPage
            objectName: "normalPage"
        }

        Component {
            id: searchViewComponent
            KickoffListView {
                id: searchView
                objectName: "searchView"
                mainContentView: true
                // Forces the function be re-run every time runnerModel.count changes.
                // This is absolutely necessary to make the search view work reliably.
                model: kickoff.runnerModel.count ? kickoff.runnerModel.modelForRow(0) : null
                delegate: KickoffListDelegate {
                    width: view.availableWidth
                    isSearchResult: true
                }
                section.property: "group"
                activeFocusOnTab: true
                Keys.onTabPressed: event => {
                    kickoff.firstHeaderItem.forceActiveFocus(Qt.TabFocusReason);
                }
                Keys.onBacktabPressed: event => {
                    kickoff.lastHeaderItem.forceActiveFocus(Qt.BacktabFocusReason);
                }
                Keys.onUpPressed: event => {
                    kickoff.searchField.forceActiveFocus(Qt.BacktabFocusReason)
                }
                T.StackView.onStatusChanged: {
                    if (T.StackView.status === T.StackView.Activating || T.StackView.status === T.StackView.Activating) {
                        kickoff.sideBar = null
                        kickoff.contentArea = searchView
                    }
                }

                Loader {
                    anchors.centerIn: searchView.view
                    width: searchView.view.width - (Kirigami.Units.gridUnit * 4)

                    active: searchView.view.count === 0
                    visible: active
                    asynchronous: true

                    sourceComponent: PlasmaExtras.PlaceholderMessage {
                        id: emptyHint

                        iconName: "edit-none"
                        opacity: 0
                        text: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@info:status", "No matches")

                        Connections {
                            target: kickoff.runnerModel
                            function onQueryFinished() {
                                showAnimation.restart()
                            }
                        }

                        NumberAnimation {
                            id: showAnimation
                            duration: Kirigami.Units.longDuration
                            easing.type: Easing.OutCubic
                            property: "opacity"
                            target: emptyHint
                            to: 1
                        }
                    }
                }
            }
        }

        Connections {
            target: kickoff
            function onExpandedChanged() {
                if (!kickoff.expanded) {
                    root.blockingHoverFocus = true
                    root.interceptedPosition = null
                }
            }
        }

        Connections {
            target: blockHoverFocusHandler
            enabled: blockHoverFocusHandler.enabled && !root.interceptedPosition
            function onPointChanged() {
                root.interceptedPosition = blockHoverFocusHandler.point.position
            }
        }

        Connections {
            target: blockHoverFocusHandler
            enabled: blockHoverFocusHandler.enabled && root.interceptedPosition && root.blockingHoverFocus
            function onPointChanged() {
                if (blockHoverFocusHandler.point.position === root.interceptedPosition) {
                    return;
                }
                root.blockingHoverFocus = false
            }
        }

        HoverHandler {
            id: blockHoverFocusHandler
            enabled: !contentItemStackView.busy && (!root.interceptedPosition || root.blockingHoverFocus)
        }

        Keys.priority: Keys.AfterItem
        // This is here rather than root because events are implicitly forwarded
        // to parent items. Don't want to send multiple events to searchField.
        Keys.forwardTo: kickoff.searchField

        Connections {
            target: root.header
            function onSearchTextChanged() {
                if ((root.header as Header).searchText.length === 0 &&
                    contentItemStackView.currentItem.objectName !== "normalPage") {
                    contentItemStackView.reverseTransitions = true
                    contentItemStackView.replace(normalPage)
                } else if ((root.header as Header).searchText.length > 0) {
                    if (contentItemStackView.currentItem.objectName !== "searchView") {
                        contentItemStackView.reverseTransitions = false
                        contentItemStackView.replace(searchViewComponent)
                    } else {
                        contentItemStackView.contentItem.currentIndex = 0
                    }
                }
                root.blockingHoverFocus = true
                root.interceptedPosition = null
            }
        }
    }

    Loader {
        active: !!kickoff.dragSource.sourceItem
        anchors.fill: parent
        sourceComponent: DropArea {
            id: favoriteRemoveDropArea

            // should be  "as AbstractKickoffItemDelegate", but the type system gets confused when changing view style at runtime
            readonly property Item draggedItem: kickoff.dragSource.sourceItem

            onEntered: event => {
                if (draggedItem?.view.model instanceof Kicker.KAStatsFavoritesModel) {
                    event.accept (Qt.MoveAction)
                    draggedItem.removalPlaceholderActive = true
                } else {
                    event.accepted = false
                }
            }

            onDropped: event => {
                if (draggedItem && kickoff.rootModel.favoritesModel.isFavorite(draggedItem.model.favoriteId) && draggedItem.view.model instanceof Kicker.KAStatsFavoritesModel) {
                    kickoff.rootModel.favoritesModel.removeFavorite(draggedItem.model.favoriteId);
                    event.accept(Qt.MoveAction)
                } else {
                    draggedItem.removalPlaceholderActive = false
                    event.accepted = false
                }
            }

            onExited: {
                if (draggedItem) {
                    draggedItem.removalPlaceholderActive = false
                }
            }
        }
    }

    Component.onCompleted: {
        rootModel.refresh();
        dressPopup();
        if (framed && popup.visible)
            openAnimation();
    }
}
