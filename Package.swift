// swift-tools-version: 5.10
import PackageDescription

// mac++: one menu-bar app, laid out as Vorssaint is (see NOTICE.md): one target, in folders.
//   • App      , the app delegate, the menu-bar item, and the runtime that starts and stops each feature.
//   • Core     , what everything shares: the feature catalog, permissions, saved defaults, the settings files' JSON.
//   • Services , what each feature does, a singleton each: MacsPane (windows) and MacsBored (keys), with
//                their pure logic beside them.
//   • UI       , the panel under the menu-bar icon, Settings, onboarding, and each tool's own surfaces.
//   • Support  , launch flags, the settings files' commands and developer renders.
// `swift run mac-plus-plus` runs it; the signed .app is built by Xcode from project.yml, from the same files.
let package = Package(
    name: "MacPlusPlus",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "mac-plus-plus", targets: ["MacPlusPlus"]),
    ],
    targets: [
        .executableTarget(name: "MacPlusPlus"),
        .testTarget(name: "MacPlusPlusTests", dependencies: ["MacPlusPlus"]),
    ]
)
