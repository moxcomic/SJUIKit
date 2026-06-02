//
//  SJSQLite3.swift
//  SJUIKit (Swift 重写)
//
//  Created by 畅三江 on 2019/7/30.
//  Copyright © 2019 SanJiang. All rights reserved.
//
//  数据库模型映射及增删改查.
//
//  - 模型类需实现 `SJSQLiteTableModelProtocol`.
//  - 模型中的数据支持的类型包括: 整型, 浮点型, 布尔值, NSString, 单个模型或数组(涉及到的模型类需实现协议).
//  - 注意: 除以上类型, 未来不会扩展或支持其他的类型.
//  - 更多方法, 请查看各扩展(extension).
//

import Foundation
import SQLite3

/// 行数据类型. 对齐原 `typedef NSDictionary SJSQLite3RowData;`
/// (exec 返回的列值均为字符串, 故为 [String: String]).
public typealias SJSQLite3RowData = [String: String]

@objc(SJSQLite3)
public final class SJSQLite3: NSObject, @unchecked Sendable {

    // MARK: - 单例 / 初始化

    @objc(shared)
    public static let shared: SJSQLite3 = {
        let documents = NSSearchPathForDirectoriesInDomains(.documentDirectory, .userDomainMask, true)[0]
        var defaultPath = (documents as NSString).appendingPathComponent("com.sj.databasesDefaultFolder")
        defaultPath = (defaultPath as NSString).appendingPathComponent("sjdb.db")
        // shared 路径固定有效, 强制解包对齐原行为.
        return SJSQLite3(databasePath: defaultPath)!
    }()

    let tableClassCache = SJSQLite3TableClassCache()
    private let lock = DispatchSemaphore(value: 1)
    @objc public private(set) var dbPath: String = ""
    private var db: OpaquePointer?

    @objc(initWithDatabasePath:)
    public init?(databasePath dbPath: String) {
        var database: OpaquePointer? = nil
        if sj_sqlite3_obj_open_database(dbPath, &database) == false {
            return nil
        }
        self.dbPath = dbPath
        self.db = database
        super.init()
    }

    deinit {
        #if DEBUG
        SJSQLite3Logger.shared.log("\(#line) - \(#function)\n")
        #endif
        sj_sqlite3_obj_close_database(db)
    }

    // MARK: - 锁 / 事务辅助

    private func sjLock() { lock.wait() }
    private func sjUnlock() { lock.signal() }

    private func transactionBegin() {
        sjLock()
        sj_sqlite3_obj_begin_transaction(db)
    }
    private func transactionRollback() {
        sj_sqlite3_obj_rollback(db)
        sjUnlock()
    }
    private func transactionCommit() {
        sj_sqlite3_obj_commit(db)
        sjUnlock()
    }

    // MARK: - Common Methods

    /// 将对象数据保存到数据库表中(insert or update). 开启新事务, 出错则回滚.
    @discardableResult
    @objc(save:error:)
    public func save(_ object: Any?, error: NSErrorPointer) -> Bool {
        if let array = object as? [Any] {
            return saveObjects(array, error: error)
        }
        return saveObjects(object != nil ? [object!] : [], error: error)
    }

    /// 将对象集合保存到数据库表中(insert or update). 开启新事务, 出错则回滚.
    @discardableResult
    @objc(saveObjects:error:)
    public func saveObjects(_ objectArray: [Any], error: NSErrorPointer) -> Bool {
        if objectArray.isEmpty {
            error?.pointee = sqlite3_error_invalid_parameter()
            return false
        }

        transactionBegin()
        if let innerError = _insertOrUpdateObjects(objectArray) {
            error?.pointee = innerError
            transactionRollback()
            return false
        }
        transactionCommit()
        return true
    }

    /// 更新数据(update). 请确保数据已存在. 开启新事务, 出错则回滚.
    @discardableResult
    @objc(update:forKeys:error:)
    public func update(_ object: Any?, forKeys properties: [String], error: NSErrorPointer) -> Bool {
        if object == nil || properties.isEmpty {
            error?.pointee = sqlite3_error_invalid_parameter()
            return false
        }
        return updateObjects([object!], forKeys: properties, error: error)
    }

