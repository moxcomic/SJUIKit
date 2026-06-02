//
//  SJSQLite3+QueryExtended.swift
//  SJUIKit (Swift 重写)
//
//  Created by 畅三江 on 2019/7/30.
//
//  这里是对 SJSQLite3 的查询扩展.
//

import Foundation

/// "不限制数量" 的范围长度哨兵. 对齐原实现使用的 NSUIntegerMax.
///
/// NSRange.length 在 Swift 中为 Int, 这里以与 ObjC NSUIntegerMax 完全相同的位模式表示,
/// 使得 ObjC 消费方直接传入 `NSMakeRange(0, NSUIntegerMax)` 时也能被正确识别为 "不限制".
private let SJSQLite3UIntegerMaxLength = Int(bitPattern: UInt.max)
private func sj_isNoLimit(_ range: NSRange) -> Bool {
    UInt(bitPattern: range.length) == UInt.max
}

// MARK: - QueryObjectsExtended (结果已转为对应模型)

public extension SJSQLite3 {

    /// 获取满足指定条件的数据(返回的数据已转为相应的模型).
    @objc(objectsForClass:conditions:orderBy:error:)
    func objects(for cls: AnyClass,
                 conditions: [SJSQLite3Condition]?,
                 orderBy orders: [SJSQLite3ColumnOrder]?,
                 error: NSErrorPointer) -> [Any]? {
        objects(for: cls, conditions: conditions, orderBy: orders,
                range: NSRange(location: 0, length: SJSQLite3UIntegerMaxLength), error: error)
    }

    /// 获取满足指定条件及指定数量的数据(可用于分页. 返回的数据已转为相应的模型).
    @objc(objectsForClass:conditions:orderBy:range:error:)
    func objects(for cls: AnyClass,
                 conditions: [SJSQLite3Condition]?,
                 orderBy orders: [SJSQLite3ColumnOrder]?,
                 range: NSRange,
                 error: NSErrorPointer) -> [Any]? {
        var innerError: NSError? = nil
        let results = _rowData(for: cls, resultColumns: ["*"], conditions: conditions, orderBy: orders, range: range, error: &innerError)
        if let innerError = innerError {
            error?.pointee = innerError
            return nil
        }
        return objects(for: cls, rowDatas: results ?? [], error: error)
    }

    /// 查询数量.
    @objc(countOfObjectsForClass:conditions:error:)
    func countOfObjects(for cls: AnyClass,
                        conditions: [SJSQLite3Condition]?,
                        error: NSErrorPointer) -> UInt {
        var innerError: NSError? = nil
        let results = _rowData(for: cls, resultColumns: ["count(*)"], conditions: conditions, orderBy: nil,
                               range: NSRange(location: 0, length: SJSQLite3UIntegerMaxLength), error: &innerError)
        if let innerError = innerError {
            error?.pointee = innerError
            return 0
        }
        return UInt(sj_integerValue(results?.first?["count(*)"]))
    }
}

// MARK: - QueryDataExtended (结果为字典数组, 未转换成模型)

public extension SJSQLite3 {

    /// 获取满足指定条件的数据(返回的数据未做转换).
    @objc(queryDataForClass:resultColumns:conditions:orderBy:error:)
    func queryData(for cls: AnyClass,
                   resultColumns columns: [String]?,
                   conditions: [SJSQLite3Condition]?,
                   orderBy orders: [SJSQLite3ColumnOrder]?,
                   error: NSErrorPointer) -> [[String: Any]]? {
        queryData(for: cls, resultColumns: columns, conditions: conditions, orderBy: orders,
                  range: NSRange(location: 0, length: SJSQLite3UIntegerMaxLength), error: error)
    }

