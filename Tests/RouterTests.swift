import Foundation
import XCTest
@testable import ProfileFlowCore

final class RouterTests: XCTestCase {
    let rules = [
        Rule(pattern: "https://halcyon.slack.com/archives/demo/x?a=1", type: .exact, profileID: "Exact"),
        Rule(pattern: "halcyon.slack.com/archives/demo/*", type: .path, profileID: "Deep"),
        Rule(pattern: "halcyon.slack.com/archives/*", type: .path, profileID: "Path"),
        Rule(pattern: "halcyon.slack.com", type: .subdomain, profileID: "Subdomain"),
        Rule(pattern: "slack.com", type: .domain, profileID: "Domain"),
        Rule(pattern: "ignored.slack.com", type: .subdomain, profileID: "Disabled", enabled: false)
    ]

    func check(_ input: String, _ expected: String?, file: StaticString = #filePath, line: UInt = #line) {
        let url = URL(string: input)!
        for list in [rules, Array(rules.reversed())] {
            XCTAssertEqual(RuleMatcher.best(url, rules: list)?.profileID, expected, input, file: file, line: line)
        }
    }

    func testDomain1() { check("https://slack.com", "Domain") }
    func testDomain2() { check("http://www.slack.com", "Domain") }
    func testDomain3() { check("https://SLACK.com/archives", "Domain") }
    func testDomain4() { check("https://foo.slack.com", "Domain") }
    func testDomain5() { check("https://sub.team.slack.com", "Domain") }
    func testDomain6() { check("https://www.slack.com:90?q=x", "Domain") }
    func testDomain7() { check("https://slack.com./x", "Domain") }
    func testDomain8() { check("https://foo.slack.com/d", "Domain") }
    func testDomain9() { check("https://team.slack.com:8080/a", "Domain") }
    func testDomain10() { check("https://ignored.slack.com", "Domain") }
    func testSubdomain1() { check("https://halcyon.slack.com", "Subdomain") }
    func testSubdomain2() { check("http://halcyon.slack.com:80", "Subdomain") }
    func testSubdomain3() { check("https://www.halcyon.slack.com/a#b", "Subdomain") }
    func testSubdomain4() { check("https://halcyon.slack.com/archives", "Subdomain") }
    func testSubdomain5() { check("https://halcyon.slack.com/archives-more/", "Subdomain") }
    func testSubdomain6() { check("https://halcyon.slack.com/Archives/", "Subdomain") }
    func testSubdomain7() { check("https://halcyon.slack.com/archives%2F123", "Subdomain") }
    func testSubdomain8() { check("https://halcyon.slack.com/?next=/archives/", "Subdomain") }
    func testPath1() { check("http://halcyon.slack.com/archives/", "Path") }
    func testPath2() { check("http://halcyon.slack.com/archives/x?query", "Path") }
    func testPath3() { check("http://halcyon.slack.com/archives/d", "Path") }
    func testPath4() { check("http://halcyon.slack.com/archives/demo", "Path") }
    func testPath5() { check("https://halcyon.slack.com/archives/demo2/x", "Path") }
    func testPath6() { check("https://www.halcyon.slack.com/archives/test", "Path") }
    func testPath7() { check("https://halcyon.slack.com:9080/archives/1", "Path") }
    func testDeep1() { check("https://halcyon.slack.com/archives/demo/", "Deep") }
    func testDeep2() { check("https://halcyon.slack.com/archives/demo/x", "Deep") }
    func testDeep3() { check("https://halcyon.slack.com/archives/demo/x?a=b", "Deep") }
    func testDeep4() { check("https://halcyon.slack.com/archives/demo/x?a=1&b=2", "Deep") }
    func testDeep5() { check("http://halcyon.slack.com/archives/demo/x?a=1", "Deep") }
    func testDeep6() { check("https://halcyon.slack.com:9000/archives/demo/x?a=1", "Deep") }
    func testDeep7() { check("https://halcyon.slack.com/archives/demo/X?a=1", "Deep") }
    func testExact1() { check("https://halcyon.slack.com/archives/demo/x?a=1", "Exact") }
    func testExact2() { check("https://halcyon.slack.com/archives/demo/x?a=1#fragment", "Exact") }
    func testNone1() { check("https://notslack.com", nil) }
    func testNone2() { check("https://slack.com.example.org", nil) }
    func testNone3() { check("https://halcyon.slack.com.evil.com/archives/demo/", nil) }
    func testNone4() { check("https://example.net/?slack.com", nil) }
    func testNone5() { check("https://slack.com:@example.org", nil) }
    func testNone6() { check("http://localhost:3000", nil) }
    func testNone7() { check("http://127.0.0.1/", nil) }
    func testNone8() { check("https://example.com/slack.com", nil) }
    func testNone9() { check("https://slack-company.com", nil) }
    func testNone10() { check("https://slack.co", nil) }

    func testNewestWinsTies() {
        for rule in rules where rule.enabled {
            var newer = rule
            newer.id = UUID()
            newer.origin = .manual(rule.date.addingTimeInterval(5))
            let url = URL(string: rules[0].pattern)!
            XCTAssertEqual(RuleMatcher.best(url, rules: [newer, rule]), newer)
            XCTAssertEqual(RuleMatcher.best(url, rules: [rule, newer]), newer)
        }
    }