    /// 更新数据(update). 请确保数据已存在. 开启新事务, 出错则回滚.
    @discardableResult
    @objc(update:forKey:error:)
    public func update(_ object: Any?, forKey property: String, error: NSErrorPointer) -> Bool {
        if object == nil || property.isEmpty {
            error?.pointee = sqlite3_error_invalid_parameter()
            return false
        }
        return update(object, forKeys: [property], error: error)
    }

    /// 更新数据(update). 请确保数据已存在. 开启新事务, 出错则回滚.
    @discardableResult
    @objc(updateObjects:forKeys:error:)
    public func updateObjects(_ objectArray: [Any], forKeys properties: [String], error: NSErrorPointer) -> Bool {
        if objectArray.isEmpty || properties.isEmpty {
            error?.pointee = sqlite3_error_invalid_parameter()
            return false
        }

        transactionBegin()
        var innerError: NSError? = nil
        for object in objectArray {
            let objectInfo = objectInfo(with: object, error: &innerError)
            if innerError != nil { break }
            if let objectInfo = objectInfo {
                innerError = _update(objectInfo, forKeys: properties)
                if innerError != nil { break }
            }
        }

        if let innerError = innerError {
            error?.pointee = innerError
            transactionRollback()
            return false
        }
        transactionCommit()
        return true
    }

    /// 获取指定主键值所对应的对象. 不存在时返回 nil.
    @objc(objectForClass:primaryKeyValue:error:)
    public func object(for cls: AnyClass, primaryKeyValue: Any, error: NSErrorPointer) -> Any? {
        guard let table = tableInfo(for: cls, error: error) else { return nil }

        var innerError: NSError? = nil
        var result: Any? = nil
        sjLock()
        let rowData = sj_sqlite3_obj_get_row_data(db, table, primaryKeyValue, &innerError)
        if innerError == nil {
            result = _transformRowData(rowData, toObjectOfClass: cls, error: &innerError)
        }

        if let innerError = innerError {
            error?.pointee = innerError
            sjUnlock()
            return nil
        }
        sjUnlock()
        return result
    }

    /// 删除某个类对应的表存储的所有数据(删除表). 不可逆. 开启新事务, 出错则回滚.
    @discardableResult
    @objc(removeAllObjectsForClass:error:)
    public func removeAllObjects(for cls: AnyClass, error: NSErrorPointer) -> Bool {
        guard let table = tableInfo(for: cls, error: error) else { return false }

        transactionBegin()
        var innerError: NSError? = nil
        sj_sqlite3_obj_drop_table(db, table.name, &innerError)
        if let innerError = innerError {
            error?.pointee = innerError
            transactionRollback()
            return false
        }
        tableClassCache.remove(cls)
        transactionCommit()
        return true
    }

    /// 删除指定主键值的数据. 不可逆. 开启新事务, 出错则回滚.
    @discardableResult
    @objc(removeObjectForClass:primaryKeyValue:error:)
    public func removeObject(for cls: AnyClass, primaryKeyValue value: Any, error: NSErrorPointer) -> Bool {
        removeObjects(for: cls, primaryKeyValues: [value], error: error)
    }

    /// 删除指定主键值集合的数据. 不可逆. 开启新事务, 出错则回滚.
    @discardableResult
    @objc(removeObjectsForClass:primaryKeyValues:error:)
    public func removeObjects(for cls: AnyClass, primaryKeyValues: [Any], error: NSErrorPointer) -> Bool {
        guard let table = tableInfo(for: cls, error: error) else { return false }

        transactionBegin()
        // 注意: 严格对齐原实现(包含其既有行为) —— 原 ObjC 代码把外部 error 传给删除函数,
        // 之后却判断从未被赋值的 inner_error(始终为 nil), 因此即使删除失败也会提交事务并返回 YES.
        // 删除产生的错误仍会通过外部 error 指针返回. 这里保持等价行为.
        var deleteError: NSError? = error?.pointee
        sj_sqlite3_obj_delete_row_datas(db, table, primaryKeyValues, &deleteError)
        error?.pointee = deleteError
        transactionCommit()
        return true
    }

