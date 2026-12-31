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
                for q in [app.buttons, app.switches, app.cells, app.icons, app.staticTexts] {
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

    /// The state map is sometimes left blank by the simulator: open a state and close it again, so the page draws it once more.
    var chip = CGPoint.zero, cross = CGPoint.zero
    func point(_ p: CGPoint) -> XCUICoordinate { home.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: p.x, dy: p.y)) }
    func redrawMap(_ app: XCUIApplication) {
        if chip == .zero {
            guard let title = find(app, ["Cari ikut negeri", "Browse by state"], wait: 5) else { return }
            let w = app.frame.width
            chip = CGPoint(x: w * 0.56, y: title.frame.midY + w * 0.27)
        }
        point(chip).tap(); sleep(3)
        if cross == .zero, let close = find(app, ["Semua negeri", "All states"], wait: 5) { cross = CGPoint(x: close.frame.midX, y: close.frame.midY) }
        guard cross != .zero else { return }
        point(cross).tap(); sleep(4)
    }

    func testInstall() throws {
        continueAfterFailure = false
        try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
        // Safari 26 sometimes quits on the simulator while the page starts: open it again.
        for _ in 0..<4 {
            if safari.state != .runningForeground { safari.activate() }
            sleep(20)
            if safari.state == .runningForeground { break }
        }
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(out)/00-first.png"))
        // The first-run tip above the toolbar goes away with a tap on its cross (or anywhere quiet on the page).
        if let ok = find(safari, ["Close", "Tutup"], wait: 2) {
            tap(ok)
            sleep(6)  // Safari 26.4 quits here on the simulator
            if safari.state != .runningForeground { safari.activate(); sleep(25) }
        }
        if ProcessInfo.processInfo.environment["PAGE_LANG"] == "en", let en = find(safari, ["EN"], wait: 5) { tap(en); sleep(4) }
        if safari.state != .runningForeground { safari.activate(); sleep(15) }
        redrawMap(safari); redrawMap(safari)  // once was not enough on iOS 26
        shot("01-page", safari)
        // A page that is there but not painted makes a very small picture.
        let page = (try? Data(contentsOf: URL(fileURLWithPath: "\(out)/01-page.png")).count) ?? 0
        if page < 700_000 { return XCTFail("the page is not painted: \(page) bytes") }

        let share = ["ShareButton", "Share", "Share…", "Kongsi", "Kongsi…"]
        var button = find(safari, share, wait: 2)
        if button == nil {
            guard let more = find(safari, ["MoreMenuButton", "More", "Lagi"]) else { shot("fail-more", safari); return XCTFail("no page menu") }
            tap(more)
            shot("02-menu", safari)
            button = find(safari, share)
            if button == nil {  // the first tap was missed
                more.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                shot("02-menu", safari)
                button = find(safari, share)
            }
        }
        guard let button else { shot("fail-share", safari); return XCTFail("no Share") }
        tap(button)
        _ = find(safari, ["Copy", "Salin"], wait: 20)
        sleep(12)  // the icons come later
        shot("03-share", safari)
        let sheet = (try? Data(contentsOf: URL(fileURLWithPath: "\(out)/03-share.png")).count) ?? 0
        if sheet < 700_000 { return XCTFail("the page behind the share sheet is not painted: \(sheet) bytes") }

        let add = ["Add to Home Screen", "Tambah ke Skrin Utama", "Tambah pada Skrin Utama"]
        if find(safari, add, wait: 1) == nil, let more = find(safari, ["View More", "Lihat Lagi", "Lihat Lebih"], wait: 1) {
            tap(more)
            sleep(8)
            shot("04-more", safari)
        }
        for _ in 0..<5 where find(safari, add, wait: 1) == nil {
            safari.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85)).press(forDuration: 0.05, thenDragTo: safari.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)))
            sleep(1)
        }
        shot("05-scrolled", safari)
        guard let row = find(safari, add) else { shot("fail-add", safari); return XCTFail("no Add to Home Screen") }
        tap(row)
        sleep(30)  // the sheet is empty at first, and our icon comes last
        for _ in 0..<15 {
            if let add = find(safari, ["Add", "Tambah"], wait: 1), add.isEnabled { break }
            sleep(3)
        }
        if let tip = find(safari, ["Continue", "Teruskan"], wait: 2) { tip.tap(); sleep(3) }  // the keyboard's first-run tip
        shot("06-dialog", safari)

        guard let done = find(safari, ["Add", "Tambah"]) else { shot("fail-done", safari); return XCTFail("no Add") }
        tap(done)
        sleep(30)  // the icons are grey at first
        shot("07-home", home)
        guard let icon = find(home, ["CariMakanHalal"], wait: 30) else { shot("fail-icon", home); return XCTFail("no icon") }
        tap(icon)
        sleep(20)
        if XCUIApplication(bundleIdentifier: "com.apple.webapp").state != .runningForeground { tap(icon); sleep(20) }
        // The installed app has its own layout: look for the map again, and only in the app itself.
        let web = XCUIApplication(bundleIdentifier: "com.apple.webapp")
        chip = .zero; cross = .zero
        if web.state == .runningForeground { redrawMap(web); redrawMap(web) }  // once was not enough on iOS 26
        sleep(120)  // the map behind the location question comes last
        shot("08-app", home)
    }
}
