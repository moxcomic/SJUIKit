//
//  SJSQLiteTableInfo.swift
//  SJUIKit (Swift 重写)
//
//  Created by 畅三江 on 2019/7/26.
//  Copyright © 2019 SanJiang. All rights reserved.
//
//  这里重建原基于 YYModel(YYClassInfo) 的表结构反射映射, 改用 ObjC 运行时(见 SJSQLiteRuntime).
//  务必逐步对齐原 SJSQLiteTableInfo.m 的列生成、类型判定与约束拼接行为.
//

import Foundation

/// SQLite 列类型常量, 与原实现字符串完全一致.
private enum SJSQLITEColumnType {
    static let INTEGER = "INTEGER"
    static let FLOAT = "FLOAT"
    static let BLOB = "BLOB"
    static let TEXT = "TEXT"
}

/// 包装 AnyClass 使其可哈希, 等价于原 `NSSet<Class>` 的去重语义(以类对象身份为准).
public struct SJSQLiteClassBox: Hashable {
    public let cls: AnyClass
    public init(_ cls: AnyClass) { self.cls = cls }
    public static func == (lhs: SJSQLiteClassBox, rhs: SJSQLiteClassBox) -> Bool {
        lhs.cls === rhs.cls
    }
    public func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(cls))
    }
}

/// 表信息.
///
/// 根据该类遵守的 `SJSQLiteTableModelProtocol` 生成, 并不一定是数据库中对应的表信息.
@objc(SJSQLiteTableInfo)
public final class SJSQLiteTableInfo: NSObject {

    @objc public private(set) var cls: AnyClass = NSObject.self
    @objc public private(set) var name: String = ""
    @objc public private(set) var primaryKey: String = ""
    @objc public private(set) var columns: [SJSQLiteColumnInfo]?
    /// 列 -> 关联表信息. 对应原 NSDictionary<SJSQLiteColumnInfo *, SJSQLiteTableInfo *>.
    public private(set) var columnAssociatedTableInfos: [SJSQLiteColumnInfoKey: SJSQLiteTableInfo]?

    /// 相关的所有的类(去重集合). 内部存储.
    private var allClassesSet: Set<SJSQLiteClassBox> = []

    /// 相关的所有的类. 对外提供类对象数组, 供 SJSQLite3 检出/创建相关表时遍历.
    public var allClasses: [AnyClass] {
        allClassesSet.map { $0.cls }
    }

    private override init() { super.init() }