    // MARK: - Core (对应原 SJSQLite3+Private.h 的 SJSQLite3 (Core) 分类)

    /// 执行自定义 sql(适合查询). 返回结果需用 `objects(for:rowDatas:error:)` 转换为模型.
    @objc(exec:error:)
    public func exec(_ sql: String, error: NSErrorPointer) -> [SJSQLite3RowData]? {
        sjLock()
        var innerError: NSError? = nil
        let result = sj_sqlite3_obj_exec(db, sql, &innerError)
        if let innerError = innerError {
            error?.pointee = innerError
        }
        sjUnlock()
        return result
    }

    /// 执行自定义 sql, 开启新事务, 出错则回滚(适合修改).
    @discardableResult
    @objc(execInTransaction:error:)
    public func execInTransaction(_ sql: String, error: NSErrorPointer) -> [SJSQLite3RowData]? {
        transactionBegin()
        var innerError: NSError? = nil
        let result = sj_sqlite3_obj_exec(db, sql, &innerError)
        if let innerError = innerError {
            error?.pointee = innerError
            transactionRollback()
            return nil
        }
        transactionCommit()
        return result
    }

    /// 开启新事务, 同步执行 block. block 返回 false 时回滚.
    @objc(execInTransaction:)
    public func execInTransaction(_ block: ((SJSQLite3) -> Bool)?) {
        guard let block = block else { return }
        sj_sqlite3_obj_begin_transaction(db)
        if block(self) {
            sj_sqlite3_obj_commit(db)
        } else {
            sj_sqlite3_obj_rollback(db)
        }
    }

    /// 将查询结果转换为对应类的对象集合.
    @objc(objectsForClass:rowDatas:error:)
    public func objects(for cls: AnyClass, rowDatas: [SJSQLite3RowData], error: NSErrorPointer) -> [Any]? {
        if rowDatas.isEmpty { return nil }
        sjLock()
        var arr: [Any] = []
        arr.reserveCapacity(rowDatas.count)
        var innerError: NSError? = nil
        for rowData in rowDatas {
            let result = _transformRowData(rowData, toObjectOfClass: cls, error: &innerError)
            if innerError != nil { break }
            if let result = result { arr.append(result) }
        }

        if let innerError = innerError {
            error?.pointee = innerError
            sjUnlock()
            return nil
        }
        sjUnlock()
        return arr
    }

    /// 表信息. 根据类遵守的协议生成, 不一定是数据库中的表信息.
    @objc(tableInfoForClass:error:)
    public func tableInfo(for cls: AnyClass?, error: NSErrorPointer) -> SJSQLiteTableInfo? {
        guard let cls = cls else {
            error?.pointee = sqlite3_error_invalid_parameter()
            return nil
        }
        guard let table = SJSQLite3TableInfoCache.shared.getTableInfo(for: cls) else {
            error?.pointee = sqlite3_error_get_table_failed(cls)
            return nil
        }
        return table
    }

    /// 对象信息. 根据实例的类遵守的协议生成.
    @objc(objectInfoWithObject:error:)
    public func objectInfo(with object: Any?, error: NSErrorPointer) -> SJSQLiteObjectInfo? {
        guard let object = object else {
            error?.pointee = sqlite3_error_invalid_parameter()
            return nil
        }
        guard let table = tableInfo(for: type(of: object as AnyObject), error: error) else { return nil }
        return SJSQLiteObjectInfo.objectInfo(with: object, tableInfo: table)
    }

    /// 查询表是否已存在. 只检测参数类, 不处理相关类.
    @objc(containsTableForClass:)
    public func containsTable(for cls: AnyClass) -> Bool {
        sjLock()
        let result = _containsTable(for: cls)
        sjUnlock()
        return result
    }

