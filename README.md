# SJUIKit

> 一个面向 iOS 的大型 UI 工具库：富文本链式构建、KVO/通知自动移除、轻量 SQLite3 ORM、原生下拉/上拉刷新、分页容器等十余个常用模块，合并为单一 Swift module。

![Platform](https://img.shields.io/badge/platform-iOS%2015%2B-blue)
![Swift](https://img.shields.io/badge/Swift-6.3-orange)
![SPM](https://img.shields.io/badge/SPM-supported-green)
![License](https://img.shields.io/badge/license-MIT-lightgrey)

## 已迁移到 Swift 6.3 + SPM

本库已从早期的 **Objective-C + CocoaPods** 全面重写为 **Swift 6.3（Swift 6 语言模式）+ Swift Package Manager**。

主要变化：

- **15 个模块合并为单一 Swift module `SJUIKit`**：只需 `import SJUIKit` 即可使用全部能力，不再有多个独立 pod / subspec。
- **去除全部第三方依赖**：
  - 原 `YYModel` 的模型映射改用 **Codable**（在 SQLite3 ORM 中以 JSON 转换实现）；
  - 原 `MJRefresh` 的下拉/上拉刷新改用**原生 UIKit** 重写（`Refresh` 模块）；
  - 数据库直接链接系统 `sqlite3`。
- **保留 `@objc` 过渡兼容**：核心类型仍以 `@objc(原类名)` 暴露，选择器与原 ObjC 版尽量保持一致，便于既有 ObjC 消费方（如 `SJBaseVideoPlayer`）平滑过渡。
- iOS 模拟器编译通过（0 error）。

## 模块概览

`import SJUIKit` 后即可使用以下模块（同一 module）：

| 模块 | 作用 |
| --- | --- |
| AttributesFactory | 链式构建 `NSAttributedString`，含正则/区间编辑、文本尺寸测量 |
| ObserverHelper | 自动移除的 KVO / 通知观察；对象 dealloc 回调 |
| SQLite3 | 轻量模型 ORM（增删改查、条件/排序/分页、关联模型、表结构迁移） |
| Refresh | 基于原生 UIKit 的下拉刷新 / 上拉加载 / 占位视图 |
| PageViewController | 分页容器（头部联动）与分页菜单条 `SJPageMenuBar` |
| Queues | RunLoop 任务队列、任务队列、展示队列 |
| AsyncLoad | `UIImageView` / `UIButton` / `UILabel` 等异步加载内容 |
| Base | 基础 VC / Cell / 出现状态观察 / 状态栏管理 |
| CornerMask | 圆角 / 圆形遮罩工具函数 |
| Date | `Date` 常用格式化扩展 |
| Other | `SJApplicationInfo`（设备/版本信息）、对象容器等 |
| Photo / PlaybackListController / Thread / UIMaker 等 | 其他辅助能力 |

## 环境要求

- iOS **15.0+**
- Swift **6.3** / Xcode **16+**（开发验证环境为 Xcode 26.5、Swift 6.3.2）
- 包以 **Swift 6 语言模式**（`swiftLanguageMode(.v6)`）编译

## 安装（Swift Package Manager）

### Xcode

`File > Add Package Dependencies…`，输入仓库地址：

```
https://github.com/moxcomic/SJUIKit.git
```

依赖规则选择 **Branch → `main`**。

### Package.swift

```swift
// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "YourApp",
    platforms: [.iOS(.v15)],
    dependencies: [
        .package(url: "https://github.com/moxcomic/SJUIKit.git", branch: "main")
    ],
    targets: [
        .target(
            name: "YourApp",
            dependencies: [
                .product(name: "SJUIKit", targets: ["SJUIKit"])
            ]
        )
    ]
)
```

> 说明：包内部已通过 `linkerSettings: [.linkedLibrary("sqlite3")]` 自动链接系统 sqlite3，无需在你的工程中额外配置。

## 使用示例

> 以下示例均基于真实公共 API。多数 UI 相关类型标注了 `@MainActor`，请在主线程使用。

### 1. AttributesFactory：链式构建富文本

```swift
import SJUIKit

let text = NSAttributedString.sj_UIKitText { make in
    make.append("Hello ")
        .font(.boldSystemFont(ofSize: 17))
        .textColor(.label)
    make.append("SJUIKit")
        .font(.systemFont(ofSize: 17))
        .textColor(.systemBlue)
}

label.attributedText = text

// 文本尺寸测量（按最大宽度约束）
let size = text.sj_textSize(forPreferredMaxLayoutWidth: 300)
```

> 链式属性（`font` / `textColor` / `backgroundColor` / `kern` / `alignment` / `lineSpacing` …）都是以 block 形式调用，调用后返回可继续链式书写的对象。还支持 `regex`、`range`、`appendImage`、`update` 等高级编辑入口。

### 2. ObserverHelper：自动移除的 KVO / 通知

```swift
import SJUIKit

// 全局函数式 KVO：观察者关联在 target 上，target 销毁时自动移除
let token = sjkvo_observe(player, "currentTime") { target, change in
    // change 为 KVO 变化字典
}
// 需要时也可主动移除
sjkvo_remove(player, token)

// NSObject 扩展式 KVO（observer/target 任一销毁即自动移除）
self.sj_addObserver(someObject, forKeyPath: "state")

// 通知观察（默认主队列，self 释放后自动移除）
self.sj_observe(withNotification: UIApplication.didBecomeActiveNotification,
                target: nil) { obj, note in
    // ...
}

// 对象销毁回调
someObject.sj_addDeallocCallbackTask { obj in
    print("对象已释放")
}
```

### 3. SQLite3：轻量模型 ORM

模型类需为 `NSObject` 子类并实现 `SJSQLiteTableModelProtocol`（至少提供主键）：

```swift
import SJUIKit

final class Person: NSObject, SJSQLiteTableModelProtocol {
    @objc var personId: Int = 0
    @objc var name: String = ""
    @objc var age: Int = 0

    static func sql_primaryKey() -> String? { "personId" }
    // 可选：static func sql_autoincrementlist() -> [String]? { ["personId"] }
    // 可选：static func sql_arrayPropertyGenericClass() -> [String: AnyClass]? { ... }
}

let db = SJSQLite3.shared        // 默认数据库；也可用 init?(databasePath:) 自建

// 保存（insert or update，自动建表/迁移）
var error: NSError?
let p = Person(); p.personId = 1; p.name = "Tom"; p.age = 20
db.save(p, error: &error)

// 主键查询
let one = db.object(for: Person.self, primaryKeyValue: 1, error: &error) as? Person

// 条件 + 排序 + 分页查询（结果已转为模型）
let list = db.objects(
    for: Person.self,
    conditions: [SJSQLite3Condition.condition(column: "age", relatedBy: .greaterThanOrEqual, value: 18)],
    orderBy: [SJSQLite3ColumnOrder.order(column: "age", ascending: false)],
    range: NSRange(location: 0, length: 20),
    error: &error
) as? [Person]

// 计数 / 删除
let count = db.countOfObjects(for: Person.self, conditions: nil, error: &error)
db.removeObject(for: Person.self, primaryKeyValue: 1, error: &error)
```

> 支持的字段类型：整型、浮点型、布尔、`NSString`，以及实现了协议的单个模型或模型数组（关联表会自动递归处理）。条件构造还支持 `in:` / `notIn:` / `between:and:` / `like:` / `isNullColumn:` 等。

### 4. Refresh：原生下拉刷新 / 上拉加载

```swift
import SJUIKit

// 一次性配置头 + 尾刷新与分页
let options = SJRefreshOptions(
    beginPageNum: 1,
    pageSize: 20,
    disabledHeaderRefreshing: false,
    disabledFooterRefreshing: false
) { scrollView, pageNum in
    // 根据 pageNum 拉取数据…
}
tableView.sj_setupRefreshing(options: options)

// 主动触发下拉刷新
tableView.sj_exeHeaderRefreshing()

// 请求结束后，按本次返回的条数结束刷新（用于判断是否还有下一页）
tableView.sj_endRefreshing(itemCount: 20)
```

### 5. Queues：RunLoop 任务队列

```swift
import SJUIKit

// 在主线程 RunLoop 空闲时分帧执行任务，避免卡顿
SJRunLoopTaskQueue.main
    .enqueue { /* 任务 1 */ }?
    .enqueue { /* 任务 2 */ }
```

### 6. PageViewController：分页容器

```swift
import SJUIKit

let pageVC = SJPageViewController(options: nil)
pageVC.dataSource = self   // 实现 SJPageViewControllerDataSource
pageVC.delegate = self      // 可选 SJPageViewControllerDelegate
```

实现数据源提供子控制器数量与各页控制器：

```swift
func numberOfViewControllers(in pageViewController: SJPageViewController) -> UInt { 3 }

func pageViewController(_ pageViewController: SJPageViewController,
                        viewControllerAt index: Int) -> UIViewController {
    childControllers[index]
}
```

配套的 `SJPageMenuBar` 可作为顶部菜单条，支持选中放大、滚动指示器、分布方式等配置。

### 7. 其他小工具

```swift
import SJUIKit

// 日期格式化
let s = Date().sj_yyyy_MM_dd_HH_mm_ss

// 圆角 / 圆形遮罩
SJCornerMaskSetRound(avatarView)

// 应用 / 设备信息
let top = SJApplicationInfo().topViewController
```

## 从原 Objective-C 版迁移须知

- **导入方式变更**：不再 `pod 'SJUIKit'` + 分模块导入，统一改为 SPM 依赖并 `import SJUIKit`。
- **模型层**：SQLite3 ORM 内部以 Codable / JSON 转换替代 `YYModel`；模型仍通过实现 `SJSQLiteTableModelProtocol` 的类方法（`sql_primaryKey` 等）声明约束，行为与原版对齐。受支持的字段类型范围未扩大。
- **刷新层**：`Refresh` 改为原生 UIKit 实现，不再依赖 `MJRefresh`。`sj_setupRefreshing(options:)` 为推荐入口；旧的 `sj_setupRefreshing(pageSize:beginPageNum:refreshingBlock:)` 等方法仍保留但已标记 `@available(*, deprecated)`。
- **平台门槛提升**：最低系统从早期版本提升到 **iOS 15.0**。
- **错误处理风格**：保留 ObjC 的 `NSErrorPointer` 风格出参（如 `save(_:error:)`），Swift 中以 `&error` 传入。
- **并发**：以 Swift 6 语言模式编译，UI 相关类型多标注 `@MainActor`，请在主线程访问。

## License

SJUIKit 基于 **MIT License** 发布，沿用原仓库授权（Copyright © 2018 changsanjiang）。详见 [LICENSE](LICENSE)。
