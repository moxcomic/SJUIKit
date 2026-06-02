//
//  SJRefreshOptions.swift
//  SJUIKit
//
//  Created by 畅三江 on 2016/5/28.
//  Copyright © 2018年 changsanjiang@gmail.com. All rights reserved.
//

import UIKit

/// 刷新配置参数, 对应原 ObjC `SJRefreshOptions`。
///
/// 用于 `sj_setupRefreshingWithOptions:` 一次性配置头/尾刷新与分页。
@objc(SJRefreshOptions)
@MainActor
public final class SJRefreshOptions: NSObject {
    /// 起始页码。
    @objc public var beginPageNum: Int = 0
    /// 每页大小(原 ObjC 为 short)。
    @objc public var pageSize: Int16 = 0
    /// 是否禁用下拉刷新(头部)。
    @objc(disabledHeaderRefreshing) public var isDisabledHeaderRefreshing: Bool = false
    /// 是否禁用上拉加载(尾部)。
    @objc(disabledFooterRefreshing) public var isDisabledFooterRefreshing: Bool = false
    /// 刷新执行回调。参数: 触发的 scrollView 与请求页码。
    @objc public var refreshingExecuteBlock: ((UIScrollView, Int) -> Void)?

    /// 指定初始化器, 选择器与原 ObjC 严格一致:
    /// `initWithBeginPageNum:pageSize:disabledHeaderRefreshing:disabledFooterRefreshing:refreshingExecuteBlock:`
    @objc(initWithBeginPageNum:pageSize:disabledHeaderRefreshing:disabledFooterRefreshing:refreshingExecuteBlock:)
    public init(beginPageNum: Int,
                pageSize: Int16,
                disabledHeaderRefreshing isDisabledHeaderRefreshing: Bool,
                disabledFooterRefreshing isDisabledFooterRefreshing: Bool,
                refreshingExecuteBlock: @escaping (UIScrollView, Int) -> Void) {
        self.beginPageNum = beginPageNum
        self.pageSize = pageSize
        self.isDisabledHeaderRefreshing = isDisabledHeaderRefreshing
        self.isDisabledFooterRefreshing = isDisabledFooterRefreshing
        self.refreshingExecuteBlock = refreshingExecuteBlock
        super.init()
    }

    @objc public override init() {
        super.init()
    }
}

