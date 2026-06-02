//
//  SJSQLite3+RemoveExtended.swift
//  SJUIKit (Swift 重写)
//
//  Created by 畅三江 on 2019/7/30.
//  Copyright © 2019 SanJiang. All rights reserved.
//

import Foundation

public extension SJSQLite3 {

    /// 删除满足指定条件的数据. 不可逆. 开启新事务, 出错则回滚.
    @discardableResult
    @objc(removeAllObjectsForClass:conditions:error:)
    func removeAllObjects(for cls: AnyClass,
                          conditions: [SJSQLite3Condition]?,
                          error: NSErrorPointer) -> Bool {
        guard let table = tableInfo(for: cls, error: error) else {
            return false
        }

        var whereClause: String? = nil
        if (conditions?.count ?? 0) != 0 {
            var w = ""
            for obj in conditions ?? [] {
                w += "\(obj.condition) AND "
            }
            w.sjsql_deleteSuffix(" AND ")
            whereClause = w
        }

        // 对齐原实现: 直接将 where(可能为 nil)拼入语句. 原 ObjC 中 where 为 nil 时,
        // `%@` 会输出 "(null)". 这里以同样语义拼接以保持行为一致.
        let sql = "DELETE FROM '\(table.name)' WHERE \(whereClause ?? "(null)");"

        var innerError: NSError? = nil
        _ = execInTransactionInternal(sql, error: &innerError)
        if let innerError = innerError {
            error?.pointee = innerError
            return false
        }
        return true
    }
}

