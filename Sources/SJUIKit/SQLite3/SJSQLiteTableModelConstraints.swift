//
//  SJSQLiteTableModelConstraints.swift
//  SJUIKit (Swift 重写)
//
//  Created by 畅三江 on 2019/7/26.
//  Copyright © 2019 SanJiang. All rights reserved.
//

import Foundation
import ObjectiveC.runtime

/// 读取模型类实现的 `SJSQLiteTableModelProtocol` 各项约束.
///
/// 与原 ObjC 实现一致: 通过元类的 `class_respondsToSelector` 判断可选类方法是否实现,
/// 再用 `class_getMethodImplementation` 取得 IMP 并调用. 这样无需模型类形式上声明遵守协议,
/// 与原行为保持严格一致(消费方仅以分类形式实现这些类方法).
final class SJSQLiteTableModelConstraints {

    /// 需要被忽略的系统属性(NSObject 自带), 与原实现一致.
    let objc_sysProperties: [String] = ["hash", "debugDescription", "description"]

    var sql_primaryKey: String?
    var sql_autoincrementlist: [String]?
    var sql_arrayPropertyGenericClass: [String: AnyClass]?
    var sql_customKeyMapper: [String: String]?
    var sql_uniquelist: [String]?
    var sql_whitelist: [String]?
    var sql_blacklist: [String]?
    var sql_notnulllist: [String]?
    var sql_tableName: String?

    init(class cls: AnyClass) {
        guard let meta = object_getClass(cls) else { return }

        sql_blacklist = Self.invokeArray(cls, meta, "sql_blacklist")
        sql_whitelist = Self.invokeArray(cls, meta, "sql_whitelist")
        sql_customKeyMapper = Self.invokeStringDictionary(cls, meta, "sql_customKeyMapper")
        sql_uniquelist = Self.invokeArray(cls, meta, "sql_uniquelist")
        sql_arrayPropertyGenericClass = Self.invokeClassDictionary(cls, meta, "sql_arrayPropertyGenericClass")
        sql_autoincrementlist = Self.invokeArray(cls, meta, "sql_autoincrementlist")
        sql_primaryKey = Self.invokeString(cls, meta, "sql_primaryKey")
        sql_notnulllist = Self.invokeArray(cls, meta, "sql_notnulllist")
        sql_tableName = Self.invokeString(cls, meta, "sql_tableName")
    }

    // MARK: - IMP 调用辅助

    /// 调用返回 id 的无参类方法; 若未实现返回 nil.
    private static func invokeId(_ cls: AnyClass, _ meta: AnyClass, _ name: String) -> Any? {
        let sel = NSSelectorFromString(name)
        guard class_respondsToSelector(meta, sel) else { return nil }
        guard let imp = class_getMethodImplementation(meta, sel) else { return nil }
        typealias Fn = @convention(c) (AnyObject, Selector) -> Unmanaged<AnyObject>?
        let fn = unsafeBitCast(imp, to: Fn.self)
        return fn(cls as AnyObject, sel)?.takeUnretainedValue()
    }

    private static func invokeString(_ cls: AnyClass, _ meta: AnyClass, _ name: String) -> String? {
        invokeId(cls, meta, name) as? String
    }

    private static func invokeArray(_ cls: AnyClass, _ meta: AnyClass, _ name: String) -> [String]? {
        invokeId(cls, meta, name) as? [String]
    }

    private static func invokeStringDictionary(_ cls: AnyClass, _ meta: AnyClass, _ name: String) -> [String: String]? {
        invokeId(cls, meta, name) as? [String: String]
    }

    private static func invokeClassDictionary(_ cls: AnyClass, _ meta: AnyClass, _ name: String) -> [String: AnyClass]? {
        guard let dict = invokeId(cls, meta, name) as? NSDictionary else { return nil }
        var result: [String: AnyClass] = [:]
        for (k, v) in dict {
            if let key = k as? String, let c = v as? AnyClass {
                result[key] = c
            }
        }
        return result.isEmpty ? nil : result
    }
}

