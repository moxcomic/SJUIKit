//
//  SJSQLiteRuntime.swift
//  SJUIKit (Swift 重写)
//
//  Created by 畅三江 on 2019/7/26.
//  Copyright © 2019 SanJiang. All rights reserved.
//
//  说明: 该文件用于替换原 ObjC 版本对 YYModel/YYClassInfo 的依赖.
//       原 ORM 通过运行时反射(YYClassInfo)枚举模型属性、判断属性类型, 并通过 KVC 读写值.
//       这里使用 Objective-C 运行时(class_copyPropertyList + 属性类型编码解析)+ KVC 重建等价行为.
//       模型对象本身仍是 ObjC 的 NSObject 子类(由 SJBaseVideoPlayer / SJMediaCacheServer 等消费方定义),
//       因此不能改用 Swift Codable/Mirror 来映射这些对象, 必须沿用运行时反射以保证行为严格一致.
//

import Foundation
import ObjectiveC.runtime

// MARK: - 属性类型编码

/// 与原 YYModel 的 YYEncodingType 对齐的属性基础类型分类.
/// 仅保留 ORM 实际需要区分的类型, 其余统一视为 Unknown(将被忽略, 与原行为一致).
enum SJSQLitePropertyType: Sendable {
    case unknown        ///< 不支持的类型(指针/结构体/SEL/Block/Class 等), 将被忽略
    case bool           ///< BOOL
    case integer        ///< 各种整型(int8/16/32/64 及无符号)
    case floatingPoint  ///< float / double / long double
    case object         ///< id / NSObject 子类
}

/// 描述一个模型属性的运行时信息. 等价于原先使用的 YYClassPropertyInfo 子集.
struct SJSQLitePropertyInfo: Sendable {
    /// 属性名
    let name: String
    /// 属性基础类型分类
    let type: SJSQLitePropertyType
    /// 当 type == .object 时, 对应的类(可能为 nil, 表示 id 等无法确定具体类的情况)
    let cls: AnyClass?
    /// setter 选择器(用于判断该属性是否可写, 与原 class_respondsToSelector(cls, property.setter) 对齐)
    let setter: Selector?

    var clsIsSubclassOfNSArray: Bool {
        guard let cls = cls as? NSObject.Type else { return false }
        return cls.isSubclass(of: NSArray.self)
    }

    var clsIsSubclassOfNSString: Bool {
        guard let cls = cls as? NSObject.Type else { return false }
        return cls.isSubclass(of: NSString.self)
    }
}

// MARK: - 运行时反射工具

/// 提供与 YYClassInfo 等价的能力: 枚举类(含父类链)的属性, 解析其类型与 setter.
enum SJSQLiteRuntime {

    /// 枚举给定类(包含其父类链, 直到但不含 NSObject)的全部属性.
    ///
    /// 行为对齐原实现:
    /// - 自子类向父类逐层遍历(`while cur.superCls != nil && cur.cls != NSObject.class`)
    /// - 同一层内, 属性顺序由 `class_copyPropertyList` 决定(等价于原先 `propertyInfos.allValues` 的来源)
    ///
    /// - Parameter cls: 模型类
    /// - Returns: 按 (子类->父类) 顺序排列的属性信息数组
    static func properties(of cls: AnyClass) -> [SJSQLitePropertyInfo] {
        var result: [SJSQLitePropertyInfo] = []
        var cur: AnyClass? = cls
        while let c = cur, c != NSObject.self {
            // 仅当还有父类时才处理当前层(对齐原 `cur.superCls != nil` 判定)
            guard class_getSuperclass(c) != nil else { break }

            var count: UInt32 = 0
            if let list = class_copyPropertyList(c, &count) {
                for i in 0..<Int(count) {
                    let property = list[i]
                    if let info = parse(property: property, declaredIn: c) {
                        result.append(info)
                    }
                }
                free(list)
            }
            cur = class_getSuperclass(c)
        }
        return result
    }

    /// 解析单个 objc_property_t.
    private static func parse(property: objc_property_t, declaredIn cls: AnyClass) -> SJSQLitePropertyInfo? {
        let name = String(cString: property_getName(property))
        if name.isEmpty { return nil }

        var typeEncoding = ""
        var setterName: String?
        var isReadonly = false

        var attrCount: UInt32 = 0
        if let attrs = property_copyAttributeList(property, &attrCount) {
            for i in 0..<Int(attrCount) {
                let attr = attrs[i]
                let attrName = String(cString: attr.name)
                let attrValue = String(cString: attr.value)
                switch attrName {
                case "T": typeEncoding = attrValue   // type encoding, 含可能的类名
                case "S": setterName = attrValue     // 自定义 setter
                case "R": isReadonly = true          // readonly
                default: break
                }
            }
            free(attrs)
        }

        // 推导默认 setter(若未自定义): setXxx:
        if setterName == nil, !isReadonly, !name.isEmpty {
            let first = name.prefix(1).uppercased()
            let rest = name.dropFirst()
            setterName = "set\(first)\(rest):"
        }
        let setter: Selector? = setterName.map { NSSelectorFromString($0) }

        let result: (SJSQLitePropertyType, AnyClass?) = decode(typeEncoding: typeEncoding)
        return SJSQLitePropertyInfo(name: name, type: result.0, cls: result.1, setter: setter)
    }

    /// 解析属性类型编码(Objective-C runtime type encoding), 返回基础类型分类与可能的类对象.
    ///
    /// 对齐原 YYEncodingType 的处理:
    /// - B            -> bool
    /// - c C s S i I l L q Q -> integer (注意: c/C 在 64 位上等价 BOOL, 但 YYModel 将 char 归为 Int8 整型,
    ///                                    本实现亦归为整型, 与原 YYModel 行为一致)
    /// - f d D        -> floatingPoint
    /// - @"ClassName" -> object(并解析类名)
    /// - 其余(指针/结构体/SEL/Block/Class/CString/CArray 等) -> unknown(将被忽略)
    private static func decode(typeEncoding: String) -> (SJSQLitePropertyType, AnyClass?) {
        guard let first = typeEncoding.first else { return (.unknown, nil) }
        switch first {
        case "B":
            return (.bool, nil)
        case "c", "C", "s", "S", "i", "I", "l", "L", "q", "Q":
            return (.integer, nil)
        case "f", "d", "D":
            return (.floatingPoint, nil)
        case "@":
            // 形如 @ 或 @"NSString" 或 @"<Protocol>" 或 @"NSArray<...>"
            // 提取双引号中的类名(若有). 协议声明(以 < 开头)视为无具体类(id).
            if let range = typeEncoding.range(of: "\"") {
                var inner = String(typeEncoding[range.upperBound...])
                if let endQuote = inner.firstIndex(of: "\"") {
                    inner = String(inner[..<endQuote])
                }
                // 去掉泛型与协议修饰, 仅取类名主体. e.g. NSArray<Item> / NSObject<Proto>
                if let lt = inner.firstIndex(of: "<") {
                    inner = String(inner[..<lt])
                }
                inner = inner.trimmingCharacters(in: .whitespaces)
                if inner.isEmpty || inner.hasPrefix("<") {
                    return (.object, nil)
                }
                if let c = NSClassFromString(inner) {
                    return (.object, c)
                }
            }
            return (.object, nil)
        default:
            return (.unknown, nil)
        }
    }

    /// 判断某个类是否能响应给定选择器(类方法). 用于读取协议的可选类方法.
    static func classResponds(_ cls: AnyClass, to selector: Selector) -> Bool {
        guard let meta = object_getClass(cls) else { return false }
        return class_respondsToSelector(meta, selector)
    }
}

