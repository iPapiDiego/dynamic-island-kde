import QtQuick
import QtTest

// The compiled module loads from the folder beside the menu's QML, as it does installed. The menu
// loads it through a Loader, so a module that won't load costs the blur and nothing else.
TestCase {
    name: "IslaEffectsHost"

    Component { id: loaderComp; Loader { source: Qt.resolvedUrl("ui/IslaEffectsHost.qml") } }

    function test_the_module_loads_beside_the_menu() {
        const loader = createTemporaryObject(loaderComp, this)
        compare(loader.status, Loader.Ready)
        compare(loader.item.sends, 0)
    }
}
