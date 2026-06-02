// swift-tools-version:6.0
import PackageDescription

// P1 SJUIKit 转 Swift 6.3: 15 模块合为单一 Swift module。
// 第三方已去除: YYModel -> Codable(SQLite3), MJRefresh -> 原生(Refresh)。链接系统 sqlite3。
let package = Package(
    name: "SJUIKit",
    platforms: [.iOS(.v15)],
    products: [.library(name: "SJUIKit", targets: ["SJUIKit"])],
    targets: [
        .target(
            name: "SJUIKit",
            path: "Sources/SJUIKit",
            swiftSettings: [.swiftLanguageMode(.v6)],
            linkerSettings: [.linkedLibrary("sqlite3")]
        )
    ]
)
