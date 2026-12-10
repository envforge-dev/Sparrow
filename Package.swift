// swift-tools-version: 5.7
import PackageDescription
let package = Package(name: "MathCore", products: [.library(name: "MathCore", targets: ["MathCore"])], targets: [.target(name: "MathCore"), .testTarget(name: "MathCoreTests", dependencies: ["MathCore"])])
