//
//  SJSQLite3Logger.swift
//  SJUIKit (Swift 重写)
//
//  Created by BlueDancer on 2020/7/17.
//

import Foundation

/// 控制台日志开关. 默认 NO.
///
/// 保留 `@objc` 与单例 `shared`. 属性 `enabledConsoleLog`(getter 为 `isEnabledConsoleLog`)
/// 供 ObjC 消费方使用(SJMediaCacheServer 通过 `.enabledConsoleLog =` 设置).
/// 使用内部锁保证线程安全(单例可被任意线程访问), 满足 Swift6 严格并发要求.
@objc(SJSQLite3Logger)
public final class SJSQLite3Logger: NSObject, @unchecked Sendable {

    @objc public static let shared = SJSQLite3Logger()

    private let lock = NSLock()
    private var _enabledConsoleLog: Bool = false

    /// If yes, the log will be output on the console. The default value is NO.
    ///
    /// 对外 ObjC 属性: 访问器为 `isEnabledConsoleLog` / `setEnabledConsoleLog:`, 与原实现一致.
    @objc(enabledConsoleLog) public var enabledConsoleLog: Bool {
        @objc(isEnabledConsoleLog) get {
            lock.lock(); defer { lock.unlock() }
            return _enabledConsoleLog
        }
        @objc(setEnabledConsoleLog:) set {
            lock.lock(); _enabledConsoleLog = newValue; lock.unlock()
        }
    }

    private override init() { super.init() }

    /// 输出日志. 仅当 enabledConsoleLog 为真时输出(printf 输出, 不带换行控制).
    ///
    /// 该方法为 Swift 变参, 原 ObjC 变参 `addLog:...` 仅在模块内经宏 `SJSQLite3Log` 调用,
    /// 外部消费方不直接调用, 因此不需要 `@objc`(Swift 无法将变参方法暴露为 @objc).
    public func addLog(_ format: String, _ args: CVarArg...) {
        guard enabledConsoleLog else { return }
        let string = String(format: format, arguments: args)
        string.withCString { print(String(cString: $0), terminator: "") }
    }

    /// 便捷内部记录(供核心代码在 DEBUG 下调用).
    func log(_ string: String) {
        guard enabledConsoleLog else { return }
        print(string, terminator: "")
    }
}

