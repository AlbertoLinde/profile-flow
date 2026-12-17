// Run on a clean macOS CI worker after installing the cask.
import AppKit

let bundleID = "com.albertolinde.ProfileFlow"
let appURL = URL(fileURLWithPath: "/Applications/ProfileFlow.app")
guard NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty
else { fatalError("Expected a clean runner") }

let config = NSWorkspace.OpenConfiguration()
config.activates = false
let app = try await NSWorkspace.shared.openApplication(at: appURL, configuration: config)
guard app.bundleIdentifier == bundleID else { fatalError("Wrong bundle") }
for _ in 0..<100 {
    if app.isFinishedLaunching || app.isTerminated { break }
    try await Task.sleep(nanoseconds: 200_000_000)
}
try await Task.sleep(nanoseconds: 3_000_000_000)
guard app.isFinishedLaunching, !app.isTerminated else { fatalError("Startup failed") }
print("ProfileFlow launched from Applications and stayed running")
guard app.terminate() else { fatalError("Quit failed") }
for _ in 0..<50 {
    if app.isTerminated { break }
    try await Task.sleep(nanoseconds: 200_000_000)
}
guard app.isTerminated else { fatalError("Process did not exit") }
