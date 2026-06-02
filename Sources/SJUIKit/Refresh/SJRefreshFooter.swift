//
//  SJRefreshFooter.swift
//  SJUIKit
//
//  Created by 畅三江 on 2016/5/28.
//  Copyright © 2018年 changsanjiang@gmail.com. All rights reserved.
//
//  原生自动上拉加载尾。原版使用 MJRefreshAutoGifFooter, 这里基于 KVO contentOffset
//  实现"滚动到底部自动触发"的自动 footer, 并完整保留 NoMoreData 状态语义。
//

import UIKit

/// 原生自动上拉加载尾(自动 footer)。
///
/// 通过 KVO 监听 scrollView.contentOffset, 当滚动接近底部且处于 idle 状态时,
/// 自动触发 `refreshingBlock`(等价 MJRefreshAutoGifFooter 的自动加载行为)。
@MainActor
final class SJRefreshFooter: UIView {

    /// 关联的 scrollView(弱引用避免循环)。
    private(set) weak var scrollView: UIScrollView?

    /// 进入刷新状态的回调(等价 MJRefresh `refreshingBlock`)。
    var refreshingBlock: (() -> Void)?

    /// 当前刷新状态。变更时更新展示。
    private(set) var state: SJWrapRefreshState = .idle {
        didSet { updateAppearanceForState() }
    }

    /// footer 隐藏状态(等价 `self.mj_footer.hidden`)。
    override var isHidden: Bool {
        didSet {
            // 重新评估底部触发条件
            if !isHidden, let scrollView = scrollView {
                evaluateAutomaticTrigger(scrollView)
            }
        }
    }

    // MARK: 外观(由 SJRefreshConfig 注入)
    var indicatorImage: UIImage? {
        didSet { imageView.image = indicatorImage; imageView.isHidden = (indicatorImage == nil) }
    }
    var textColor: UIColor? {
        didSet { if let c = textColor { stateLabel.textColor = c } }
    }
    var font: UIFont? {
        didSet { if let f = font { stateLabel.font = f } }
    }
    /// 等价 MJRefresh ignoredScrollViewContentInsetBottom。记录以保持配置完整性。
    var ignoredScrollViewContentInsetBottom: CGFloat = 0

    /// 自动加载触发的标记: 程序化 `beginRefreshing` 时为 true,
    /// 等价原 ObjC 中对 MJRefreshAutoGifFooter 的 `labelIsTrigger` 处理。
    private var isTriggerByUser = false

    private static let footerHeight: CGFloat = 44

    private lazy var activityIndicator: UIActivityIndicatorView = {
        let view = UIActivityIndicatorView(style: .medium)
        view.hidesWhenStopped = true
        return view
    }()

    private lazy var imageView: UIImageView = {
        let view = UIImageView()
        view.contentMode = .scaleAspectFit
        view.isHidden = true
        return view
    }()

    private lazy var stateLabel: UILabel = {
        let label = UILabel()
        label.textColor = .gray
        label.font = .systemFont(ofSize: 14)
        label.textAlignment = .center
        return label
    }()

    private var offsetObservation: NSKeyValueObservation?
    private var sizeObservation: NSKeyValueObservation?

    init(scrollView: UIScrollView, refreshingBlock: @escaping () -> Void) {
        self.scrollView = scrollView
        self.refreshingBlock = refreshingBlock
        super.init(frame: CGRect(x: 0, y: 0, width: scrollView.bounds.width, height: Self.footerHeight))
        setupSubviews()
        install(on: scrollView)
        updateAppearanceForState()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        offsetObservation?.invalidate()
        sizeObservation?.invalidate()
    }

    private func setupSubviews() {
        addSubview(activityIndicator)
        addSubview(imageView)
        addSubview(stateLabel)
    }

    private func install(on scrollView: UIScrollView) {
        scrollView.addSubview(self)
        layoutFooter()

        offsetObservation = scrollView.observe(\.contentOffset, options: [.new]) { [weak self] scrollView, _ in
            MainActor.assumeIsolated {
                self?.evaluateAutomaticTrigger(scrollView)
            }
        }
        sizeObservation = scrollView.observe(\.contentSize, options: [.new]) { [weak self] _, _ in
            MainActor.assumeIsolated {
                self?.layoutFooter()
            }
        }
    }

    private func layoutFooter() {
        guard let scrollView = scrollView else { return }
        let width = scrollView.bounds.width
        frame = CGRect(x: 0, y: scrollView.contentSize.height, width: width, height: Self.footerHeight)
        activityIndicator.center = CGPoint(x: width / 2 - 50, y: Self.footerHeight / 2)
        imageView.frame = CGRect(x: width / 2 - 70, y: (Self.footerHeight - 24) / 2, width: 24, height: 24)
        stateLabel.frame = CGRect(x: 0, y: 0, width: width, height: Self.footerHeight)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layoutFooter()
    }

    /// 滚动到底部时自动触发加载。
    private func evaluateAutomaticTrigger(_ scrollView: UIScrollView) {
        guard !isHidden,
              state == .idle,
              scrollView.contentSize.height > 0 else { return }

        // 内容已不足一屏时不自动触发, 与 MJRefresh 自动 footer 行为一致。
        let visibleHeight = scrollView.bounds.height
            - scrollView.adjustedContentInset.top
            - scrollView.adjustedContentInset.bottom
        guard scrollView.contentSize.height > visibleHeight else { return }

        // 当 footer 进入可视区域(接近底部)时触发。
        let triggerOffsetY = scrollView.contentSize.height
            - scrollView.bounds.height
            + scrollView.adjustedContentInset.bottom
        if scrollView.contentOffset.y >= triggerOffsetY {
            beginRefreshing()
        }
    }

    /// 进入刷新(等价 MJRefresh `beginRefreshing`)。
    func beginRefreshing() {
        guard state != .refreshing, state != .noMoreData else { return }
        state = .refreshing
        refreshingBlock?()
    }

    /// 由用户主动触发的刷新(等价原 ObjC 中设置 labelIsTrigger 后 beginRefreshing)。
    func beginRefreshingByUser() {
        isTriggerByUser = true
        beginRefreshing()
        isTriggerByUser = false
    }

    /// 结束刷新(等价 MJRefresh `endRefreshing`)。
    func endRefreshing() {
        if state == .refreshing {
            state = .idle
        }
    }

    /// 结束刷新并标记没有更多数据(等价 MJRefresh `endRefreshingWithNoMoreData`)。
    func endRefreshingWithNoMoreData() {
        state = .noMoreData
    }

    /// 重置"没有更多数据"状态(等价 MJRefresh `resetNoMoreData`)。
    func resetNoMoreData() {
        if state == .noMoreData {
            state = .idle
        }
    }

    private func updateAppearanceForState() {
        switch state {
        case .refreshing, .willRefresh:
            if indicatorImage == nil {
                activityIndicator.startAnimating()
            }
            stateLabel.text = nil
        case .noMoreData:
            activityIndicator.stopAnimating()
            stateLabel.text = SJRefreshLocalized.noMoreDataText
        default: // idle / pulling
            activityIndicator.stopAnimating()
            stateLabel.text = nil
        }
    }
}

/// footer 文案本地化(原 MJRefresh 由其内置 bundle 提供; 这里给出与之等价的中英文案)。
private enum SJRefreshLocalized {
    static var noMoreDataText: String {
        let lang = Locale.preferredLanguages.first ?? "en"
        if lang.hasPrefix("zh") {
            return "已经全部加载完毕"
        }
        return "No more data"
    }
}

