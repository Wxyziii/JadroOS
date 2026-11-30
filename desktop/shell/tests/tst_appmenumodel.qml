import QtQuick
import QtTest
import ".."

TestCase {
    name: "AppMenuModel"

    AppMenuModel {
        id: model
    }

    function init() {
        model.hasApp = true
        model.appName = "Notes"
        model.appId = "org.example.notes"
        model.windowTitle = "Shopping list"
    }

    function test_nameFallbacks() {
        compare(model.displayName, "Notes")
        model.appName = ""
        compare(model.displayName, "notes", "falls back to the last part of the app id")
        model.appId = ""
        compare(model.displayName, "Shopping list", "then the window title")
        model.windowTitle = ""
        compare(model.displayName, "Untitled")
    }

    function test_noFocusedApp() {
        model.hasApp = false
        compare(model.displayName, "JadroOS")
        compare(model.items[0].text, "About JadroOS")
        verify(model.items[0].enabled, "About stays available")
        verify(!model.items[1].enabled, "nothing to hide")
        verify(!model.items[2].enabled, "nothing to quit")
    }

    function test_items() {
        compare(model.items.length, 3)
        compare(model.items.map(i => i.action), ["about", "hide", "quit"])
        compare(model.items[0].text, "About Notes")
        compare(model.items[1].text, "Hide Notes")
        compare(model.items[2].text, "Quit Notes")
        verify(model.items[1].separatorBefore)
        verify(model.items.every(i => i.enabled))
    }
}
