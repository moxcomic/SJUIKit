//
//  SJWrapRefreshState.swift
//  SJUIKit
//
//  Created by 畅三江 on 2016/5/28.
//  Copyright © 2018年 changsanjiang@gmail.com. All rights reserved.
//
//  Refresh 模块: 原 UIScrollView+SJRefreshAdd 基于第三方 MJRefresh,
//  此处改用原生 UIKit(下拉头 + 自写自动上拉 footer)重建, 保留全部公共 API 与行为。
//

import UIKit

/// 刷新控件的状态。
///
/// - 注意: 原始值与原 ObjC 版(以及底层 MJRefreshState)严格一致,
///   `sj_headerRefreshState` / `sj_footerRefreshState` 返回值需与原行为等价。
@objc(SJWrapRefreshState)
public enum SJWrapRefreshState: Int, Sendable {
    /// 普通闲置状态
    case idle = 1
    /// 松开就可以进行刷新的状态
    case pulling
    /// 正在刷新中的状态
    case refreshing
    /// 即将刷新的状态
    case willRefresh
    /// 所有数据加载完毕, 没有更多的数据了
    case noMoreData
}

/// 此 size 用于标记请求不需要 pageSize。
/// 当不需要页码大小时, 可以传入此 size。
///
/// - 注意: 原 ObjC 为 `char const SJRefreshingNonePageSize = -1;`。
///   作为 pageSize(short) 传入时取值 -1; 这里以 Int8 暴露以保持"char"语义,
///   同时提供 Int 便捷形式供 Swift 侧使用。
///
/// - 说明: `@objc` 不能用于全局常量(只能用于 class/@objc protocol 等成员),
///   原带有的 `@objc(SJRefreshingNonePageSize)` 属性非法, 故移除;
///   常量名称、类型(Int8)、取值(-1)保持不变, 仅作为 Swift 侧唯一 page size 标记。
public let SJRefreshingNonePageSize: Int8 = -1

