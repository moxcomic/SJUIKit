//
//  SJSQLiteCore.swift
//  SJUIKit (Swift 重写)
//
//  Created by 畅三江 on 2019/6/18.
//  Copyright © 2019 SanJiang. All rights reserved.
//
//  这里是一些常用的 sql 操作. 直接链接系统 sqlite3(import SQLite3), 不依赖任何第三方.
//

import Foundation
import SQLite3

// SQLite 在 Swift 中, 文本绑定/拷贝时需要 SQLITE_TRANSIENT, 让其拷贝传入的字符串.
private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

// MARK: - 字符串后缀删除工具

extension String {
    /// 删除指定后缀(若存在). 等价于原 `NSMutableString (SJSQLite3CoreExtended) -sjsql_deleteSuffix:`.
    mutating func sjsql_deleteSuffix(_ str: String) {
        if hasSuffix(str) {
            removeLast(str.count)
        }
    }
}

// MARK: - 名称 / 取值

/// 默认表名 = 类名. 与原 `object_getClassName(cls)` 一致.
func sj_sqlite3_obj_get_default_table_name(_ cls: AnyClass) -> String {
    String(cString: class_getName(cls))
}

/// 过滤值: 对字符串中的单引号进行转义('->''); 对容器递归处理. 与原实现一致.
func sj_sqlite3_obj_filter_obj_value(_ value: Any) -> Any {
    if let s = value as? String {
        return s.replacingOccurrences(of: "'", with: "''")
    }
    if let ns = value as? NSString {
        return ns.replacingOccurrences(of: "'", with: "''")
    }
    if let array = value as? [Any] {
        return array.map { sj_sqlite3_obj_filter_obj_value($0) }
    }
    if let dict = value as? [AnyHashable: Any] {
        var m: [AnyHashable: Any] = [:]
        for (k, v) in dict { m[k] = sj_sqlite3_obj_filter_obj_value(v) }
        return m
    }
    if let set = value as? Set<AnyHashable> {
        var m = Set<AnyHashable>()
        for item in set {
            if let h = sj_sqlite3_obj_filter_obj_value(item) as? AnyHashable { m.insert(h) }
        }
        return m
    }
    return value
}

// MARK: - SQL 语句生成

/// 生成创建表的 sql 语句. 只处理当前表, 不处理相关表.
func sj_sqlite3_stmt_create_table(_ table: SJSQLiteTableInfo) -> String {
    // CREATE TABLE Account ('id' INTEGER PRIMARY KEY AUTOINCREMENT,'user' INTEGER NOT NULL);
    var sql = ""
    let columns = table.columns ?? []
    let last = columns.last
    sql += "CREATE TABLE \(table.name) ("
    for column in columns {
        sql += "'\(column.name ?? "")' \(column.type ?? "")"
        if let constraints = column.constraints { sql += " \(constraints)" }
        if column !== last { sql += "," }
    }
    sql += ");"
    return sql
}

/// 生成插入/更新的 sql 语句. 只处理当前对象, 不处理相关对象.
func sj_sqlite3_stmt_insert_or_update(_ objInfo: SJSQLiteObjectInfo) -> String {
    // REPLACE INTO 'Account' ('id', 'user') VALUES (1, 12);
    var fields = ""
    var values = ""

    let columns = objInfo.table.columns ?? []
    let last = columns.last
    let nsobj = objInfo.obj as? NSObject
    for column in columns {
        guard let value = nsobj?.value(forKey: column.name ?? "") else { continue }

        if column.isAutoincrement, sj_integerValue(value) == 0 { continue }

        // - fields
        fields += "'\(column.name ?? "")'"
        if column !== last { fields += "," }

        // - values
        values += "'\(sj_sqlite3_stmt_get_column_value(column, value))'"
        if column !== last { values += "," }
    }
    fields.sjsql_deleteSuffix(",")
    values.sjsql_deleteSuffix(",")
    return "REPLACE INTO '\(objInfo.table.name)' (\(fields)) VALUES (\(values));"
}

