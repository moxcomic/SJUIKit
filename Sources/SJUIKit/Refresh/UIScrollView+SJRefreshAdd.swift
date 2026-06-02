//
//  UIScrollView+SJRefreshAdd.swift
//  SJUIKit
//
//  Created by 畅三江 on 2016/5/28.
//  Copyright © 2018年 changsanjiang@gmail.com. All rights reserved.
//
//  对应原 ObjC `UIScrollView+SJRefreshAdd`。
//  原实现基于第三方 MJRefresh, 此处改用原生 UIKit(下拉头 SJRefreshHeader +
//  自写自动上拉尾 SJRefreshFooter)重建, 保留全部公共 API 与行为, 不依赖 MJRefresh。
//

import ObjectiveC
import UIKit

// MARK: - 关联控制器(持有原生 header / footer 与状态)

/// 每个 scrollView 的刷新上下文。承载原生 header / footer 与占位视图引用。
///
/// 等价于原 ObjC 通过关联对象挂在 scrollView 上的 mj_header / mj_footer /
/// sj_placeholderView / sj_refreshConfig 这一整套状态。
@MainActor
private final class SJRefreshController {
    weak var scrollView: UIScrollView?
    var header: SJRefreshHeader?
    var footer: SJRefreshFooter?
    let config = SJRefreshConfig()

    init(scrollView: UIScrollView) {
        self.scrollView = scrollView
        // 从全局公共配置拷贝默认外观, 与原 sj_refreshConfig 初始化逻辑一致。
        let common = UIScrollView.sj_commonConfig
        config.textColor = common.textColor
        config.font = common.font
        config.gifImage_header = common.gifImage_header
        config.gifImage_footer = common.gifImage_footer
        config.ignoredTopEdgeInset = common.ignoredTopEdgeInset
        config.ignoredBottomEdgeInset = common.ignoredBottomEdgeInset
    }
}

@MainActor
private enum SJRefreshAssociatedKeys {
    static var controller: UInt8 = 0
    static var placeholderView: UInt8 = 0
}

// MARK: - UIScrollView: 配置(SJRefreshUIConfig)

extension UIScrollView {

    /// 全局公共配置(等价原 `+ (SJRefreshConfig *)sj_commonConfig`)。
    @objc public static var sj_commonConfig: SJRefreshConfig {
        MainActor.assumeIsolated {
            if let config = _sj_commonConfig {
                return config
            }
            let config = SJRefreshConfig()
            _sj_commonConfig = config
            return config
        }
    }
    @MainActor private static var _sj_commonConfig: SJRefreshConfig?

    /// 当前 scrollView 的刷新配置(等价原 `sj_refreshConfig`, 懒加载)。
    @objc public var sj_refreshConfig: SJRefreshConfig {
        sj_refreshController.config
    }

    /// 把当前配置应用到原生 header / footer(等价原 `sj_updateRefreshConfig`)。
    @objc public func sj_updateRefreshConfig() {
        let controller = sj_refreshController
        if let header = controller.header {
            controller.config.configHeader(header)
        }
        if let footer = controller.footer {
            controller.config.configFooter(footer)
        }
    }

    // MARK: 内部: 控制器懒加载

    private var sj_refreshController: SJRefreshController {
        if let controller = objc_getAssociatedObject(self, &SJRefreshAssociatedKeys.controller) as? SJRefreshController {
            return controller
        }
        let controller = SJRefreshController(scrollView: self)
        objc_setAssociatedObject(self, &SJRefreshAssociatedKeys.controller, controller, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        return controller
    }
}

// MARK: - UIScrollView: 占位图(SJPlaceholder)

extension UIScrollView {

    /// 列表空数据占位视图(等价原 `sj_placeholderView`, 懒加载并居中布局)。
    @objc public var sj_placeholderView: SJPlaceholderView {
        if let view = objc_getAssociatedObject(self, &SJRefreshAssociatedKeys.placeholderView) as? SJPlaceholderView {
            return view
        }
        let view = SJPlaceholderView()
        addSubview(view)
        view.translatesAutoresizingMaskIntoConstraints = false
        // 原版 centerX 常量为 -mj_insetL(contentInset.left), centerY multiplier 0.9。
        addConstraint(NSLayoutConstraint(item: view, attribute: .centerX, relatedBy: .equal,
                                         toItem: self, attribute: .centerX, multiplier: 1, constant: -contentInset.left))
        addConstraint(NSLayoutConstraint(item: view, attribute: .centerY, relatedBy: .equal,
                                         toItem: self, attribute: .centerY, multiplier: 0.9, constant: 0))
        objc_setAssociatedObject(self, &SJRefreshAssociatedKeys.placeholderView, view, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        return view
    }

    /// 根据头/尾刷新状态与列表可见 cell 数, 决定是否显示占位视图。
    /// 等价原 `_showOrHiddenPlaceholderViewIfNeeded`。
    fileprivate func showOrHiddenPlaceholderViewIfNeeded() {
        guard let placeholderView = objc_getAssociatedObject(self, &SJRefreshAssociatedKeys.placeholderView) as? SJPlaceholderView else {
            return
        }
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            let headerState = self.sj_headerRefreshState
            let footerState = self.sj_footerRefreshState
            if headerState == .refreshing || headerState == .willRefresh ||
                footerState == .refreshing || footerState == .willRefresh {
                placeholderView.isHidden = true
            } else if let tableView = self as? UITableView {
                placeholderView.isHidden = (tableView.visibleCells.count != 0)
            } else if let collectionView = self as? UICollectionView {
                placeholderView.isHidden = (collectionView.visibleCells.count != 0)
            } else {
                placeholderView.isHidden = false
            }
        }
    }
}

// MARK: - UIScrollView: 刷新主接口(SJSetupRefresh)

extension UIScrollView {

