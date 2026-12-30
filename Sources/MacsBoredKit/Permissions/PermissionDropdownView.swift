#if canImport(AppKit)
import AppKit
import SwiftUI
import MacsShared
import MacsBoredCore

/// The permission dropdown, hanging under System Settings: the app's icon and two numbered steps (drag
/// the icon into the list above, then switch the app on), and whether it is still waiting for the
/// switch; it closes once access is on. The ⋯ menu holds the rare things: reopening the pane,
/// replacing a stale entry, closing.
struct PermissionDropdownView: View {
    let grant: PermissionGrant
    let appName: String
    let appURL: URL
    @ObservedObject var model: PermissionGrantModel
    @State private var hovered = false

    private var canDragApp: Bool { appURL.pathExtension == "app" }

    var body: some View {
        PermissionGuideCard(title: "Allow \(appName)", permissionName: grant.title,
                            steps: ["Drag this icon into the list above.", "Switch \(appName) on in that list."],
                            waiting: "Waiting for access. This closes by itself.",
                            granted: model.granted ? "\(appName) can move your windows and see your keys." : nil) {
            appIcon
        } more: {
            if !model.granted { moreMenu }
        }
    }

    /// The app's icon, and the thing you drag: its payload is the app bundle itself.
    @ViewBuilder private var appIcon: some View {
        let image = MacPlusPlusLogo(size: 52)
            .scaleEffect(hovered && !model.granted ? 1.06 : 1)
            .shadow(color: .black.opacity(hovered ? 0.25 : 0.12), radius: hovered ? 6 : 3, y: 2)
            .animation(.easeOut(duration: 0.12), value: hovered)
        if canDragApp && !model.granted {
            image
                .onDrag { NSItemProvider(contentsOf: appURL) ?? NSItemProvider() }
                .onHover { inside in
                    hovered = inside
                    if inside { NSCursor.openHand.push() } else { NSCursor.pop() }
                }
                .help("Drag \(appName) into the \(grant.title) list")
                .accessibilityLabel("\(appName), drag into the \(grant.title) list")
        } else {
            image.accessibilityHidden(true)
        }
    }

    private var moreMenu: some View {
        Menu {
            Button("Show the \(grant.title) list again", action: model.openSettings)
            Button("Start over", action: model.startOver)
                .help(grant.staleEntryHint(appName: appName))
            Divider()
            Button("Close", action: model.close)
        } label: {
            Image(systemName: "ellipsis.circle")
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("More")
    }
}

#endif
