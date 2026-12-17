// Legacy Mac export command: swift tool/make_icon.swift <output.png> [size] [mark]
// Use the same checked-in artwork as setup_ios.sh. No drawing or JPEG conversion.
import Foundation

let arguments = CommandLine.arguments
let output = arguments.count > 1 ? arguments[1] : "icon.png"
let side = arguments.count > 2 ? arguments[2] : "1024"
let source = arguments.count > 3 && arguments[3] == "mark" ? "launch.png" : "icon-1024.png"
let icons = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("icons")
let command = Process()
command.executableURL = URL(fileURLWithPath: "/usr/bin/sips")
command.arguments = ["-z", side, side, icons.appendingPathComponent(source).path, "--out", output]
try command.run()
command.waitUntilExit()
exit(command.terminationStatus)