    /// 获取满足指定条件的数据(返回的数据未做转换; 关联列会递归查询其关联表数据).
    @objc(queryDataForClass:resultColumns:conditions:orderBy:range:error:)
    func queryData(for cls: AnyClass,
                   resultColumns columns: [String]?,
                   conditions: [SJSQLite3Condition]?,
                   orderBy orders: [SJSQLite3ColumnOrder]?,
                   range: NSRange,
                   error: NSErrorPointer) -> [[String: Any]]? {
        guard let table = tableInfo(for: cls, error: error) else { return nil }

        var innerError: NSError? = nil
        let results = _rowData(for: cls, resultColumns: columns, conditions: conditions, orderBy: orders, range: range, error: &innerError)
        if let innerError = innerError {
            error?.pointee = innerError
            return nil
        }

        // 找出需要展开的关联列.
        var columnsOfAssociatedTables: [SJSQLiteColumnInfo]? = nil
        if (columns?.count ?? 0) == 0 {
            columnsOfAssociatedTables = table.columnAssociatedTableInfos?.keys.map { $0.column }
        } else {
            var m: [SJSQLiteColumnInfo] = []
            for column in columns ?? [] {
                if let info = table.columnInfo(forColumnName: column), info.associatedTableInfo != nil {
                    m.append(info)
                }
            }
            if !m.isEmpty { columnsOfAssociatedTables = m }
        }

        guard let associatedColumns = columnsOfAssociatedTables, !associatedColumns.isEmpty else {
            return (results ?? []).map { $0 as [String: Any] }
        }

        var datas: [[String: Any]] = []
        datas.reserveCapacity(results?.count ?? 0)
        for rowData in results ?? [] {
            var m: [String: Any] = rowData
            for column in associatedColumns {
                let columnName = column.name ?? ""
                guard let value = rowData[columnName], let subtable = column.associatedTableInfo else { continue }
                let condition: SJSQLite3Condition
                if column.isModelArray {
                    let primaryValues = sj_sqlite3_stmt_get_primary_values_array(value) ?? []
                    condition = SJSQLite3Condition.condition(column: subtable.primaryKey, in: primaryValues)
                } else {
                    condition = SJSQLite3Condition.condition(column: subtable.primaryKey, value: value)
                }

                let sub = queryData(for: subtable.cls, resultColumns: nil, conditions: [condition], orderBy: nil, error: &innerError)
                if let innerError = innerError {
                    error?.pointee = innerError
                    return nil
                }
                if let sub = sub {
                    m[columnName] = sub
                }
            }
            datas.append(m)
        }
        return datas
    }
}

// MARK: - 私有行数据查询(供查询扩展共用)

extension SJSQLite3 {

    /// 行数据查询. 对齐原 `_rowDataForClass:resultColumns:conditions:orderBy:range:error:`.
    func _rowData(for cls: AnyClass,
                  resultColumns columns: [String]?,
                  conditions: [SJSQLite3Condition]?,
                  orderBy orders: [SJSQLite3ColumnOrder]?,
                  range: NSRange,
                  error: inout NSError?) -> [SJSQLite3RowData]? {
        guard let table = tableInfo(for: cls, error: &error) else { return nil }

        var selectColumns = ""
        if (columns?.count ?? 0) != 0 {
            for column in columns ?? [] {
                selectColumns += "\(column),"
            }
            selectColumns.sjsql_deleteSuffix(",")
        } else {
            selectColumns = "*"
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

        var orderBy: String? = nil
        if (orders?.count ?? 0) != 0 {
            var o = ""
            for order in orders ?? [] {
                o += "\(order.order),"
            }
            o.sjsql_deleteSuffix(",")
            orderBy = o
        }

        var limit: String? = nil
        if !sj_isNoLimit(range) {
            limit = "\(range.location), \(range.length)"
        }

        var sql = "SELECT \(selectColumns) FROM '\(table.name)'"
        if let whereClause = whereClause { sql += " WHERE \(whereClause)" }
        if let orderBy = orderBy { sql += " ORDER BY \(orderBy)" }
        if let limit = limit { sql += " LIMIT \(limit)" }
        sql += ";"

        return execInternal(sql, error: &error)
    }
}

