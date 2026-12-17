// Run on a clean macOS CI worker after installing the cask.
import AppKit

let bundleID = "com.albertolinde.ProfileFlow"
let appURL = URL(fileURLWithPath: "/Applications/ProfileFlow.app")
guard NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty
else { fatalError("Expected a clean runner") }

let config = NSWorkspace.OpenConfiguration()
config.activates = false
var launched: NSRunningApplication?
NSWorkspace.shared.openApplication(at: appURL, configuration: config) { running, error in
    if let error { fatalError(error.localizedDescription) }
    launched = running
}
func wait(_ interval: TimeInterval) {
    RunLoop.main.run(until: Date().addingTimeInterval(interval))
}
for _ in 0..<150 {
    if launched != nil { break }
    wait(0.2)
}
guard let app = launched else { fatalError("Launch timed out") }
guard app.bundleIdentifier == bundleID else { fatalError("Wrong bundle") }
for _ in 0..<100 {
    if app.isFinishedLaunching || app.isTerminated { break }
    wait(0.2)
}
wait(3)
guard app.isFinishedLaunching, !app.isTerminated else { fatalError("Startup failed") }
print("ProfileFlow launched from Applications and stayed running")
guard app.terminate() else { fatalError("Quit failed") }
for _ in 0..<50 {
    if app.isTerminated { break }
    wait(0.2)
}
guard app.isTerminated else { fatalError("Process did not exit") }
