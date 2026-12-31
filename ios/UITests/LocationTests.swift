import XCTest

/// Say no to location on our page, then turn it on again in Settings, with a picture of every screen on the way.
final class LocationTests: XCTestCase {
    let t = InstallTests()
    let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
    let words: [String: [String]] = [
        "map": ["Lihat 1", "See 1"],
        "verify": ["Tempat ini ada sijil halal?", "Is this place halal-certified?"],
        "retry": ["Cuba Lagi", "Try Again"],
        "no": ["Don’t Allow", "Don't Allow", "Jangan Benarkan"],
        "yes": ["Allow While Using App", "Benarkan Semasa Menggunakan App", "Allow", "Benarkan"],
        "privacy": ["Privacy & Security", "Privasi & Keselamatan"],
        "services": ["Location Services", "Perkhidmatan Lokasi"],
        "websites": ["Safari Websites", "Tapak Web Safari"],
        "using": ["While Using the App", "LOCATION_SERVICES_AUTH_WHEN_IN_USE", "Semasa Guna App", "Semasa Menggunakan App"],
        "never": ["Never", "LOCATION_SERVICES_AUTH_NEVER", "Jangan"],
    ]

    /// Into the middle of the screen, scrolling until it can be pressed.
    func reach(_ app: XCUIApplication, _ key: String) -> XCUIElement? {
        for _ in 0..<8 {
            if let e = t.find(app, words[key]!, wait: 1.5), e.frame.maxY < app.frame.height - 60 { return e }
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
            from.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)))
            sleep(1)
        }
        return t.find(app, words[key]!, wait: 1)
    }

    func answer(_ key: String) -> Bool {
        for app in [t.home, t.safari] {
            let alert = app.alerts.firstMatch
            if alert.waitForExistence(timeout: 6) {
                for w in words[key]! where alert.buttons[w].exists { alert.buttons[w].tap(); sleep(3); return true }
            }
        }
        return false
    }

    func testLocation() throws {
        continueAfterFailure = false
        let safari = t.safari
        if safari.state != .runningForeground { safari.activate() }
        sleep(20)
        if ProcessInfo.processInfo.environment["PAGE_LANG"] == "en", let en = t.find(safari, ["EN"], wait: 5) { en.tap(); sleep(4) }
        if t.find(safari, words["map"]!, wait: 45) == nil { safari.open(URL(string: "https://carimakanhalal.com/")!); sleep(20) }
        guard let map = t.find(safari, words["map"]!, wait: 90) else { t.shot("fail-map", safari); return XCTFail("no way to the map") }
        map.tap(); sleep(10)
        t.shot("00-first", safari)
        _ = answer("no")
        t.shot("00-answered", safari)
        if let ok = t.find(safari, ["Close", "Tutup"], wait: 2), ok.frame.minY > 400 { ok.tap(); sleep(3) }
        guard let verify = t.find(safari, words["verify"]!, wait: 240) else { t.shot("fail-verify", safari); return XCTFail("no verify button") }
        verify.tap(); sleep(4)
        _ = answer("no")
        t.shot("00-sheet", safari)

        // Start from "Never", whatever the simulator remembered.
        settings.terminate(); settings.launch(); sleep(5)
        for key in ["privacy", "services", "websites", "never"] {
            guard let row = reach(settings, key) else { t.shot("fail-first-\(key)", settings); return XCTFail("no \(key)") }
            row.tap(); sleep(2)
        }
        safari.activate(); sleep(3)
        settings.terminate(); settings.launch(); sleep(5)
        for (key, name) in [("privacy", "01-settings"), ("services", "02-privacy"), ("websites", "03-services"), ("using", "04-websites")] {
            guard let row = reach(settings, key) else { t.shot("fail-\(key)", settings); return XCTFail("no \(key)") }
            t.shot(name, settings)
            t.tap(row); sleep(2)
        }
        t.shot("05-chosen", settings)

        safari.activate(); sleep(4)
        guard let retry = reach(safari, "retry") else { t.shot("fail-retry", safari); return XCTFail("no retry") }
        t.shot("06-retry", safari)
        t.tap(retry); sleep(12)
        t.shot("07-after", safari)
        _ = answer("yes")
        sleep(10)
        t.shot("08-end", safari)
    }
}
