//
//  SJSQLiteColumnInfo.swift
//  SJUIKit (Swift 重写)
//
//  Created by 畅三江 on 2019/7/26.
//  Copyright © 2019 SanJiang. All rights reserved.
//

import Foundation

/// 列信息.
///
/// 原 ObjC 版本通过关联对象(objc_setAssociatedObject)在分类中扩展了
/// `associatedTableInfo`(表信息)与 `associatedObjectInfos`(对象信息),
/// Swift 重写直接合并为普通存储属性.
///
/// 保留 `@objc` 与原类名/属性名, 供仍是 ObjC 的核心函数与消费方使用.
@objc(SJSQLiteColumnInfo)
public final class SJSQLiteColumnInfo: NSObject, NSCopying {

    /// e.g. ID
    @objc public var name: String?

    /// e.g. INTEGER
    @objc public var type: String?

    /// e.g. PRIMARY KEY NOT NULL
    @objc public var constraints: String?

    /// 当前列映射的属性
    @objc public var property: String?

    @objc public var isModelArray: Bool = false
    @objc public var isJsonString: Bool = false
    @objc public var isPrimaryKey: Bool = false
    @objc public var isAutoincrement: Bool = false

    /// 关联的表信息(当该列对应的属性是另一个模型/模型数组时存在).
    ///
    /// 对应原 `SJSQLiteColumnInfo (SJSQLiteTableInfoExtended).associatedTableInfo`.
    public var associatedTableInfo: SJSQLiteTableInfo?

    /// 关联的对象信息(当该列对应属性为关联模型/模型数组, 且对象上有值时存在).
    ///
    /// 对应原 `SJSQLiteColumnInfo (SJSQLiteObjectInfoExtended).associatedObjectInfos`.
    public var associatedObjectInfos: [SJSQLiteObjectInfo]?

    public override var description: String {
        "SJSQLiteColumnInfo:<\(Unmanaged.passUnretained(self).toOpaque())> { name: \(name ?? "nil"), type: \(type ?? "nil"), constraints: \(constraints ?? "nil") };"
    }

    // 原实现 copyWithZone: 直接返回 self(浅拷贝/不可变语义), 保持一致.
    public func copy(with zone: NSZone? = nil) -> Any {
        return self
    }
}

