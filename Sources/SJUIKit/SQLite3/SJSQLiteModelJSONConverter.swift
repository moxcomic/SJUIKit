//
//  SJSQLiteModelJSONConverter.swift
//  SJUIKit (Swift 重写)
//
//  Created by 畅三江 (Swift 重写)
//
//  替换原先对 YYModel 的两处依赖:
//    1) FoundationExtended 中 `yy_modelToJSONString` / `yy_modelWithJSON`
//       —— 任意 ObjC 模型对象与 JSON 字符串互转.
//    2) (行数据 -> 模型) 的字段类型转换, 见 SJSQLite3 中的 _transformRowData.
//
//  这里基于 ObjC 运行时(SJSQLiteRuntime)逐属性进行 KVC 读写与类型转换, 与 YYModel 的核心行为对齐:
//    - 模型转字典: 枚举属性, 取值, 对嵌套模型递归, 容器透传.
//    - 字典转模型: 创建实例, 按属性类型把(可能为字符串/数字的)值转换后 KVC 写入.
//

import Foundation
import ObjectiveC.runtime

enum SJSQLiteModelJSON {

    /// 模型对象 -> JSON 字符串. 对齐 `yy_modelToJSONString`.
    ///
    /// 支持 NSDictionary / NSArray / NSObject 模型. 容器内部递归处理.
    static func jsonString(from value: Any) -> String? {
        let jsonObject = self.jsonObject(from: value)
        guard JSONSerialization.isValidJSONObject(jsonObject) else {
            // 标量(字符串/数字/布尔)单独无法直接序列化, 与 YYModel 行为一致返回 nil.
            return nil
        }
        guard let data = try? JSONSerialization.data(withJSONObject: jsonObject, options: []) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// 任意值 -> 可被 JSONSerialization 处理的对象(字典/数组/标量). 对齐 YYModel 的 modelToJSONObject.
    static func jsonObject(from value: Any) -> Any {
        if value is NSNull { return value }
        if let s = value as? String { return s }
        if let n = value as? NSNumber { return n }

        if let dict = value as? [AnyHashable: Any] {
            var m: [String: Any] = [:]
            for (k, v) in dict {
                m["\(k)"] = jsonObject(from: v)
            }
            return m
        }
        if let array = value as? [Any] {
            return array.map { jsonObject(from: $0) }
        }
        if let obj = value as? NSObject {
            return dictionary(from: obj)
        }
        return value
    }

    /// 模型对象 -> 字典(逐属性). 对齐 YYModel 的 yy_modelToJSONObject(对模型).
    static func dictionary(from obj: NSObject) -> [String: Any] {
        var result: [String: Any] = [:]
        let properties = SJSQLiteRuntime.properties(of: type(of: obj))
        for property in properties {
            guard let value = obj.value(forKey: property.name) else { continue }
            result[property.name] = jsonObject(from: value)
        }
        return result
    }

    /// JSON 字符串 -> 模型对象. 对齐 `yy_modelWithJSON:`.
    ///
    /// - Parameters:
    ///   - jsonString: JSON 字符串(可为对象或数组形式).
    ///   - cls: 目标模型类.
    static func model(fromJSON jsonString: String, cls: AnyClass) -> Any? {
        guard let data = jsonString.data(using: .utf8),
              let jsonObject = try? JSONSerialization.jsonObject(with: data, options: [.mutableContainers]) else {
            return nil
        }
        if let dict = jsonObject as? [String: Any] {
            return model(fromDictionary: dict, cls: cls)
        }
        // YYModel 支持顶层数组时返回数组(元素仍为字典); 这里同样直接返回原始 JSON 对象.
        return jsonObject
    }

    /// 字典 -> 模型对象. 对齐 `yy_modelWithDictionary:`.
    ///
    /// 仅处理目标类反射得到的属性; 对每个属性按其类型做值转换后 KVC 写入.
    static func model(fromDictionary dict: [String: Any], cls: AnyClass) -> Any? {
        guard let nsCls = cls as? NSObject.Type else { return nil }
        let obj = nsCls.init()
        let properties = SJSQLiteRuntime.properties(of: cls)
        for property in properties {
            guard let raw = dict[property.name], !(raw is NSNull) else { continue }
            guard let setter = property.setter, class_respondsToSelector(cls, setter) else { continue }
            let converted = convert(value: raw, to: property)
            if let converted = converted {
                obj.setValue(converted, forKey: property.name)
            }
        }
        return obj
    }

    /// 将原始值(可能为字符串/数字)转换为与属性类型匹配的值. 对齐 YYModel 的类型容错转换.
    static func convert(value: Any, to property: SJSQLitePropertyInfo) -> Any? {
        switch property.type {
        case .bool:
            return NSNumber(value: sj_boolValue(value))
        case .integer:
            return NSNumber(value: sj_integerValue(value))
        case .floatingPoint:
            return NSNumber(value: sj_doubleValue(value))
        case .object:
            // 字符串属性: 直接以字符串写入.
            if property.clsIsSubclassOfNSString {
                if let s = value as? String { return s }
                if let n = value as? NSNumber { return n.stringValue }
                return "\(value)"
            }
            // 容器或嵌套模型(JSON 还原后通常已是字典/数组), 直接透传.
            return value
        case .unknown:
            return nil
        }
    }
}

/// 取布尔值. 对齐 ObjC `[value boolValue]`.
func sj_boolValue(_ value: Any?) -> Bool {
    if let n = value as? NSNumber { return n.boolValue }
    if let s = value as? String { return (s as NSString).boolValue }
    if let ns = value as? NSString { return ns.boolValue }
    if let b = value as? Bool { return b }
    return false
}

/// 取双精度值. 对齐 ObjC `[value doubleValue]`.
func sj_doubleValue(_ value: Any?) -> Double {
    if let n = value as? NSNumber { return n.doubleValue }
    if let s = value as? String { return (s as NSString).doubleValue }
    if let ns = value as? NSString { return ns.doubleValue }
    if let d = value as? Double { return d }
    return 0
}

