import AppKit
import SwiftUI

/// `--export-icon <dir>`: the app icon's faces (1024 px), its marks layer and the menu-bar glyph, from
/// the drawing code, for `scripts/make_icon.sh`.
enum IconExport {
    @MainActor static func runIfRequested(arguments: [String]) -> Bool {
        guard let flag = arguments.firstIndex(of: "--export-icon"), flag + 1 < arguments.count else { return false }
        let directory = URL(fileURLWithPath: arguments[flag + 1], isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        func write<V: View>(_ view: V, _ name: String, scale: CGFloat = 1) {
            let renderer = ImageRenderer(content: view)
            renderer.scale = scale
            guard let tiff = renderer.nsImage?.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) else { return }
            try? rep.representation(using: .png, properties: [:])?.write(to: directory.appendingPathComponent(name))
        }
        for (face, name) in [(ColorScheme.dark, "dark"), (.light, "light")] {
            write(MacPlusPlusLogo(size: 1024, iconCanvas: true, face: face), "icon-1024-\(name).png")
            write(MacPlusPlusLogo(size: 1024 * 0.72, face: face, marksOnly: true).frame(width: 1024, height: 1024),
                  "marks-\(name).png")
        }
        for filled in [false, true] {
            write(MacPlusPlusGlyph(filled: filled).frame(width: 18, height: 18).foregroundStyle(.black),
                  "glyph-menu-bar\(filled ? "-passing" : "")@2x.png", scale: 2)
        }
        return true
    }
}