    /// 头部刷新状态(等价原 `sj_headerRefreshState`)。
    @objc public var sj_headerRefreshState: SJWrapRefreshState {
        sj_refreshController.header?.state ?? .idle
    }

    /// 尾部刷新状态(等价原 `sj_footerRefreshState`)。
    @objc public var sj_footerRefreshState: SJWrapRefreshState {
        sj_refreshController.footer?.state ?? .idle
    }

    /// 起始页码(等价原 `sj_beginPageNum`)。
    @objc public var sj_beginPageNum: Int {
        sj_refreshController.config.sj_beginPageNum
    }

    /// 每页大小(等价原 `sj_pageSize`)。
    @objc public var sj_pageSize: Int {
        sj_refreshController.config.sj_pageSize
    }

    /// 当前页码(等价原 `sj_pageNum`)。
    @objc public var sj_pageNum: Int {
        sj_refreshController.config.sj_pageNum
    }

    /// 使用配置对象一次性安装头/尾刷新与分页(等价原 `sj_setupRefreshingWithOptions:`)。
    @objc(sj_setupRefreshingWithOptions:)
    public func sj_setupRefreshing(options: SJRefreshOptions) {
        let controller = sj_refreshController
        let config = controller.config

        if !options.isDisabledHeaderRefreshing {
            controller.header = SJRefreshHeader(scrollView: self) { [weak self] in
                guard let self = self else { return }
                // 头部刷新: 页码重置回 beginPageNum, 并回调。
                config.sj_pageNum = config.sj_beginPageNum
                options.refreshingExecuteBlock?(self, config.sj_pageNum)
            }
        }

        if !options.isDisabledFooterRefreshing {
            controller.footer = SJRefreshFooter(scrollView: self) { [weak self] in
                guard let self = self else { return }
                // 尾部刷新: 使用当前页码回调。
                options.refreshingExecuteBlock?(self, config.sj_pageNum)
            }
        }

        contentInsetAdjustmentBehavior = .never

        config.sj_pageSize = Int(options.pageSize)
        config.sj_beginPageNum = options.beginPageNum
        config.sj_pageNum = options.beginPageNum
        controller.footer?.isHidden = true

        sj_updateRefreshConfig()
    }

    /// 结束刷新(等价原 `sj_endRefreshing`)。
    @objc public func sj_endRefreshing() {
        let controller = sj_refreshController
        if controller.header?.state == .refreshing {
            controller.header?.endRefreshing()
        }
        if controller.footer?.state == .refreshing {
            controller.footer?.endRefreshing()
        }
        showOrHiddenPlaceholderViewIfNeeded()
    }

    /// 结束刷新并按返回条数处理分页/NoMoreData/footer 显隐
    /// (等价原 `sj_endRefreshingWithItemCount:`)。
    @objc(sj_endRefreshingWithItemCount:)
    public func sj_endRefreshing(itemCount: UInt) {
        sj_endRefreshing()
        let controller = sj_refreshController
        let config = controller.config
        let footer = controller.footer
        // 原 ObjC 把 itemCount 与 SJRefreshingNonePageSize(=-1, 无符号比较时为极大值)做相等判断,
        // 这里保持等价语义。
        let itemCount = Int(bitPattern: UInt(itemCount))
        let nonePageSize = Int(UInt8(bitPattern: SJRefreshingNonePageSize)) // 255, 与无符号 itemCount 比较语义对齐

        if config.sj_pageNum == config.sj_beginPageNum {
            // 首页
            if itemCount == 0 || itemCount == nonePageSize {
                footer?.isHidden = true
            } else {
                footer?.isHidden = false
                if itemCount < config.sj_pageSize {
                    footer?.endRefreshingWithNoMoreData()
                } else if footer?.state == .noMoreData {
                    footer?.resetNoMoreData()
                }
            }
        } else {
            // 后续页
            if itemCount < config.sj_pageSize {
                footer?.endRefreshingWithNoMoreData()
            } else if footer?.state == .noMoreData {
                footer?.resetNoMoreData()
            } else {
                footer?.endRefreshing()
            }
        }

        if itemCount != 0 {
            config.sj_pageNum += 1
        }
    }

