import Cocoa
import FlutterMacOS

/// Runs the assistant's own scripts in Terminal, where the user sees what they
/// do. The app is sandboxed, so it asks Terminal through an Apple event, which
/// macOS lets the user allow or refuse. Only the scripts listed here can run.
final class TerminalChannel {
  private static let terminalId = "com.apple.Terminal"
  private static let scripts = [
    "install": "install_agent_helper.sh",
    "pair": "pair_agent_helper.sh",
  ]

  private let channel: FlutterMethodChannel
  // Sending waits for the user's answer to macOS, so it stays off the main thread.
  private let queue = DispatchQueue(label: "com.litesystems.smartplanner.terminal")

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "smart_planner/terminal", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self, call.method == "run" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let name = call.arguments as? String,
            let file = Self.scripts[name],
            let script = Bundle.main.privateFrameworksURL?
              .appendingPathComponent("App.framework/Resources/flutter_assets/tool/\(file)"),
            FileManager.default.isExecutableFile(atPath: script.path) else {
        result(FlutterError(code: "missing", message: "The script is not in the app.", details: nil))
        return
      }
      self.run(script, result)
    }
  }

  private func run(_ script: URL, _ result: @escaping FlutterResult) {
    func finish(_ error: FlutterError?) {
      DispatchQueue.main.async { result(error) }
    }
    guard let terminal = NSWorkspace.shared.urlForApplication(
      withBundleIdentifier: Self.terminalId) else {
      return finish(FlutterError(code: "missing", message: "Terminal was not found.", details: nil))
    }
    NSWorkspace.shared.openApplication(
      at: terminal, configuration: NSWorkspace.OpenConfiguration()) { [queue] _, error in
      if let error = error {
        return finish(
          FlutterError(code: "failed", message: error.localizedDescription, details: nil))
      }
      queue.async {
        // Terminal's "do script", with the path as one quoted word.
        let event = NSAppleEventDescriptor(
          eventClass: AEEventClass(kAECoreSuite),
          eventID: AEEventID(kAEDoScript),
          targetDescriptor: NSAppleEventDescriptor(bundleIdentifier: Self.terminalId),
          returnID: AEReturnID(kAutoGenerateReturnID),
          transactionID: AETransactionID(kAnyTransactionID))
        let path = script.path.replacingOccurrences(of: "'", with: "'\\''")
        event.setParam(NSAppleEventDescriptor(string: "'\(path)'"), forKeyword: keyDirectObject)
        do {
          _ = try event.sendEvent(options: [.waitForReply, .canInteract], timeout: 120)
          finish(nil)
        } catch let error as NSError {
          let denied = error.code == Int(errAEEventNotPermitted)
          finish(FlutterError(code: denied ? "denied" : "failed",
            message: error.localizedDescription, details: error.code))
        }
      }
    }
  }
}