    func testPublicSuffixList() {
        for (host, expected) in [
            ("project.foo.co.uk", "foo.co.uk"), ("docs.x.github.io", "x.github.io"),
            ("x.y.z.ck", "y.z.ck"), ("test.www.ck", "www.ck"),
            ("x.city.kawasaki.jp", "city.kawasaki.jp"), ("localhost", "localhost"),
            ("127.0.0.1", "127.0.0.1"), ("a.b.c.internal", "c.internal")
        ] {
            XCTAssertEqual(URLRouter.domain(for: URL(string: "https://" + host)!), expected)
        }
    }

    func testPatterns() {
        let url = URL(string: "https://www.halcyon.slack.com:123/archives/X?a=b#anchor")!
        XCTAssertEqual(MatchType.domain.pattern(for: url), "slack.com")
        XCTAssertEqual(MatchType.subdomain.pattern(for: url), "halcyon.slack.com")
        XCTAssertEqual(MatchType.path.pattern(for: url), "halcyon.slack.com/archives/*")
        XCTAssertEqual(MatchType.exact.pattern(for: url), "https://www.halcyon.slack.com:123/archives/X?a=b")
        XCTAssertEqual(MatchType.path.normalized("https://www.Foo.com/one/two?x=5"), "foo.com/one/two/*")
        XCTAssertNil(MatchType.domain.normalized("    "))
        XCTAssertNil(MatchType.domain.normalized("file:///etc"))
        XCTAssertEqual(URLRouter.smartScope(for: url), .subdomain)
        XCTAssertEqual(URLRouter.smartScope(for: URL(string: "https://docs.foo.com")!), .domain)
    }

    func profile(_ name: String, visible: Bool = true) -> BrowserProfile {
        BrowserProfile(browserBundleID: "test", profileKey: name, detectedName: name,
                       account: nil, displayName: name, colorHex: "#15803D",
                       isVisible: visible, order: 0, browser: "Chrome")
    }

    let url = URL(string: "https://x.example.org")!
    func router(paused: Bool = false, unknown: Int = 0, enabled: Bool = true,
                destination: String? = "A") -> URLRouter {
        let a = profile("A"), b = profile("B"), c = profile("C", visible: false)
        let rule = destination.map { Rule(pattern: "example.org", type: .domain, profileID: profile($0).id) }
        return URLRouter(rules: rule.map { [$0] } ?? [], profiles: [a, b, c], paused: paused,
                         fallbackID: b.id, lastID: a.id, unknown: unknown, optionEnabled: enabled)
    }

    func testPauseBeforeOption() {
        XCTAssertEqual(router(paused: true).route(url, sourceApp: "Mail", modifiers: true), .open(profile("B")))
    }
    func testOptionOverride() {
        XCTAssertEqual(router().route(url, sourceApp: "Mail", modifiers: true), .picker(nil))
        XCTAssertEqual(router(enabled: false).route(url, sourceApp: "Mail", modifiers: true), .open(profile("A")))
    }
    func testUnknown() {
        XCTAssertEqual(router(destination: nil).route(url, sourceApp: "", modifiers: false), .picker(nil))
        XCTAssertEqual(router(unknown: 1, destination: nil).route(url, sourceApp: "", modifiers: false), .open(profile("B")))
        XCTAssertEqual(router(unknown: 2, destination: nil).route(url, sourceApp: "", modifiers: false), .open(profile("A")))
    }
    func testShortcutOnly() {
        let direct = router(unknown: 3, enabled: false, destination: nil)
        XCTAssertEqual(direct.route(url, sourceApp: "", modifiers: false), .open(profile("B")))
        XCTAssertEqual(direct.route(url, sourceApp: "", modifiers: true), .picker(nil))
        XCTAssertEqual(router(unknown: 3).route(url, sourceApp: "", modifiers: false), .open(profile("A")))
        XCTAssertEqual(router(unknown: 3, destination: "C").route(url, sourceApp: "", modifiers: false), .open(profile("B")))
    }
    func testUnavailable() {
        for name in ["C", "removed"] {
            XCTAssertEqual(router(destination: name).route(url, sourceApp: "", modifiers: false), .picker("Profile no longer found"))
            XCTAssertNil(router(destination: name).suggestion(for: url))
        }
    }
    func testSuggestion() {
        XCTAssertEqual(router().suggestion(for: url), profile("A"))
        XCTAssertNil(router().suggestion(for: URL(string: "https://example.net")!))
    }

    func testPersistence() throws {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: path) }
        let store = RuleStore(directory: path)
        XCTAssertTrue(try store.loadRules().isEmpty)
        try store.saveRules(rules)
        XCTAssertEqual(Set(try store.loadRules()), Set(rules))
        var changed = profile("A", visible: false)
        changed.displayName = "Work"
        try store.saveProfiles([changed])
        try store.saveProfiles([profile("B")])
        XCTAssertEqual(try store.merge([profile("A")]), [changed])
        let backup = path.appendingPathComponent("backup.json")
        try store.exportRules(rules, profiles: [changed], to: backup)
        XCTAssertEqual(Set(try store.importRules(from: backup, existing: [rules[0]])), Set(rules))
        try Data("invalid".utf8).write(to: backup)
        XCTAssertThrowsError(try store.importRules(from: backup, existing: []))
    }
}