    /// 触发头部刷新(默认动画, 等价原 `sj_exeHeaderRefreshing`)。
    @objc public func sj_exeHeaderRefreshing() {
        sj_exeHeaderRefreshing(animated: true)
    }

    /// 触发头部刷新(等价原 `sj_exeHeaderRefreshingAnimated:`)。
    @objc(sj_exeHeaderRefreshingAnimated:)
    public func sj_exeHeaderRefreshing(animated: Bool) {
        let controller = sj_refreshController
        guard let header = controller.header else { return }

        if header.state == .refreshing {
            // 正在刷新: 重新发起请求
            header.refreshingBlock?()
            return
        }

        if header.state != .idle {
            header.endRefreshing()
        }

        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            if animated {
                header.beginRefreshing()
            } else {
                header.refreshingBlock?()
            }
            self.showOrHiddenPlaceholderViewIfNeeded()
        }
    }

    /// 触发尾部刷新(等价原 `sj_exeFooterRefreshing`)。
    @objc public func sj_exeFooterRefreshing() {
        let controller = sj_refreshController
        guard let footer = controller.footer else { return }

        if footer.state == .refreshing {
            footer.refreshingBlock?()
            return
        }

        footer.isHidden = false

        if footer.state != .idle {
            footer.endRefreshing()
        }

        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            // 等价原 ObjC 中 labelIsTrigger 包裹后的 beginRefreshing。
            footer.beginRefreshingByUser()
            self.showOrHiddenPlaceholderViewIfNeeded()
        }
    }

    /// 重置分页与 footer 状态(等价原 `sj_resetState`)。
    @objc public func sj_resetState() {
        let controller = sj_refreshController
        controller.config.sj_pageNum = controller.config.sj_beginPageNum
        controller.footer?.isHidden = true
        showOrHiddenPlaceholderViewIfNeeded()
    }
}

// MARK: - UIScrollView: 已弃用接口

extension UIScrollView {

    /// 已弃用: 仅头部刷新(等价原 `sj_setupRefreshingWithRefreshingBlock:`)。
    @available(*, deprecated, message: "使用 sj_setupRefreshing(options:) 替代")
    @objc(sj_setupRefreshingWithRefreshingBlock:)
    public func sj_setupRefreshing(refreshingBlock: @escaping (UIScrollView, Int) -> Void) {
        let options = SJRefreshOptions(beginPageNum: 0,
                                       pageSize: Int16(SJRefreshingNonePageSize),
                                       disabledHeaderRefreshing: false,
                                       disabledFooterRefreshing: true,
                                       refreshingExecuteBlock: refreshingBlock)
        sj_setupRefreshing(options: options)
    }

    /// 已弃用: 头+尾刷新(等价原 `sj_setupRefreshingWithPageSize:beginPageNum:refreshingBlock:`)。
    @available(*, deprecated, message: "使用 sj_setupRefreshing(options:) 替代")
    @objc(sj_setupRefreshingWithPageSize:beginPageNum:refreshingBlock:)
    public func sj_setupRefreshing(pageSize: Int16,
                                   beginPageNum: Int,
                                   refreshingBlock: @escaping (UIScrollView, Int) -> Void) {
        let options = SJRefreshOptions(beginPageNum: beginPageNum,
                                       pageSize: pageSize,
                                       disabledHeaderRefreshing: false,
                                       disabledFooterRefreshing: false,
                                       refreshingExecuteBlock: refreshingBlock)
        sj_setupRefreshing(options: options)
    }

    /// 已弃用: 仅尾部刷新(等价原 `sj_setupFooterRefreshingWithPageSize:beginPageNum:refreshingBlock:`)。
    @available(*, deprecated, message: "使用 sj_setupRefreshing(options:) 替代")
    @objc(sj_setupFooterRefreshingWithPageSize:beginPageNum:refreshingBlock:)
    public func sj_setupFooterRefreshing(pageSize: Int16,
                                         beginPageNum: Int,
                                         refreshingBlock: @escaping (UIScrollView, Int) -> Void) {
        let options = SJRefreshOptions(beginPageNum: beginPageNum,
                                       pageSize: pageSize,
                                       disabledHeaderRefreshing: true,
                                       disabledFooterRefreshing: false,
                                       refreshingExecuteBlock: refreshingBlock)
        sj_setupRefreshing(options: options)
    }
}