    // MARK: - 私有实现

    /// 更新. 对齐原 `_update:forKeys:`.
    private func _update(_ objectInfo: SJSQLiteObjectInfo, forKeys properties: [String]) -> NSError? {
        var sql = "UPDATE \(objectInfo.table.name) SET "
        let obj = objectInfo.obj as? NSObject
        for key in properties {
            guard let column = objectInfo.table.columnInfo(forProperty: key) else {
                return sqlite3_error_get_column_failed(objectInfo.table.cls)
            }

            let newvalue = obj?.value(forKey: key)
            if let newvalue = newvalue, column.associatedTableInfo != nil {
                // 与原实现一致: 关联对象/数组时, 直接对其执行 insert or update 并 return.
                let objs: [Any] = column.isModelArray ? ((newvalue as? [Any]) ?? []) : [newvalue]
                return _insertOrUpdateObjects(objs)
            }
            if let newvalue = newvalue {
                sql += "'\(column.name ?? "")' = '\(sj_sqlite3_stmt_get_column_value(column, newvalue))',"
            } else {
                sql += "'\(column.name ?? "")' = NULL,"
            }
        }
        sql.sjsql_deleteSuffix(",")

        let primaryKey = objectInfo.table.primaryKey
        let primaryValue = obj?.value(forKey: primaryKey)
        sql += " WHERE \(primaryKey) = \(primaryValue.map { "\($0)" } ?? "");"
        var error: NSError? = nil
        _ = sj_sqlite3_obj_exec(db, sql, &error)
        return error
    }

    /// 插入或更新一组对象. 对齐原 `_insertOrUpdateObjects:`.
    private func _insertOrUpdateObjects(_ objsArray: [Any]) -> NSError? {
        var error: NSError? = nil
        for obj in objsArray {
            let objectInfo = self.objectInfo(with: obj, error: &error)
            if error != nil { return error }
            guard let objectInfo = objectInfo else { continue }

            for cls in objectInfo.table.allClasses {
                if !_checkoutAllTables(for: cls, error: &error) { return error }
            }

            error = _insertOrUpdateObject(objectInfo)
            if error != nil { return error }
        }
        return error
    }

    private func _insertOrUpdateObject(_ objectInfo: SJSQLiteObjectInfo) -> NSError? {
        var error: NSError? = nil
        let table = objectInfo.table
        for column in table.columns ?? [] {
            if let associatedObjectInfos = column.associatedObjectInfos {
                for info in associatedObjectInfos {
                    error = _insertOrUpdateObject(info)
                    if error != nil { return error }
                }
            }
        }

        if let autoincrementColumns = objectInfo.autoincrementColumns {
            let object = objectInfo.obj as? NSObject
            // 对于新增数据, 其自增键在执行到此之前不应有值; 通过检测某个自增字段是否为 0 来判定是否为新增.
            let firstColumn = autoincrementColumns.first
            let key = firstColumn?.name ?? ""
            let value = sj_integerValue(object?.value(forKey: key))
            if value == 0 {
                let sql = sj_sqlite3_stmt_get_last_row(objectInfo.table)
                let result = sj_sqlite3_obj_exec(db, sql, &error)?.first
                if error != nil { return error }
                for column in autoincrementColumns {
                    let key = column.name ?? ""
                    // 自增键 +1.
                    let newValue = sj_integerValue(result?[key]) + 1
                    object?.setValue(NSNumber(value: newValue), forKey: key)
                }
            }
        }

        let sql = sj_sqlite3_stmt_insert_or_update(objectInfo)
        _ = sj_sqlite3_obj_exec(db, sql, &error)
        return error
    }

