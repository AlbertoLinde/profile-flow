#if SWIFT_PACKAGE
import Foundation

private struct Batch: Decodable {
    struct Entry: Decodable {
        let pattern: String
        let type: MatchType
        let on: Bool
    }
    let url: String
    let rules: [Entry]
}

// The Windows client sends UTF-8 bytes, newest rule first. Return the array
// offset, -1 if unmatched, or -2 for malformed input. No ownership crosses ABI.
@_cdecl("pf_best_rule")
public func profileFlowBestRule(_ bytes: UnsafePointer<UInt8>?, _ count: Int32) -> Int32 {
    guard let bytes, count > 0,
          let batch = try? JSONDecoder().decode(Batch.self, from: Data(bytes: bytes, count: Int(count))),
          let url = URL(string: batch.url), url.host != nil,
          ["https", "http"].contains(url.scheme?.lowercased() ?? "") else { return -2 }
    let rules = batch.rules.enumerated().map { index, value in
        Rule(pattern: value.pattern, type: value.type, profileID: String(index),
             enabled: value.on, origin: .manual(Date(timeIntervalSinceReferenceDate: -Double(index))))
    }
    guard let match = RuleMatcher.best(url, rules: rules) else { return -1 }
    return Int32(match.profileID) ?? -2
}
#endif
