// swift-tools-version:5.7
import PackageDescription

// كود نسخة Swift في مجلد swift/. هذا الملف لازم يكون هنا عشان Xcode يلقى المكتبة من رابط المشروع.
let package = Package(
    name: "arabic-match",
    products: [
        .library(name: "ArabicMatch", targets: ["ArabicMatch"])
    ],
    targets: [
        .target(name: "ArabicMatch", path: "swift/Sources"),
        .testTarget(name: "ArabicMatchTests", dependencies: ["ArabicMatch"], path: "swift/Tests"),
    ]
)