func sj_sqlite3_stmt_get_column_value(_ column: SJSQLiteColumnInfo, _ value: Any) -> String {
    if column.associatedTableInfo == nil {
        return "\(sj_sqlite3_obj_filter_obj_value(value))"
    }
    let subtable = column.associatedTableInfo!
    if column.isModelArray {
        return sj_sqlite3_stmt_get_primary_values_json_string(value, subtable.primaryKey) ?? ""
    } else {
        let subvalue = (value as? NSObject)?.value(forKey: subtable.primaryKey)
        return "\(subvalue ?? "")"
    }
}

/// 取一组模型的主键值, 序列化为 json 字符串. 与原实现一致.
func sj_sqlite3_stmt_get_primary_values_json_string(_ models: Any, _ primaryKey: String) -> String? {
    let array = (models as? [Any]) ?? []
    var subvalues: [Any] = []
    for obj in array {
        if let subvalue = (obj as? NSObject)?.value(forKey: primaryKey) {
            subvalues.append(subvalue)
        }
    }
    guard let data = try? JSONSerialization.data(withJSONObject: subvalues, options: []) else { return nil }
    return String(data: data, encoding: .utf8)
}

/// 将 json 字符串还原为主键值数组. 与原实现一致.
func sj_sqlite3_stmt_get_primary_values_array(_ jsonString: String) -> [Any]? {
    guard let data = jsonString.data(using: .utf8) else { return nil }
    return try? JSONSerialization.jsonObject(with: data, options: [.mutableContainers]) as? [Any]
}

/// 获取最后一行的查询语句(用于自增键计算). 与原实现一致.
func sj_sqlite3_stmt_get_last_row(_ table: SJSQLiteTableInfo) -> String {
    "SELECT * FROM '\(table.name)' ORDER BY \"\(table.primaryKey)\" DESC LIMIT 1;"
}

// MARK: - 数据库操作

/// 打开数据库链接. 返回是否成功; 成功时 db 被赋值.
func sj_sqlite3_obj_open_database(_ path: String, _ db: inout OpaquePointer?) -> Bool {
    let directory = (path as NSString).deletingLastPathComponent
    if !FileManager.default.fileExists(atPath: directory) {
        try? FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true, attributes: nil)
    }
    return sqlite3_open(path, &db) == SQLITE_OK
}

/// 关闭数据库链接.
@discardableResult
func sj_sqlite3_obj_close_database(_ db: OpaquePointer?) -> Bool {
    sqlite3_close(db) == SQLITE_OK
}

/// 执行 sql. 返回结果(行数据数组), 出错时通过 error 返回并返回 nil.
///
/// 与原实现一致: 所有列值均以字符串形式返回(NULL 值对应的列直接缺省, 不写入字典).
@discardableResult
func sj_sqlite3_obj_exec(_ db: OpaquePointer?, _ sql: String, _ error: inout NSError?) -> [[String: String]]? {
    if sql.isEmpty { return nil }

    var results: [[String: String]] = []
    var errmsg: UnsafeMutablePointer<CChar>? = nil

    // 使用回调收集每一行, 行为对齐原 sqlite3_exec + callback.
    let resultsBox = ResultsBox()
    let context = Unmanaged.passUnretained(resultsBox).toOpaque()

    sqlite3_exec(db, sql, { (para, ncolumn, columnvalue, columnname) -> Int32 in
        guard let para = para else { return 0 }
        let box = Unmanaged<ResultsBox>.fromOpaque(para).takeUnretainedValue()
        var row: [String: String] = [:]
        for i in 0..<Int(ncolumn) {
            if let valuePtr = columnvalue?[i], let namePtr = columnname?[i] {
                let name = String(cString: namePtr)
                let value = String(cString: valuePtr)
                row[name] = value
            }
        }
        box.rows.append(row)
        return 0
    }, context, &errmsg)

    results = resultsBox.rows

    #if DEBUG
    let formatter = SJSQLiteDebugDateFormatter.shared
    SJSQLite3Logger.shared.log("SJSQLite: \(formatter.string(from: Date()))\t\(sql)\n")
    if let errmsg = errmsg {
        SJSQLite3Logger.shared.log("SJSQLite: \(formatter.string(from: Date()))\t\(String(cString: errmsg))\n")
    }
    #endif

    if let errmsg = errmsg {
        error = sqlite3_error_make_error(String(cString: errmsg))
        sqlite3_free(errmsg)
        return nil
    }

    return results.isEmpty ? nil : results
}

