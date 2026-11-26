// swift-tools-version: 5.9
import PackageDescription

// Swift Package Manager support for the Capacitor plugin. The engine frameworks are not in git;
// see ios/Frameworks/README.md. CocoaPods remains the supported path for the demo app.
let package = Package(
    name: "FaceLivenessCapacitor",
    platforms: [.iOS(.v14)],
    products: [
        .library(
            name: "FaceLivenessCapacitor",
            targets: ["FaceLivenessSdkPlugin"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/ionic-team/capacitor-swift-pm.git", from: "7.0.0")
    ],
    targets: [
        .target(
            name: "FaceLivenessSdkPlugin",
            dependencies: [
                .product(name: "Capacitor", package: "capacitor-swift-pm"),
                .product(name: "Cordova", package: "capacitor-swift-pm"),
            ],
            path: "ios/Sources/FaceLivenessSdkPlugin"
        )
    ]
)
