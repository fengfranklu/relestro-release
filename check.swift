import Foundation
import AppKit
import CoreGraphics

// Inspect only the application launched by this check on the disposable desktop.
let target = URL(fileURLWithPath: CommandLine.arguments[1]).standardizedFileURL
let launch = NSWorkspace.OpenConfiguration()
launch.activates = true
launch.createsNewApplicationInstance = true
var started: NSRunningApplication?
NSWorkspace.shared.openApplication(at: target, configuration: launch) { app, error in
    if let error = error { print("Launch failed: \(error)"); exit(1) }
    started = app
}
func pumpEvents() { RunLoop.current.run(until: Date().addingTimeInterval(0.4)) }
let deadline = Date().addingTimeInterval(55)
while started == nil && Date() < deadline { pumpEvents() }
guard let app = started, app.bundleURL?.standardizedFileURL.path == target.path else { fatalError("Unexpected app path") }
var shown = false
var titleChecked = false
while Date() < deadline && !app.isTerminated {
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
    for row in list where row["kCGWindowOwnerPID"] as? Int32 == app.processIdentifier {
        guard let bounds = row["kCGWindowBounds"] as? [String: Any],
              let width = bounds["Width"] as? Double, let height = bounds["Height"] as? Double,
              width >= 800 && height >= 520 else { continue }
        if let title = row["kCGWindowName"] as? String, !title.isEmpty {
            if title != "Relestro · Installed" { continue }
            titleChecked = true
        }
        shown = true
    }
    if shown { break }
    pumpEvents()
}
for _ in 0..<7 { pumpEvents() }
guard shown && app.isFinishedLaunching && !app.isTerminated else { fatalError("No live desktop window") }
print("PASS: Launch Services opened installed app, visible window, title checked: \(titleChecked)")
guard app.terminate() else { fatalError("Could not request normal quit") }
let end = Date().addingTimeInterval(18)
while !app.isTerminated && Date() < end { pumpEvents() }
guard app.isTerminated else { fatalError("App did not quit") }
print("PASS: clean quit")
