//
//  SJSQLite3ColumnOrder.swift
//  SJUIKit (Swift 重写)
//
//  Created by 畅三江 on 2019/7/26.
//  Copyright © 2019 SanJiang. All rights reserved.
//

import Foundation

/// ORDER BY 排序.
@objc(SJSQLite3ColumnOrder)
public final class SJSQLite3ColumnOrder: NSObject {

    @objc public let order: String

    /// 排序数据.
    ///
    /// - Parameters:
    ///   - column: 依据此列进行排序.
    ///   - ascending: 指定排序方向. (升序 == true `A->Z`, 降序 == false `Z->A`)
    @objc(orderWithColumn:ascending:)
    public static func order(column: String, ascending: Bool) -> SJSQLite3ColumnOrder {
        SJSQLite3ColumnOrder(column: column, ascending: ascending)
    }

    private init(column: String, ascending: Bool) {
        self.order = "\"\(column)\" \(ascending ? "ASC" : "DESC")"
        super.init()
    }
}

