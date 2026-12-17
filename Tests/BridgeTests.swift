import XCTest
@testable import ProfileFlowCore

final class BridgeTests: XCTestCase {
    func testNativeABI() {
        let samples = [
            (#"{"url":"https://a.example.com","rules":[{"pattern":"example.com","type":"domain","on":true},{"pattern":"a.example.com","type":"subdomain","on":true}]}"#, Int32(1)),
            (#"{"url":"https://a.example.com","rules":[{"pattern":"example.com","type":"domain","on":true},{"pattern":"example.com","type":"domain","on":true}]}"#, Int32(0)),
            (#"{"url":"https://example.com","rules":[]}"#, Int32(-1)),
            ("{}", Int32(-2))
        ]
        for (text, expected) in samples {
            let bytes = Array(text.utf8)
            bytes.withUnsafeBufferPointer {
                XCTAssertEqual(profileFlowBestRule($0.baseAddress, Int32($0.count)), expected)
            }
        }
    }
}
