// Execute the actual installed binary on an isolated macOS runner. Observe
// only its own windows. No Accessibility permission or real URL is needed.
import AppKit

let binary = URL(fileURLWithPath: "/Applications/ProfileFlow.app/Contents/MacOS/ProfileFlow")
let child = Process()
child.executableURL = binary
try child.run()
let pid = child.processIdentifier
print("Launched installed ProfileFlow with PID \(pid)")
func hasWelcomeWindow() -> Bool {
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
    let rows = list as? [[String: Any]] ?? []
    return rows.contains { row in
        guard row[kCGWindowOwnerPID as String] as? Int32 == pid,
              let bounds = row[kCGWindowBounds as String] as? [String: Any],
              let w = bounds["Width"] as? Double, let h = bounds["Height"] as? Double
        else { return false }
        return w >= 650 && h >= 450
    }
}
func observe() -> Bool {
    let deadline = Date().addingTimeInterval(45)
    while child.isRunning && Date() < deadline {
        if hasWelcomeWindow() {
            Thread.sleep(forTimeInterval: 3)
            return child.isRunning && hasWelcomeWindow()
        }
        Thread.sleep(forTimeInterval: 0.25)
    }
    return false
}
let visible = observe()
if !child.isRunning {
    print("Unexpected exit status \(child.terminationStatus)")
    exit(1)
}
child.terminate()
child.waitUntilExit()
guard visible else {
    print("No visible ProfileFlow welcome window on the macOS desktop")
    exit(1)
}
print("Installed ProfileFlow displayed its welcome window and stayed running")
