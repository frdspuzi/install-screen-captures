import XCTest

final class InstallTests: XCTestCase {
    let out = "/tmp/shots"
    let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
    let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    func shot(_ name: String, _ app: XCUIApplication) {
        sleep(2)
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(out)/\(name).png"))
        try? app.debugDescription.write(toFile: "\(out)/\(name).txt", atomically: true, encoding: .utf8)
    }

    /// The first element that can be pressed whose name is, or starts with, one of the words.
    func find(_ app: XCUIApplication, _ words: [String], wait: Double = 8) -> XCUIElement? {
        let same = words.map { NSPredicate(format: "label ==[c] %@ OR identifier ==[c] %@", $0, $0) }
        let begins = words.map { NSPredicate(format: "label BEGINSWITH[c] %@", $0) }
        let until = Date().addingTimeInterval(wait)
        repeat {
            for p in same + begins {
                for q in [app.buttons, app.cells, app.otherElements, app.staticTexts] {
                    if let e = q.matching(p).allElementsBoundByIndex.first(where: { $0.exists && $0.isHittable }) { return e }
                }
            }
            usleep(400_000)
        } while Date() < until
        return nil
    }

    func tap(_ e: XCUIElement) {
        let f = e.frame
        let line = "\(e.label) | \(e.identifier) | \(f.origin.x) \(f.origin.y) \(f.width) \(f.height)\n"
        let log = "\(out)/taps.txt"
        let old = (try? String(contentsOfFile: log, encoding: .utf8)) ?? ""
        try? (old + line).write(toFile: log, atomically: true, encoding: .utf8)
        e.tap()
    }

    func testInstall() throws {
        try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
        XCTAssertTrue(safari.wait(for: .runningForeground, timeout: 60))
        sleep(12)
        shot("00-first", safari)
        if let ok = find(safari, ["Continue", "Teruskan", "Not Now", "Bukan Sekarang", "Close", "Tutup"], wait: 2) { ok.tap(); sleep(2) }
        if ProcessInfo.processInfo.environment["PAGE_LANG"] == "en", let en = find(safari, ["EN"], wait: 5) { en.tap(); sleep(3) }
        shot("01-page", safari)

        let share = ["ShareButton", "Share", "Share…", "Kongsi", "Kongsi…"]
        var button = find(safari, share, wait: 2)
        if button == nil {
            guard let more = find(safari, ["MoreMenuButton", "PageFormatMenuButton", "More", "Lagi", "Page Menu", "Menu Halaman"]) else { shot("fail-more", safari); return XCTFail("no page menu") }
            tap(more)
            shot("02-menu", safari)
            button = find(safari, share)
        }
        guard let button else { shot("fail-share", safari); return XCTFail("no Share") }
        tap(button)
        shot("03-share", safari)

        let add = ["Add to Home Screen", "Tambah ke Skrin Utama", "Tambah pada Skrin Utama"]
        if find(safari, add, wait: 1) == nil, let more = find(safari, ["View More", "Lihat Lagi", "Lihat Lebih", "More", "Lagi"], wait: 1) {
            tap(more)
            shot("04-more", safari)
        }
        for _ in 0..<5 where find(safari, add, wait: 1) == nil {
            safari.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85)).press(forDuration: 0.05, thenDragTo: safari.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)))
            sleep(1)
        }
        shot("05-scrolled", safari)
        guard let row = find(safari, add) else { shot("fail-add", safari); return XCTFail("no Add to Home Screen") }
        tap(row)
        shot("06-dialog", safari)

        guard let done = find(safari, ["Add", "Tambah"]) else { shot("fail-done", safari); return XCTFail("no Add") }
        tap(done)
        sleep(4)
        shot("07-home", home)
        guard let icon = find(home, ["CariMakanHalal"], wait: 10) else { shot("fail-icon", home); return XCTFail("no icon") }
        tap(icon)
        sleep(12)
        shot("08-app", home)
    }
}
