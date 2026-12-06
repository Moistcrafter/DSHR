#if DEBUG
import UIKit

@MainActor
func captureComposer(_ state: String, in view: UIView) {
    guard ProcessInfo.processInfo.arguments.contains("--capture-composer") else { return }
    DispatchQueue.main.async { [weak view] in
        guard let view, let window = view.window else { return }
        precondition(!CKComposerKitImageIsLoaded(), "ChatKit or BubbleKit was loaded during composer verification")
        window.layoutIfNeeded()
        let directory = URL.documentsDirectory.appending(path: "ComposerHierarchy")
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        do {
            try CKHierarchy(window).write(to: directory.appending(path: state + ".txt"), atomically: true, encoding: .utf8)
        } catch {
            NSLog("Composer hierarchy capture failed: %@", error.localizedDescription)
        }
    }
}
#endif
