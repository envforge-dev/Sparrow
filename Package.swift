// swift-tools-version: 5.7
import PackageDescription
let package = Package(name: "MathCore", platforms: [.macOS(.v13), .iOS(.v16)], products: [.library(name: "MathCore", targets: ["MathCore"])], targets: [.target(name: "MathCore"), .testTarget(name: "MathCoreTests", dependencies: ["MathCore"])])