    /// 行数据 -> 模型对象. 对齐原 `_transformRowData:toObjectOfClass:error:`.
    private func _transformRowData(_ rowData: [String: String]?, toObjectOfClass cls: AnyClass?, error: inout NSError?) -> Any? {
        guard let rowData = rowData, let cls = cls else { return nil }
        var innerError: NSError? = nil
        let table = tableInfo(for: cls, error: &innerError)
        var commonValues: [String: Any] = rowData
        var associatedValues: [String: Any] = [:]
        let hasAssociated = (table?.columnAssociatedTableInfos?.count ?? 0) != 0

        if innerError != nil {
            error = innerError
            return nil
        }

        if let table = table {
            for column in table.columns ?? [] {
                guard let subtable = column.associatedTableInfo else { continue }
                let columnName = column.name ?? ""
                guard let value = rowData[columnName] else { continue }

                if column.isModelArray {
                    let primaryValues = sj_sqlite3_stmt_get_primary_values_array(value) ?? []
                    var subObjArr: [Any] = []
                    var intact = true
                    for num in primaryValues {
                        let subrow = sj_sqlite3_obj_get_row_data(db, subtable, num, &innerError)
                        if innerError != nil { error = innerError; return nil }
                        let subobj = _transformRowData(subrow, toObjectOfClass: subtable.cls, error: &innerError)
                        if innerError != nil { error = innerError; return nil }
                        guard let subobj = subobj else { intact = false; break }
                        subObjArr.append(subobj)
                    }
                    commonValues.removeValue(forKey: columnName)
                    if intact {
                        associatedValues[columnName] = subObjArr
                    }
                } else {
                    let subrow = sj_sqlite3_obj_get_row_data(db, subtable, value, &innerError)
                    if innerError != nil { error = innerError; return nil }
                    let subobj = _transformRowData(subrow, toObjectOfClass: subtable.cls, error: &innerError)
                    if innerError != nil { error = innerError; return nil }
                    commonValues.removeValue(forKey: columnName)
                    if let subobj = subobj {
                        associatedValues[columnName] = subobj
                    }
                }
            }
        }

        // 由(字符串值)字典构建模型, 并做属性类型转换(替换 YYModel 的 yy_modelWithDictionary:).
        let obj = SJSQLiteModelJSON.model(fromDictionary: commonValues, cls: cls)
        if let nsobj = obj as? NSObject, hasAssociated {
            // 等价原 setValuesForKeysWithDictionary: 写入关联值.
            for (k, v) in associatedValues {
                nsobj.setValue(v, forKey: k)
            }
        }
        return obj
    }

    /// 检出所有相关的表. 请在事务中调用. 对齐原 `_checkoutAllTablesForClass:error:`.
    private func _checkoutAllTables(for cls: AnyClass, error: inout NSError?) -> Bool {
        if tableClassCache.contains(cls) { return true }

        guard let tableInfo = tableInfo(for: cls, error: &error) else { return false }

        var innerError: NSError? = nil
        for cls in tableInfo.allClasses {
            if tableClassCache.contains(cls) { continue }

            if _containsTable(for: cls) {
                if !_alterTableIfNeeded(cls, error: &innerError) { break }
            } else {
                if !_createTable(for: cls, error: &innerError) { break }
            }
        }

        if let innerError = innerError {
            error = innerError
            return false
        }

        tableClassCache.add(classes: tableInfo.allClasses)
        return true
    }

    /// 只处理参数类, 不处理相关类. 对齐原 `_createTableForClass:error:`.
    private func _createTable(for cls: AnyClass, error: inout NSError?) -> Bool {
        guard let table = tableInfo(for: cls, error: &error) else { return false }
        let sql = sj_sqlite3_stmt_create_table(table)
        var innerError: NSError? = nil
        _ = sj_sqlite3_obj_exec(db, sql, &innerError)
        error = innerError
        return innerError == nil
    }

