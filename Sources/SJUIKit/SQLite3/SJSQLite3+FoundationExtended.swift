//
//  SJSQLite3+FoundationExtended.swift
//  SJUIKit (Swift 重写)
//
//  Created by 畅三江 on 2019/10/21.
//
//  键值存储扩展(基于 SJSQLite3 的简单 KV 表). 原实现依赖 YYModel 做对象<->JSON,
//  这里改用 SJSQLiteModelJSON(运行时 + JSONSerialization)替换, 行为对齐.
//

import Foundation

/// 基础类型存储项. 主键为 "key", 值以字符串(可为 JSON 字符串)保存.
///
/// 保留 `@objc` 与原类名, 并以类方法实现协议(供运行时反射读取主键).
@objc(SJSQLite3BasicTypeItem)
final class SJSQLite3BasicTypeItem: NSObject {
    @objc var key: String?
    @objc var value: String?

    @objc(sql_primaryKey)
    static func sql_primaryKey() -> String? {
        "key"
    }
}

public extension SJSQLite3 {

    /// 将数据保存到数据库表中. 开启新事务, 出错则回滚.
    ///
    /// 支持的数据类型: integer, float, double, NSString, 以及可序列化为 json 字符串的对象.
    @discardableResult
    @objc(save:forKey:error:)
    func save(_ value: Any?, forKey key: String, error: NSErrorPointer) -> Bool {
        guard let value = value, !(value is NSNull) else {
            return removeValue(forKey: key, error: error)
        }

        var data: String? = nil
        if let s = value as? String {
            data = s
        } else if let ns = value as? NSString {
            data = ns as String
        } else if let url = value as? URL {
            // 对齐原 `[value description]`. NSURL.description 即其绝对字符串描述.
            data = (url as NSURL).description
        } else if let nsurl = value as? NSURL {
            data = nsurl.description
        } else if let nsvalue = value as? NSValue {
            data = nsvalue.description
        } else {
            // 对象 / 字典 / 数组 -> JSON 字符串(替换 yy_modelToJSONString).
            data = SJSQLiteModelJSON.jsonString(from: value)
        }

        guard let data = data else {
            error?.pointee = sqlite3_error_make_error("不支持的存储类型")
            return false
        }
        let item = SJSQLite3BasicTypeItem()
        item.key = key
        item.value = data
        return save(item, error: error)
    }

    @discardableResult
    @objc(setValue:forKey:error:)
    func set(_ value: Any?, forKey key: String, error: NSErrorPointer) -> Bool {
        save(value, forKey: key, error: error)
    }
    @discardableResult
    @objc(setDictionary:forKey:error:)
    func set(dictionary value: [AnyHashable: Any]?, forKey key: String, error: NSErrorPointer) -> Bool {
        save(value, forKey: key, error: error)
    }
    @discardableResult
    @objc(setArray:forKey:error:)
    func set(array value: [Any]?, forKey key: String, error: NSErrorPointer) -> Bool {
        save(value, forKey: key, error: error)
    }
    @discardableResult
    @objc(setString:forKey:error:)
    func set(string value: String?, forKey key: String, error: NSErrorPointer) -> Bool {
        save(value, forKey: key, error: error)
    }
    @discardableResult
    @objc(setURL:forKey:error:)
    func set(url value: URL?, forKey key: String, error: NSErrorPointer) -> Bool {
        save(value, forKey: key, error: error)
    }
    @discardableResult
    @objc(setInteger:forKey:error:)
    func set(integer value: Int, forKey key: String, error: NSErrorPointer) -> Bool {
        save(NSNumber(value: value), forKey: key, error: error)
    }
    @discardableResult
    @objc(setDouble:forKey:error:)
    func set(double value: Double, forKey key: String, error: NSErrorPointer) -> Bool {
        save(NSNumber(value: value), forKey: key, error: error)
    }
    @discardableResult
    @objc(setFloat:forKey:error:)
    func set(float value: Float, forKey key: String, error: NSErrorPointer) -> Bool {
        save(NSNumber(value: value), forKey: key, error: error)
    }
    @discardableResult
    @objc(setBool:forKey:error:)
    func set(bool value: Bool, forKey key: String, error: NSErrorPointer) -> Bool {
        save(NSNumber(value: value), forKey: key, error: error)
    }

