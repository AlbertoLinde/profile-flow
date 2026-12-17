// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "ProfileFlow",
    platforms: [.macOS(.v14)],
    products: [.library(name: "ProfileFlowCore", type: .dynamic, targets: ["ProfileFlowCore"])],
    targets: [
        .target(name: "ProfileFlowCore", path: "Engine",
                resources: [.copy("public_suffix_list.dat"), .copy("public_suffix.md")]),
        .testTarget(name: "ProfileFlowTests", dependencies: ["ProfileFlowCore"], path: "Tests")
    ]
)

