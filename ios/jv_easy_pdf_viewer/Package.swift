// swift-tools-version: 5.9
// The swift-tools-version declares the minimum version of Swift required to
// build this Swift Package. Flutter's Swift Package Manager integration
// requires Xcode 15+ (Swift 5.9+).

import PackageDescription

let package = Package(
    name: "jv_easy_pdf_viewer",
    platforms: [
        .iOS("15.0"),
    ],
    products: [
        .library(name: "jv-easy-pdf-viewer", targets: ["jv_easy_pdf_viewer"]),
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework"),
    ],
    targets: [
        .target(
            name: "jv_easy_pdf_viewer",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
            ],
            resources: [
                .process("PrivacyInfo.xcprivacy"),
            ],
            cSettings: [
                .headerSearchPath("include/jv_easy_pdf_viewer"),
            ]
        ),
    ]
)