    /// 生成表信息. 行为对齐原 `+tableInfoWithClass:`.
    @objc(tableInfoWithClass:)
    public static func tableInfo(with cls: AnyClass) -> SJSQLiteTableInfo? {
        let cons = SJSQLiteTableModelConstraints(class: cls)
        guard let primaryKey = cons.sql_primaryKey, !primaryKey.isEmpty else {
            return nil
        }

        let tablename = cons.sql_tableName ?? sj_sqlite3_obj_get_default_table_name(cls)
        var associatedTableInfos: [SJSQLiteColumnInfoKey: SJSQLiteTableInfo] = [:]
        var columns: [SJSQLiteColumnInfo] = []
        var allClasses: Set<SJSQLiteClassBox> = []

        // 自子类向父类逐层遍历属性, 与原实现一致.
        let propertyInfos = SJSQLiteRuntime.properties(of: cls)
        for property in propertyInfos {
            if property.name.isEmpty { continue }
            // setter 不可写则跳过(对齐 class_respondsToSelector(cls, property.setter)).
            guard let setter = property.setter, class_respondsToSelector(cls, setter) else { continue }
            if cons.objc_sysProperties.contains(property.name) { continue }
            if let blacklist = cons.sql_blacklist, blacklist.contains(property.name) { continue }
            if let whitelist = cons.sql_whitelist, !whitelist.contains(property.name) { continue }

            // 不支持的类型: 直接跳过(对齐原 switch 中的 continue 分支).
            if property.type == .unknown { continue }

            // Column
            let columnInfo = SJSQLiteColumnInfo()
            columnInfo.property = property.name
            columnInfo.name = cons.sql_customKeyMapper?[property.name] ?? property.name

            switch property.type {
            case .bool:
                columnInfo.type = SJSQLITEColumnType.BLOB
            case .integer:
                columnInfo.type = SJSQLITEColumnType.INTEGER
            case .floatingPoint:
                columnInfo.type = SJSQLITEColumnType.FLOAT
            case .object:
                if property.clsIsSubclassOfNSArray {
                    // 数组容器: 需要 sql_arrayPropertyGenericClass 提供泛型.
                    if let generics = cons.sql_arrayPropertyGenericClass {
                        for key in generics.keys {
                            if key == property.name {
                                let genericClass: AnyClass = generics[key]!
                                if let associatedTableInfo = SJSQLiteTableInfo.tableInfo(with: genericClass) {
                                    allClasses.insert(SJSQLiteClassBox(associatedTableInfo.cls))
                                    allClasses.formUnion(associatedTableInfo.allClassesSet)
                                    associatedTableInfos[SJSQLiteColumnInfoKey(columnInfo)] = associatedTableInfo
                                    columnInfo.isModelArray = true
                                    columnInfo.type = SJSQLITEColumnType.TEXT
                                    columnInfo.associatedTableInfo = associatedTableInfo
                                }
                                break
                            }
                        }
                    }
                } else if property.clsIsSubclassOfNSString {
                    columnInfo.type = SJSQLITEColumnType.TEXT
                } else {
                    // 单个关联对象.
                    var associatedTableInfo: SJSQLiteTableInfo? = nil
                    if let propertyCls = property.cls {
                        for existing in columns {
                            if let existingCls = existing.associatedTableInfo?.cls as? NSObject.Type,
                               existingCls.isSubclass(of: propertyCls) {
                                associatedTableInfo = existing.associatedTableInfo
                                break
                            }
                        }
                        if associatedTableInfo == nil {
                            associatedTableInfo = SJSQLiteTableInfo.tableInfo(with: propertyCls)
                        }
                    }

                    if let associatedTableInfo = associatedTableInfo {
                        allClasses.insert(SJSQLiteClassBox(associatedTableInfo.cls))
                        allClasses.formUnion(associatedTableInfo.allClassesSet)
                        associatedTableInfos[SJSQLiteColumnInfoKey(columnInfo)] = associatedTableInfo
                        columnInfo.type = SJSQLITEColumnType.INTEGER
                        columnInfo.associatedTableInfo = associatedTableInfo
                    }
                }
            case .unknown:
                break
            }

            // 类型未确定的列: 跳过(对齐原 `if (columnInfo.type == nil) continue;`).
            guard columnInfo.type != nil else { continue }

            // Constraints. 顺序对齐原实现: PRIMARY KEY -> AUTOINCREMENT -> NOT NULL -> UNIQUE -> REFERENCES.
            var constraints = ""
            if columnInfo.name == cons.sql_primaryKey {
                constraints += " PRIMARY KEY"
                columnInfo.isPrimaryKey = true
            }

            if let list = cons.sql_autoincrementlist {
                for key in list where columnInfo.name == key {
                    constraints += " AUTOINCREMENT"
                    columnInfo.isAutoincrement = true
                }
            }

            if let list = cons.sql_notnulllist {
                for key in list where columnInfo.name == key {
                    constraints += " NOT NULL"
                    break
                }
            }

            if let list = cons.sql_uniquelist {
                for key in list where columnInfo.name == key {
                    constraints += " UNIQUE"
                    break
                }
            }

            if let tableInfo = columnInfo.associatedTableInfo, !property.clsIsSubclassOfNSArray {
                constraints += " REFERENCES '\(tableInfo.name)' ('\(tableInfo.primaryKey)')"
            }

            if !constraints.isEmpty {
                columnInfo.constraints = constraints
            }

            columns.append(columnInfo)
        }

        if columns.count < 1 { return nil }

        allClasses.insert(SJSQLiteClassBox(cls))

        let info = SJSQLiteTableInfo()
        info.cls = cls
        info.columns = columns
        info.name = tablename
        info.primaryKey = primaryKey
        info.allClassesSet = allClasses
        if !associatedTableInfos.isEmpty {
            info.columnAssociatedTableInfos = associatedTableInfos
        }
        return info
    }

    public override var description: String {
        "SJSQLiteTable:<\(Unmanaged.passUnretained(self).toOpaque())> { \(columns ?? []) }"
    }

    @objc(columnInfoForProperty:)
    public func columnInfo(forProperty key: String) -> SJSQLiteColumnInfo? {
        columns?.first { $0.property == key }
    }

    @objc(columnInfoForColumnName:)
    public func columnInfo(forColumnName key: String) -> SJSQLiteColumnInfo? {
        columns?.first { $0.name == key }
    }
}

/// 用于将 `SJSQLiteColumnInfo`(引用类型)作为字典 key, 等价于原 NSDictionary 以指针为键的语义.
public struct SJSQLiteColumnInfoKey: Hashable {
    public let column: SJSQLiteColumnInfo
    public init(_ column: SJSQLiteColumnInfo) { self.column = column }
    public static func == (lhs: SJSQLiteColumnInfoKey, rhs: SJSQLiteColumnInfoKey) -> Bool {
        lhs.column === rhs.column
    }
    public func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(column))
    }
}