    /// 删除指定键的值. 开启新事务, 出错则回滚.
    @discardableResult
    @objc(removeValueForKey:error:)
    func removeValue(forKey key: String, error: NSErrorPointer) -> Bool {
        removeObject(for: SJSQLite3BasicTypeItem.self, primaryKeyValue: key, error: error)
    }

    @objc(stringForKey:)
    func string(forKey key: String) -> String? {
        _itemValue(forKey: key)
    }

    @objc(arrayForKey:)
    func array(forKey key: String) -> [Any]? {
        _containerValue(forKey: key) as? [Any]
    }

    /// 取出对象(将存储的 json 字符串还原为指定类的对象). 替换 yy_modelWithJSON:.
    @objc(objectForKey:objectClass:)
    func object(forKey key: String, objectClass cls: AnyClass) -> Any? {
        guard let jsonStr = jsonString(forKey: key), !jsonStr.isEmpty else {
            return nil
        }
        return SJSQLiteModelJSON.model(fromJSON: jsonStr, cls: cls)
    }

    @objc(jsonStringForKey:)
    func jsonString(forKey key: String) -> String? {
        _itemValue(forKey: key)
    }

    @objc(dictionaryForKey:)
    func dictionary(forKey key: String) -> [AnyHashable: Any]? {
        _containerValue(forKey: key) as? [AnyHashable: Any]
    }

    @objc(integerForKey:)
    func integer(forKey key: String) -> Int {
        sj_integerValue(_itemValue(forKey: key))
    }

    @objc(floatForKey:)
    func float(forKey key: String) -> Float {
        Float(sj_doubleValue(_itemValue(forKey: key)))
    }

    @objc(doubleForKey:)
    func double(forKey key: String) -> Double {
        sj_doubleValue(_itemValue(forKey: key))
    }

    @objc(boolForKey:)
    func bool(forKey key: String) -> Bool {
        sj_boolValue(_itemValue(forKey: key))
    }

    @objc(URLForKey:)
    func url(forKey key: String) -> URL? {
        guard let value = _itemValue(forKey: key) else { return nil }
        return URL(string: value)
    }

    // MARK: - 私有

    private func _containerValue(forKey key: String) -> Any? {
        guard let value = _itemValue(forKey: key), let data = value.data(using: .utf8) else { return nil }
        return try? JSONSerialization.jsonObject(with: data, options: [])
    }

    private func _itemValue(forKey key: String) -> String? {
        let item = object(for: SJSQLite3BasicTypeItem.self, primaryKeyValue: key, error: nil)
        return (item as? SJSQLite3BasicTypeItem)?.value
    }
}

/// 从字典数组中取出某个 key 对应的所有值(非空). 与原 `SJFoundationExtendedValuesForKey` 行为一致.
///
/// 注意: 该函数被 ObjC 的 SJMediaCacheServer 直接调用(`SJFoundationExtendedValuesForKey(@"asset", arr)`),
/// 因此使用 `@_cdecl` 导出同名 C 符号, 保证链接期可用. 参数/返回值使用 ObjC 类类型(以 id 指针表示, C 可表示).
/// (调用方所需的函数原型应由桥接/兼容头声明, 见交付说明 risks.)
@_cdecl("SJFoundationExtendedValuesForKey")
public func SJFoundationExtendedValuesForKey(_ key: NSString, _ array: NSArray) -> NSArray? {
    let values = NSMutableArray(capacity: array.count)
    for case let dict as NSDictionary in array {
        if let value = dict[key] {
            values.add(value)
        }
    }
    return values.count != 0 ? values : nil
}

