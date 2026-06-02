//
//  SJSQLite3Condition.swift
//  SJUIKit (Swift 重写)
//
//  Created by 畅三江 on 2019/7/26.
//  Copyright © 2019 SanJiang. All rights reserved.
//

import Foundation

/// 比较关系. 与原 `SJSQLite3Relation` 枚举值完全一致.
@objc(SJSQLite3Relation)
public enum SJSQLite3Relation: Int {
    case lessThanOrEqual = -1       // SJSQLite3RelationLessThanOrEqual
    case equal = 0                  // SJSQLite3RelationEqual
    case greaterThanOrEqual = 1     // SJSQLite3RelationGreaterThanOrEqual
    case unequal = 2                // SJSQLite3RelationUnequal
    case lessThan = 3               // SJSQLite3RelationLessThan
    case greaterThan = 4            // SJSQLite3RelationGreaterThan
}

/// WHERE 条件.
@objc(SJSQLite3Condition)
public final class SJSQLite3Condition: NSObject {

    @objc public let condition: String

    @objc(initWithCondition:)
    public init(condition: String) {
        self.condition = condition
        super.init()
    }

    /// `relation == .equal`
    @objc(conditionWithColumn:value:)
    public static func condition(column: String, value: Any) -> SJSQLite3Condition {
        condition(column: column, relatedBy: .equal, value: value)
    }

    /// 条件操作符.
    ///
    /// - Parameters:
    ///   - column: 指定比较的列名.
    ///   - relation: 比较关系(>=, <=, !=, =, >, <).
    ///   - value: 指定比较的值.
    @objc(conditionWithColumn:relatedBy:value:)
    public static func condition(column: String, relatedBy relation: SJSQLite3Relation, value: Any) -> SJSQLite3Condition {
        var conds = "\"\(column)\" "
        let filtered = sj_sqlite3_obj_filter_obj_value(value)
        switch relation {
        case .lessThanOrEqual:
            conds += "<= '\(filtered)'"
        case .equal:
            conds += "= '\(filtered)'"
        case .greaterThanOrEqual:
            conds += ">= '\(filtered)'"
        case .unequal:
            conds += "!= '\(filtered)'"
        case .lessThan:
            conds += "< '\(filtered)'"
        case .greaterThan:
            conds += "> '\(filtered)'"
        }
        return SJSQLite3Condition(condition: conds)
    }

    /// IN 操作符. 指定一组值, 匹配其中的任意值.
    @objc(conditionWithColumn:in:)
    public static func condition(column: String, in values: [Any]) -> SJSQLite3Condition {
        if values.isEmpty {
            return SJSQLite3Condition(condition: "")
        }
        var conds = "\"\(column)\" IN ("
        let last = values.last
        for value in values {
            let isLast = isSameObject(value, last)
            conds += "'\(sj_sqlite3_obj_filter_obj_value(value))'\(isLast ? "" : ",")"
        }
        conds += ")"
        return SJSQLite3Condition(condition: conds)
    }

    /// NOT IN 操作符. 指定一组值, 匹配不在其中的数据.
    @objc(conditionWithColumn:notIn:)
    public static func condition(column: String, notIn values: [Any]) -> SJSQLite3Condition {
        if values.isEmpty {
            return SJSQLite3Condition(condition: "")
        }
        var conds = "\"\(column)\" NOT IN ("
        let last = values.last
        for value in values {
            let isLast = isSameObject(value, last)
            conds += "'\(sj_sqlite3_obj_filter_obj_value(value))'\(isLast ? "" : ",")"
        }
        conds += ")"
        return SJSQLite3Condition(condition: conds)
    }

    /// BETWEEN 操作符. 匹配某个范围的值.
    @objc(conditionWithColumn:between:and:)
    public static func condition(column: String, between start: Any, and end: Any) -> SJSQLite3Condition {
        var conds = "(\"\(column)\" BETWEEN "
        conds += "\(sj_sqlite3_obj_filter_obj_value(start))"
        conds += " AND "
        conds += "\(sj_sqlite3_obj_filter_obj_value(end))"
        conds += ")"
        return SJSQLite3Condition(condition: conds)
    }

    /// LIKE 模糊匹配.
    @objc(conditionWithColumn:like:)
    public static func condition(column: String, like: String) -> SJSQLite3Condition {
        SJSQLite3Condition(condition: "\(column) LIKE '\(like)'")
    }

    /// 空值匹配.
    @objc(conditionWithIsNullColumn:)
    public static func condition(isNullColumn column: String) -> SJSQLite3Condition {
        SJSQLite3Condition(condition: "\(column) IS NULL")
    }

    /// 判断两个值是否为同一对象(对齐原 `last != value` 的指针比较语义).
    private static func isSameObject(_ a: Any, _ b: Any?) -> Bool {
        guard let b = b else { return false }
        return (a as AnyObject) === (b as AnyObject)
    }
}

