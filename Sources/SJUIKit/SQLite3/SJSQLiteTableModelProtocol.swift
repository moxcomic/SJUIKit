//
//  SJSQLiteTableModelProtocol.swift
//  SJUIKit (Swift 重写)
//
//  Created by 畅三江 on 2019/7/26.
//  Copyright © 2019 SanJiang. All rights reserved.
//

import Foundation

/// 数据库模型协议.
///
/// 为保持与原 ObjC 版本完全一致的调用方式(消费方 SJBaseVideoPlayer / SJMediaCacheServer 仍为 ObjC,
/// 通过类方法 `+sql_primaryKey` 等实现该协议), 这里使用 `@objc` 协议并保留原选择器名.
///
/// - 模型中的数据支持的类型包括: 整型, 浮点型, 布尔值, NSString, 单个模型或数组(涉及到的模型类需实现协议).
/// - 注意: 除以上类型, 未来不会扩展或支持其他的类型.
@objc(SJSQLiteTableModelProtocol)
public protocol SJSQLiteTableModelProtocol: NSObjectProtocol {
    /// 主键
    ///
    /// e.g. return "id";
    @objc(sql_primaryKey)
    static func sql_primaryKey() -> String?

    /// 自增键
    ///
    /// e.g. return @[ @"id", @"idx" ];
    @objc(sql_autoincrementlist)
    optional static func sql_autoincrementlist() -> [String]?

    /// 数组容器泛型
    ///
    /// e.g. return @{ @"items":Item.class };
    @objc(sql_arrayPropertyGenericClass)
    optional static func sql_arrayPropertyGenericClass() -> [String: AnyClass]?

    /// 自定义映射字段
    ///
    /// e.g. return @{ @"id":@"itemId" };
    @objc(sql_customKeyMapper)
    optional static func sql_customKeyMapper() -> [String: String]?

    /// 唯一键: 防止在一个特定的列存在多个具有相同值的记录
    ///
    /// e.g. return @[ @"key1", @"key2" ];
    @objc(sql_uniquelist)
    optional static func sql_uniquelist() -> [String]?

    /// 白名单
    ///
    /// e.g. return @[ @"white" ];
    @objc(sql_whitelist)
    optional static func sql_whitelist() -> [String]?

    /// 黑名单
    ///
    /// e.g. return @[ @"black" ];
    @objc(sql_blacklist)
    optional static func sql_blacklist() -> [String]?

    /// 不可为空的字段
    ///
    /// e.g. return @[ @"age" ];
    @objc(sql_notnulllist)
    optional static func sql_notnulllist() -> [String]?

    /// 自定义表名
    @objc(sql_tableName)
    optional static func sql_tableName() -> String?
}

