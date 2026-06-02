//
//  SJRefreshHeader.swift
//  SJUIKit
//
//  Created by 畅三江 on 2016/5/28.
//  Copyright © 2018年 changsanjiang@gmail.com. All rights reserved.
//
//  原生下拉刷新头。原版使用 MJRefreshGifHeader, 这里基于 UIRefreshControl 重建,
//  对外暴露与 MJRefresh 一致的最小行为接口: state / refreshingBlock /
//  beginRefreshing / endRefreshing。
//

import UIKit

/// 原生下拉刷新头。
///
/// 使用 `UIRefreshControl` 作为下拉指示, 通过 KVO contentOffset 区分
/// idle / pulling 状态, 以贴近原 MJRefresh 的 state 语义。
@MainActor
final class SJRefreshHeader: NSObject {

    /// 关联的 scrollView(弱引用避免循环)。
    private(set) weak var scrollView: UIScrollView?

    /// 进入刷新状态的回调(等价 MJRefresh `refreshingBlock`)。
    var refreshingBlock: (() -> Void)?

    /// 当前刷新状态。
    private(set) var state: SJWrapRefreshState = .idle

    // MARK: 外观(由 SJRefreshConfig 注入)
    var indicatorImage: UIImage?
    var textColor: UIColor? {
        didSet { refreshControl?.tintColor = textColor }
    }
    var font: UIFont?
    /// 等价 MJRefresh ignoredScrollViewContentInsetTop。UIRefreshControl 由系统管理
    /// contentInset, 此值仅记录以保持配置完整性。
    var ignoredScrollViewContentInsetTop: CGFloat = 0

    private weak var refreshControl: UIRefreshControl?
    private var offsetObservation: NSKeyValueObservation?

    init(scrollView: UIScrollView, refreshingBlock: @escaping () -> Void) {
        self.scrollView = scrollView
        self.refreshingBlock = refreshingBlock
        super.init()
        installRefreshControl(on: scrollView)
    }

    deinit {
        offsetObservation?.invalidate()
    }

    private func installRefreshControl(on scrollView: UIScrollView) {
        let control = UIRefreshControl()
        control.addTarget(self, action: #selector(handleValueChanged(_:)), for: .valueChanged)
        scrollView.refreshControl = control
        self.refreshControl = control

        // 通过 contentOffset 监测下拉过程, 维护 idle / pulling 语义。
        offsetObservation = scrollView.observe(\.contentOffset, options: [.new]) { [weak self] scrollView, _ in
            MainActor.assumeIsolated {
                self?.updatePullingStateIfNeeded(scrollView)
            }
        }
    }

    private func updatePullingStateIfNeeded(_ scrollView: UIScrollView) {
        guard state != .refreshing, state != .willRefresh else { return }
        // 下拉超过阈值则视为 pulling, 否则 idle。阈值取经验值 60pt。
        let pullDistance = -(scrollView.contentOffset.y + scrollView.adjustedContentInset.top)
        state = pullDistance > 60 ? .pulling : .idle
    }

    @objc private func handleValueChanged(_ sender: UIRefreshControl) {
        guard sender.isRefreshing else { return }
        state = .refreshing
        refreshingBlock?()
    }

    /// 以动画方式进入刷新(等价 MJRefresh `beginRefreshing`)。
    func beginRefreshing() {
        guard let scrollView = scrollView, let control = refreshControl else { return }
        state = .refreshing
        control.beginRefreshing()
        // 主动滚动以露出刷新控件并触发回调(UIRefreshControl 程序化触发不会自动滚动)。
        let top = scrollView.adjustedContentInset.top
        scrollView.setContentOffset(CGPoint(x: scrollView.contentOffset.x,
                                            y: -(top + control.frame.height)),
                                    animated: true)
        refreshingBlock?()
    }

    /// 结束刷新(等价 MJRefresh `endRefreshing`)。
    func endRefreshing() {
        refreshControl?.endRefreshing()
        state = .idle
    }
}

