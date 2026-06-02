//
//  SJSQLite3TableInfoCache.swift
//  SJUIKit (Swift 重写)
//
//  Created by 畅三江 on 2019/7/30.
//

import Foundation

/// 存储 表信息(全局单例缓存).
///
/// 保留 `@objc` + `shared`. 内部使用锁保证线程安全(原实现用 dispatch_semaphore).
@objc(SJSQLite3TableInfoCache)
public final class SJSQLite3TableInfoCache: NSObject, @unchecked Sendable {

    @objc public static let shared = SJSQLite3TableInfoCache()

    private var map: [String: SJSQLiteTableInfo] = [:]
    private let lock = NSLock()

    private override init() { super.init() }

    @objc(getTableInfoForClass:)
    public func getTableInfo(for cls: AnyClass) -> SJSQLiteTableInfo? {
        let clsname = NSStringFromClass(cls)
        if clsname.isEmpty { return nil }

        lock.lock()
        defer { lock.unlock() }
        if let tableInfo = map[clsname] {
            return tableInfo
        }
        let tableInfo = SJSQLiteTableInfo.tableInfo(with: cls)
        // 与原实现一致: 原 `_map[clsname] = nil` 在 NSMutableDictionary 中等价于不写入,
        // 因此生成失败(nil)时不缓存, 下次仍会重试; 成功时写入缓存.
        if let tableInfo = tableInfo {
            map[clsname] = tableInfo
        }
        return tableInfo
    }
}

