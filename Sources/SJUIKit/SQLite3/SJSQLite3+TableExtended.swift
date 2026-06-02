//
//  SJSQLite3+TableExtended.swift
//  SJUIKit (Swift 重写)
//
//  Created by BlueDancer on 2020/5/16.
//

import Foundation

public extension SJSQLite3 {

    /// 查询表中是否包含某列.
    ///
    /// - Parameters:
    ///   - column: 指定列名.
    ///   - cls: 数据库表所对应的类(必须实现 `SJSQLiteTableModelProtocol.sql_primaryKey`).
    @objc(containsColumn:inTableForClass:)
    func containsColumn(_ column: String, inTableForClass cls: AnyClass) -> Bool {
        guard let tableInfo = tableInfo(for: cls, error: nil) else { return false }

        var error: NSError? = nil
        let result = execInternal("PRAGMA table_info('\(tableInfo.name)');", error: &error)
        if error != nil { return false }

        for row in result ?? [] {
            if row["name"] == column {
                return true
            }
        }
        return false
    }
}