/// 无 error 输出参数的便捷重载(对齐原 `sj_sqlite3_obj_exec(db, sql, nil)`).
@discardableResult
func sj_sqlite3_obj_exec(_ db: OpaquePointer?, _ sql: String) -> [[String: String]]? {
    var ignored: NSError? = nil
    return sj_sqlite3_obj_exec(db, sql, &ignored)
}

/// 开启事务.
func sj_sqlite3_obj_begin_transaction(_ db: OpaquePointer?) {
    _ = sj_sqlite3_obj_exec(db, "BEGIN TRANSACTION")
}

/// 提交事务.
func sj_sqlite3_obj_commit(_ db: OpaquePointer?) {
    _ = sj_sqlite3_obj_exec(db, "COMMIT")
}

/// 回滚事务.
func sj_sqlite3_obj_rollback(_ db: OpaquePointer?) {
    _ = sj_sqlite3_obj_exec(db, "ROLLBACK")
}

/// 查询某个表是否存在.
func sj_sqlite3_obj_table_exists(_ db: OpaquePointer?, _ name: String) -> Bool {
    sj_sqlite3_obj_exec(db, "SELECT tbl_name FROM sqlite_master WHERE name='\(name)';") != nil
}

/// 删除表.
func sj_sqlite3_obj_drop_table(_ db: OpaquePointer?, _ name: String, _ error: inout NSError?) {
    _ = sj_sqlite3_obj_exec(db, "DROP TABLE \(name);", &error)
}

/// 删除指定的行数据.
func sj_sqlite3_obj_delete_row_datas(_ db: OpaquePointer?, _ table: SJSQLiteTableInfo, _ primaryKeyValues: [Any], _ error: inout NSError?) {
    var values = ""
    let last = primaryKeyValues.last
    for value in primaryKeyValues {
        values += "'\(sj_sqlite3_obj_filter_obj_value(value))'"
        if !((value as AnyObject) === (last as AnyObject)) { values += "," }
    }
    let sql = "DELETE FROM '\(table.name)' WHERE \"\(table.primaryKey)\" in (\(values));"
    _ = sj_sqlite3_obj_exec(db, sql, &error)
}

/// 获取行数据.
func sj_sqlite3_obj_get_row_data(_ db: OpaquePointer?, _ table: SJSQLiteTableInfo, _ primaryKeyValue: Any, _ error: inout NSError?) -> [String: String]? {
    let sql = "SELECT * FROM \(table.name) WHERE \"\(table.primaryKey)\"='\(sj_sqlite3_obj_filter_obj_value(primaryKeyValue))';"
    return sj_sqlite3_obj_exec(db, sql, &error)?.first
}

// MARK: - 内部辅助

/// 行数据收集容器(用于 sqlite3_exec C 回调跨越上下文传递).
private final class ResultsBox {
    var rows: [[String: String]] = []
}

/// DEBUG 日志使用的时间格式化器(线程私有缓存, 等价原 dispatch_once 单例).
/// 内部以 NSLock 保护可变状态, 故标注 @unchecked Sendable.
private final class SJSQLiteDebugDateFormatter: @unchecked Sendable {
    static let shared = SJSQLiteDebugDateFormatter()
    private let formatter: DateFormatter
    private let lock = NSLock()
    private init() {
        formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
    }
    func string(from date: Date) -> String {
        lock.lock(); defer { lock.unlock() }
        return formatter.string(from: date)
    }
}

/// 取整数值. 与 ObjC `[value integerValue]` 行为对齐(支持 NSNumber 与字符串).
func sj_integerValue(_ value: Any?) -> Int {
    if let n = value as? NSNumber { return n.intValue }
    if let s = value as? String { return (s as NSString).integerValue }
    if let ns = value as? NSString { return ns.integerValue }
    if let i = value as? Int { return i }
    return 0
}