    /// 只处理参数类, 不处理相关类. 对齐原 `_alterTableIfNeeded:error:`(表结构迁移).
    private func _alterTableIfNeeded(_ cls: AnyClass, error: inout NSError?) -> Bool {
        guard let table = tableInfo(for: cls, error: &error) else { return false }

        let query = "SELECT sql FROM sqlite_master WHERE name='\(table.name)';"
        let stoSqlBase = sj_sqlite3_obj_exec(db, query)?.first?["sql"]
        let stosql = (stoSqlBase ?? "") + ";"
        let cursql = sj_sqlite3_stmt_create_table(table)
        if cursql == stosql {
            return true
        }

        let tmpname = "\(table.name)_ME_TMP"
        let altsql = "ALTER TABLE '\(table.name)' RENAME TO '\(tmpname)';"
        var innerError: NSError? = nil
        _ = sj_sqlite3_obj_exec(db, altsql, &innerError)
        if innerError != nil { error = innerError; return false }

        _ = sj_sqlite3_obj_exec(db, cursql, &innerError)
        if innerError != nil { error = innerError; return false }

        let tmpinfosql = "PRAGMA table_info('\(tmpname)');"
        let curinfosql = "PRAGMA table_info('\(table.name)');"
        let tmpInfo = sj_sqlite3_obj_exec(db, tmpinfosql, &innerError)
        if innerError != nil { error = innerError; return false }

        let curInfo = sj_sqlite3_obj_exec(db, curinfosql, &innerError)
        if innerError != nil { error = innerError; return false }

        var tmpFieldsSet = Set<String>()
        for column in tmpInfo ?? [] {
            if let name = column["name"] { tmpFieldsSet.insert(name) }
        }

        var curFieldsSet = Set<String>()
        for column in curInfo ?? [] {
            if let name = column["name"] { curFieldsSet.insert(name) }
        }

        tmpFieldsSet.formIntersection(curFieldsSet)

        var fields = ""
        for name in tmpFieldsSet {
            fields += "\"\(name)\","
        }
        fields.sjsql_deleteSuffix(",")

        let inssql = "INSERT INTO '\(table.name)' (\(fields)) SELECT \(fields) FROM '\(tmpname)';"
        _ = sj_sqlite3_obj_exec(db, inssql, &innerError)
        if innerError != nil { error = innerError; return false }

        sj_sqlite3_obj_drop_table(db, tmpname, &innerError)
        if innerError != nil { error = innerError; return false }

        return true
    }

    /// 查询表是否已存在. 只检测参数类. 对齐原 `_containsTableForClass:`.
    private func _containsTable(for cls: AnyClass) -> Bool {
        guard let table = tableInfo(for: cls, error: nil) else { return false }
        return sj_sqlite3_obj_table_exists(db, table.name)
    }

    // MARK: - 内部供扩展使用(inout 形式)

    /// 以 inout 形式取表信息(桥接 NSErrorPointer). 供同模块内扩展共用.
    func tableInfo(for cls: AnyClass?, error: inout NSError?) -> SJSQLiteTableInfo? {
        var local: NSError? = nil
        let result = withUnsafeMutablePointer(to: &local) { p -> SJSQLiteTableInfo? in
            self.tableInfo(for: cls, error: AutoreleasingUnsafeMutablePointer(p))
        }
        error = local
        return result
    }

    /// 以 inout 形式执行 sql(带锁, 同 public exec). 供同模块内扩展共用.
    func execInternal(_ sql: String, error: inout NSError?) -> [SJSQLite3RowData]? {
        var local: NSError? = nil
        let result = withUnsafeMutablePointer(to: &local) { p -> [SJSQLite3RowData]? in
            self.exec(sql, error: AutoreleasingUnsafeMutablePointer(p))
        }
        error = local
        return result
    }

    /// 以 inout 形式在事务中执行 sql. 供同模块内扩展共用.
    @discardableResult
    func execInTransactionInternal(_ sql: String, error: inout NSError?) -> [SJSQLite3RowData]? {
        var local: NSError? = nil
        let result = withUnsafeMutablePointer(to: &local) { p -> [SJSQLite3RowData]? in
            self.execInTransaction(sql, error: AutoreleasingUnsafeMutablePointer(p))
        }
        error = local
        return result
    }
}

