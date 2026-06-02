//
//  SJSQLiteObjectInfo.swift
//  SJUIKit (Swift 重写)
//
//  Created by 畅三江 on 2019/7/30.
//

import Foundation

/// 对象信息.
///
/// 根据该实例的类遵守的 `SJSQLiteTableModelProtocol` 生成.
/// 行为对齐原 `+objectInfoWithObject:tableInfo:`.
@objc(SJSQLiteObjectInfo)
public final class SJSQLiteObjectInfo: NSObject {

    @objc public let obj: Any
    @objc public let table: SJSQLiteTableInfo
    @objc public private(set) var primaryKeyColumnInfo: SJSQLiteColumnInfo?
    @objc public private(set) var autoincrementColumns: [SJSQLiteColumnInfo]?

    private init(obj: Any, table: SJSQLiteTableInfo) {
        self.obj = obj
        self.table = table
        super.init()
    }

    @objc(objectInfoWithObject:tableInfo:)
    public static func objectInfo(with obj: Any, tableInfo table: SJSQLiteTableInfo) -> SJSQLiteObjectInfo? {
        var autoincrementColumns: [SJSQLiteColumnInfo] = []
        var primaryKeyColumnInfo: SJSQLiteColumnInfo? = nil

        let nsobj = obj as? NSObject

        for column in table.columns ?? [] {
            if column.isPrimaryKey {
                primaryKeyColumnInfo = column
            }
            if column.isAutoincrement {
                autoincrementColumns.append(column)
            }

            if let associatedTableInfo = column.associatedTableInfo {
                // 注意: 与原实现一致, 这里使用 column.name 作为 KVC key.
                let value = nsobj?.value(forKey: column.name ?? "")
                if let value = value {
                    if column.isModelArray {
                        var infos: [SJSQLiteObjectInfo] = []
                        if let array = value as? [Any] {
                            for element in array {
                                if let info = SJSQLiteObjectInfo.objectInfo(with: element, tableInfo: associatedTableInfo) {
                                    infos.append(info)
                                }
                            }
                        }
                        if !infos.isEmpty {
                            column.associatedObjectInfos = infos
                        }
                    } else {
                        if let info = SJSQLiteObjectInfo.objectInfo(with: value, tableInfo: associatedTableInfo) {
                            column.associatedObjectInfos = [info]
                        }
                    }
                }
            }
        }

        let info = SJSQLiteObjectInfo(obj: obj, table: table)
        info.primaryKeyColumnInfo = primaryKeyColumnInfo
        if !autoincrementColumns.isEmpty {
            info.autoincrementColumns = autoincrementColumns
        }
        return info
    }
}

