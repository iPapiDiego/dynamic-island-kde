import QtQuick

// A window that only exists while it is open: built by open(), torn down once closed.
Loader {
    id: lazy

    active: false
    // The page to come back to.
    property int page: 0

    function open() {
        active = true
        item.show()
        item.raise()
        item.requestActivate()
    }
    function close() {
        if (item)
            item.close()
    }
    // Deferred: the window is still inside its own closing signal. Opened again meanwhile, it stays.
    function unload() {
        if (item && !item.visible)
            active = false
    }

    onLoaded: item.page = page
    Connections {
        target: lazy.item
        ignoreUnknownSignals: true
        function onClosing() {
            lazy.page = lazy.item.page
            Qt.callLater(lazy.unload)
        }
    }
}
