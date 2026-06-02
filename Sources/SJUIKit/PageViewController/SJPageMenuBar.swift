//
//  SJPageMenuBar.swift
//  SJPageViewController_Example
//
//  Created by BlueDancer on 2020/2/10.
//  Copyright © 2020 changsanjiang@gmail.com. All rights reserved.
//
//  由 ObjC 版 SJPageMenuBar.h/.m + SJPageMenuBarSubclass.h 转换而来
//  (Swift 6.3, 同属 module SJUIKit)
//

import UIKit
import ObjectiveC.runtime

// MARK: - 枚举

@objc(SJPageMenuBarDistribution)
public enum SJPageMenuBarDistribution: UInt {
    case equalSpacing = 0
    /// fill equally 将忽略 spacing, 所有 item 等宽分布
    case fillEqually
}

@objc(SJPageMenuBarScrollIndicatorLayoutMode)
public enum SJPageMenuBarScrollIndicatorLayoutMode: UInt {
    case specifiedWidth = 0
    case equalItemViewContentWidth
    case equalItemViewLayoutWidth
}

// MARK: - 协议

@MainActor
@objc(SJPageMenuBarDataSource)
public protocol SJPageMenuBarDataSource: NSObjectProtocol {
    @objc(numberOfItemsInPageMenuBar:)
    func numberOfItems(in bar: SJPageMenuBar) -> UInt
    @objc(pageMenuBar:viewForItemAtIndex:)
    func pageMenuBar(_ bar: SJPageMenuBar, viewForItemAt index: Int) -> UIView & SJPageMenuItemViewProtocol
}

@MainActor
@objc(SJPageMenuBarDelegate)
public protocol SJPageMenuBarDelegate: NSObjectProtocol {
    /// transitionProgress 0..1, 1 => isFocused
    @objc(pageMenuBar:sizeForItemAtIndex:transitionProgress:)
    func pageMenuBar(_ bar: SJPageMenuBar, sizeForItemAt index: UInt, transitionProgress: CGFloat) -> CGSize

    @objc(pageMenuBar:focusedIndexDidChange:)
    optional func pageMenuBar(_ bar: SJPageMenuBar, focusedIndexDidChange index: UInt)

    @objc(pageMenuBar:tintColorForItemAtIndex:inContext:)
    optional func pageMenuBar(_ bar: SJPageMenuBar, tintColorForItemAt index: UInt, in context: SJPageMenuBarScrollInRangeTransitionContext) -> UIColor
}

@MainActor
@objc(SJPageMenuBarGestureHandler)
public protocol SJPageMenuBarGestureHandler: NSObjectProtocol {
    /// 单击手势的处理, 默认为滚动到点击的位置
    @objc var singleTapHandler: ((SJPageMenuBar, CGPoint) -> Void)? { get set }
}

// MARK: - 过渡上下文

@MainActor
@objc(SJPageMenuBarScrollInRangeTransitionContext)
public final class SJPageMenuBarScrollInRangeTransitionContext: NSObject {
    @objc public let range: NSRange
    @objc public let distanceProgress: CGFloat

    @objc(initWithRange:distanceProgress:)
    public init(range: NSRange, distanceProgress progress: CGFloat) {
        self.range = range
        self.distanceProgress = progress
        super.init()
    }
}

// MARK: - 默认手势处理器

@MainActor
final class SJPageMenuBarGestureHandlerImpl: NSObject, SJPageMenuBarGestureHandler {
    var singleTapHandler: ((SJPageMenuBar, CGPoint) -> Void)?
}

// MARK: - SJPageMenuBar

@MainActor
@objc(SJPageMenuBar)
public class SJPageMenuBar: UIView {

    // 与 SJPageViewController 的联动 (同 module 内, 原 __has_include 恒为真)
    internal weak var pageViewController: SJPageViewController?

    private var _scrollView: UIScrollView?
    private var itemViews: [UIView & SJPageMenuItemViewProtocol]?
    private var fadeMaskLayer: CAGradientLayer?
    private var previousBounds: CGRect = .zero

    private var delegateSizeForItem = false
    private var needsReloadData = false
    private var needsRemakeConstraints = false

    // MARK: 公开属性

    @objc public weak var dataSource: SJPageMenuBarDataSource? {
        didSet {
            if dataSource !== oldValue {
                _setNeedsReloadData()
            }
        }
    }

    @objc public weak var delegate: SJPageMenuBarDelegate? {
        didSet {
            if delegate !== oldValue {
                delegateSizeForItem = delegate?.responds(to: #selector(SJPageMenuBarDelegate.pageMenuBar(_:sizeForItemAt:transitionProgress:))) ?? false
                _setNeedsReloadData()
            }
        }
    }

    // NSNotFound (= NSIntegerMax) 以 UInt 表示, 语义与 ObjC NSUInteger 持有 NSNotFound 一致.
    private static let notFound: UInt = UInt(bitPattern: NSNotFound)

    private var _focusedIndex: UInt = SJPageMenuBar.notFound

    /// 当前聚焦的下标.
    ///
    /// 保留 ObjC 自定义 setter `setFocusedIndex:` 的语义: 仅当下标合法且发生变化时才更新, 并触发
    /// item 状态刷新与 delegate 回调. 该 setter 即对应 ObjC 运行时选择器 setFocusedIndex:.
    @objc public var focusedIndex: UInt {
        get { _focusedIndex }
        set { _setFocusedIndex(newValue) }
    }

    @objc public var numberOfItems: UInt {
        UInt(itemViews?.count ?? 0)
    }

    /// default is `SJPageMenuBarDistributionEqualSpacing`.
    @objc public var distribution: SJPageMenuBarDistribution = .equalSpacing {
        didSet {
            if distribution != oldValue {
                _setNeedsRemakeConstraints()
            }
        }
    }

    /// default is `UIEdgeInsetsZero`.
    @objc public var contentInsets: UIEdgeInsets = .zero {
        didSet {
            if contentInsets != oldValue {
                scrollView.contentInset = contentInsets
                _setNeedsRemakeConstraints()
            }
        }
    }

    /// default is `16`.
    @objc public var itemSpacing: CGFloat = 16 {
        didSet {
            if itemSpacing != oldValue {
                _setNeedsRemakeConstraints()
            }
        }
    }

    private var _itemTintColor: UIColor?
    @objc public var itemTintColor: UIColor! {
        get {
            if _itemTintColor == nil {
                _itemTintColor = UIColor.systemGray
            }
            return _itemTintColor
        }
        set {
            _itemTintColor = newValue
            _resetTintColorForMenuItemViews()
        }
    }

    private var _focusedItemTintColor: UIColor?
    @objc public var focusedItemTintColor: UIColor! {
        get {
            if _focusedItemTintColor == nil {
                _focusedItemTintColor = UIColor.systemBlue
            }
            return _focusedItemTintColor
        }
        set {
            _focusedItemTintColor = newValue
            _resetTintColorForMenuItemViews()
        }
    }

    /// default is `1.0`.
    @objc public var minimumZoomScale: CGFloat = 1.0 {
        didSet {
            if minimumZoomScale != oldValue {
                _setNeedsRemakeConstraints()
            }
        }
    }

    /// default is `1.0`. must be > minimum zoom scale to enable zooming.
    @objc public var maximumZoomScale: CGFloat = 1.0 {
        didSet {
            if maximumZoomScale != oldValue {
                _setNeedsRemakeConstraints()
            }
        }
    }

    /// default is `YES`.
    @objc public var showsScrollIndicator: Bool {
        get { !(_scrollIndicator?.isHidden ?? true) }
        set { _scrollIndicator?.isHidden = !newValue }
    }

    /// default is `CGSize(12, 2)`.
    @objc public var scrollIndicatorSize: CGSize = CGSize(width: 12, height: 2) {
        didSet {
            if scrollIndicatorSize != oldValue {
                _remakeConstraintsForScrollIndicator(focusedIndex: Int(focusedIndex))
            }
        }
    }

    /// default is .zero. scrollIndicator.size = scrollIndicatorSize + scrollIndicatorExpansionSize
    @objc public var scrollIndicatorExpansionSize: CGSize = .zero {
        didSet {
            if scrollIndicatorExpansionSize != oldValue {
                _remakeConstraintsForScrollIndicator(focusedIndex: Int(focusedIndex))
            }
        }
    }

    /// default is `3.0`.
    @objc public var scrollIndicatorBottomInset: CGFloat = 3.0 {
        didSet {
            if scrollIndicatorBottomInset != oldValue {
                _remakeConstraintsForScrollIndicator(focusedIndex: Int(focusedIndex))
            }
        }
    }

    private var _scrollIndicatorTintColor: UIColor?
    @objc public var scrollIndicatorTintColor: UIColor! {
        get {
            if _scrollIndicatorTintColor == nil {
                _scrollIndicatorTintColor = UIColor.systemBlue
            }
            return _scrollIndicatorTintColor
        }
        set {
            _scrollIndicatorTintColor = newValue
            _scrollIndicator?.backgroundColor = scrollIndicatorTintColor
        }
    }

    @objc public var scrollIndicatorLayoutMode: SJPageMenuBarScrollIndicatorLayoutMode = .specifiedWidth {
        didSet {
            _remakeConstraintsForScrollIndicator(focusedIndex: Int(focusedIndex))
        }
    }

    /// default is `0`.
    @objc public var baselineOffset: CGFloat = 0 {
        didSet {
            if baselineOffset != oldValue {
                _setNeedsRemakeConstraints()
            }
        }
    }

    /// default is `0`.
    @objc public var centerPositionOffset: CGFloat = 0

    private var _gestureHandler: SJPageMenuBarGestureHandler?
    @objc public var gestureHandler: SJPageMenuBarGestureHandler! {
        get {
            if _gestureHandler == nil {
                let handler = SJPageMenuBarGestureHandlerImpl()
                // 默认实现为: 点击之后滚动过去
                handler.singleTapHandler = { [weak self] bar, location in
                    guard self != nil else { return }
                    bar.scrollToItem(at: UInt(bar.indexOfItemView(at: location)), animated: true)
                }
                _gestureHandler = handler
            }
            return _gestureHandler
        }
        set {
            _gestureHandler = newValue
        }
    }

    private var _scrollIndicator: (UIView & SJPageMenuBarScrollIndicatorProtocol)?
    @objc public var scrollIndicator: (UIView & SJPageMenuBarScrollIndicatorProtocol)! {
        get {
            if _scrollIndicator == nil {
                let indicator = SJPageMenuBarScrollIndicator(frame: .zero)
                indicator.backgroundColor = scrollIndicatorTintColor
                _scrollIndicator = indicator
            }
            return _scrollIndicator
        }
        set {
            if _scrollIndicator !== newValue {
                _scrollIndicator?.removeFromSuperview()
                _scrollIndicator = newValue
                scrollView.addSubview(scrollIndicator)
                if _isSafeIndexForGetting(focusedIndex) {
                    _remakeConstraintsForScrollIndicator(focusedIndex: Int(focusedIndex))
                }
            }
        }
    }

    /// enable fade in on the left. default is `NO`.
    @objc(isEnabledFadeIn) public var isEnabledFadeIn: Bool = false {
        didSet {
            if isEnabledFadeIn != oldValue {
                _resetMask()
            }
        }
    }

    /// enable fade out on the right. default is `NO`.
    @objc(isEnabledFadeOut) public var isEnabledFadeOut: Bool = false {
        didSet {
            if isEnabledFadeOut != oldValue {
                _resetMask()
            }
        }
    }

    @objc public var layoutSubviewsExecuteBlock: ((SJPageMenuBar) -> Void)?

    // MARK: - 懒加载视图

    private var scrollView: UIScrollView {
        if _scrollView == nil {
            let sv = UIScrollView(frame: .zero)
            sv.contentInsetAdjustmentBehavior = .never
            sv.showsVerticalScrollIndicator = false
            sv.showsHorizontalScrollIndicator = false
            _scrollView = sv
        }
        return _scrollView!
    }

    // MARK: - 初始化

    @objc public override init(frame: CGRect) {
        super.init(frame: frame)
        _setupViews()
    }

    @objc public required init?(coder: NSCoder) {
        super.init(coder: coder)
        _setupViews()
    }

    private func _setupViews() {
        _focusedIndex = SJPageMenuBar.notFound
        backgroundColor = UIColor.systemGroupedBackground

        addSubview(scrollView)
        scrollView.addSubview(scrollIndicator)

        let tap = UITapGestureRecognizer(target: self, action: #selector(_handleTap(_:)))
        scrollView.addGestureRecognizer(tap)
    }

    // MARK: - focusedIndex setter (保留原行为)

    // focusedIndex 属性 setter 的实现体. 命名为 _setFocusedIndex 以避免与属性自动生成的 setter
    // 访问器 (setFocusedIndex:) 冲突; ObjC 端的 setFocusedIndex: 选择器由 @objc var focusedIndex 提供.
    private func _setFocusedIndex(_ newIndex: UInt) {
        _reloadDataIfNeeded()
        if _isSafeIndexForGetting(newIndex) && newIndex != _focusedIndex {
            _focusedIndex = newIndex

            itemViews?.enumerated().forEach { idx, obj in
                var v = obj
                v.isFocusedMenuItem = (UInt(idx) == newIndex)
            }

            if let delegate, delegate.responds(to: #selector(SJPageMenuBarDelegate.pageMenuBar(_:focusedIndexDidChange:))) {
                delegate.pageMenuBar?(self, focusedIndexDidChange: newIndex)
            } else if let pvc = pageViewController, !pvc.isViewControllerVisible(at: Int(newIndex)) {
                pvc.setViewController(at: Int(newIndex))
            }
        }
    }

    // MARK: - 滚动

    @objc(scrollToItemAtIndex:animated:)
    public func scrollToItem(at toIdx: UInt, animated: Bool) {
        _reloadDataIfNeeded()
        if _isSafeIndexForGetting(toIdx) && focusedIndex != toIdx {
            let previousIdx = focusedIndex
            _perform(animated: animated) {
                self._remakeConstraints(beginIndex: min(toIdx, previousIdx), focusedIndex: toIdx)
                self._setContentOffsetForScrollView(toIndex: toIdx)
                self._setFocusedIndex(toIdx)
            }
        }
    }

    @objc(scrollInRange:distanceProgress:)
    public func scrollInRange(_ range: NSRange, distanceProgress progress: CGFloat) {
        _reloadDataIfNeeded()
        if _isSafeIndexForGetting(UInt(range.location)) && _isSafeIndexForGetting(UInt(NSMaxRange(range))) {
            _scrollInRange(range, distanceProgress: progress)
        }
    }

    // MARK: - 数据

    @objc public func reloadData() {
        _setNeedsReloadData()
    }

    @objc(viewForItemAtIndex:)
    public func viewForItem(at index: UInt) -> (UIView & SJPageMenuItemViewProtocol)? {
        _reloadDataIfNeeded()
        return _isSafeIndexForGetting(index) ? itemViews?[Int(index)] : nil
    }

    @objc(viewForItemAtPoint:)
    public func viewForItem(at location: CGPoint) -> (UIView & SJPageMenuItemViewProtocol)? {
        _reloadDataIfNeeded()
        let idx = indexOfItemView(at: location)
        return idx == NSNotFound ? nil : viewForItem(at: UInt(idx))
    }

    @objc(indexOfItemView:)
    public func indexOfItemView(_ itemView: UIView & SJPageMenuItemViewProtocol) -> Int {
        if let itemViews, let idx = itemViews.firstIndex(where: { $0 === itemView }) {
            return idx
        }
        return NSNotFound
    }

    @objc(indexOfItemViewAtPoint:)
    public func indexOfItemView(at location: CGPoint) -> Int {
        var retv = NSNotFound
        if let itemViews {
            for (idx, view) in itemViews.enumerated() {
                if view.frame.contains(CGPoint(x: location.x, y: view.frame.origin.y)) {
                    retv = idx
                    break
                }
            }
        }
        return retv
    }

    // MARK: - 增删改移

    @objc(insertItemAtIndex:animated:)
    public func insertItem(at index: UInt, animated: Bool) {
        _reloadDataIfNeeded()
        if _isSafeIndexForInserting(index) {
            let oldView = viewForItem(at: index)
            guard let dataSource else { return }
            let newView = dataSource.pageMenuBar(self, viewForItemAt: Int(index))
            if itemViews == nil { itemViews = [] }
            itemViews?.insert(newView, at: Int(index))
            scrollView.insertSubview(newView, at: Int(index))
            var frame = CGRect.zero
            frame.origin.x = oldView?.frame.origin.x ?? 0
            frame.origin.y = bounds.midY
            newView.frame = frame
            newView.alpha = 0.001
            _perform(animated: animated) {
                newView.alpha = 1
                let focusedIndex = self._fixedFocusedIndex()
                self._remakeConstraints(beginIndex: index, focusedIndex: focusedIndex)
                self._setFocusedIndex(focusedIndex)
            }
        }
    }

    @objc(deleteItemAtIndex:animated:)
    public func deleteItem(at index: UInt, animated: Bool) {
        _reloadDataIfNeeded()
        guard let view = viewForItem(at: index) else { return }
        _perform(animated: animated, actions: {
            self.itemViews?.remove(at: Int(index))
            view.alpha = 0.001
            let focusedIndex = self._fixedFocusedIndex()
            self._remakeConstraints(beginIndex: index != 0 ? (index - 1) : 0, focusedIndex: focusedIndex)
            self._remakeConstraintsForScrollIndicator(focusedIndex: focusedIndex == SJPageMenuBar.notFound ? NSNotFound : Int(focusedIndex))
            self._setFocusedIndex(focusedIndex)
        }, completion: { _ in
            view.removeFromSuperview()
            view.alpha = 1
        })
    }

    @objc(reloadItemAtIndex:animated:)
    public func reloadItem(at index: UInt, animated: Bool) {
        _reloadDataIfNeeded()
        if _isSafeIndexForGetting(index), let dataSource {
            let view = dataSource.pageMenuBar(self, viewForItemAt: Int(index))
            itemViews?[Int(index)] = view
            _perform(animated: animated) {
                self._remakeConstraints(beginIndex: index, focusedIndex: self.focusedIndex)
            }
        }
    }

    @objc(moveItemAtIndex:toIndex:animated:)
    public func moveItem(at index: UInt, to newIndex: UInt, animated: Bool) {
        _reloadDataIfNeeded()
        if index == newIndex { return }
        if _isSafeIndexForGetting(index) && _isSafeIndexForGetting(newIndex) {
            _perform(animated: animated) {
                self.itemViews?.swapAt(Int(index), Int(newIndex))
                self.scrollView.exchangeSubview(at: Int(index), withSubviewAt: Int(newIndex))
                var focusedIndex = self.focusedIndex
                if index == self.focusedIndex { focusedIndex = newIndex }
                else if newIndex == self.focusedIndex { focusedIndex = index }
                self._remakeConstraints(beginIndex: min(index, newIndex), focusedIndex: focusedIndex)
                self._setFocusedIndex(focusedIndex)
            }
        }
    }

    // MARK: - 布局

    public override func layoutSubviews() {
        super.layoutSubviews()
        let b = bounds
        if previousBounds != b {
            previousBounds = b
            _scrollView?.frame = b
            _resetMask()
            _remakeConstraints()
            _setContentOffsetForScrollView(toIndex: focusedIndex)
        }
        layoutSubviewsExecuteBlock?(self)
    }

    // MARK: - reloadData 内部

    private func _setNeedsReloadData() {
        if !needsReloadData {
            needsReloadData = true
            performSelector(onMainThread: #selector(_reloadDataIfNeeded), with: nil, waitUntilDone: false, modes: [RunLoop.Mode.common.rawValue])
        }
    }

    @objc private func _reloadDataIfNeeded() {
        if needsReloadData {
            _reloadData()
        }
    }

    private func _reloadData() {
        needsReloadData = false

        if let itemViews, !itemViews.isEmpty {
            itemViews.forEach { $0.removeFromSuperview() }
            self.itemViews?.removeAll()
        }

        guard let dataSource else { return }
        guard delegate != nil else { return }

        if itemViews == nil { itemViews = [] }

        let nItems = dataSource.numberOfItems(in: self)
        var idx: UInt = 0
        while idx < nItems {
            let itemView = dataSource.pageMenuBar(self, viewForItemAt: Int(idx))
            itemViews?.append(itemView)
            scrollView.addSubview(itemView)
            idx += 1
        }

        var focusedIndex = self.focusedIndex
        if focusedIndex != SJPageMenuBar.notFound {
            if focusedIndex >= nItems {
                focusedIndex = nItems - 1
            }
        } else if nItems != 0 {
            focusedIndex = 0
        }

        _remakeConstraints(beginIndex: 0, focusedIndex: focusedIndex)
        _setFocusedIndex(focusedIndex)
    }

    // MARK: - remakeConstraints 内部

    private func _setNeedsRemakeConstraints() {
        if !needsRemakeConstraints {
            needsRemakeConstraints = true
            performSelector(onMainThread: #selector(_remakeConstraintsIfNeeded), with: nil, waitUntilDone: false, modes: [RunLoop.Mode.common.rawValue])
        }
    }

    @objc private func _remakeConstraintsIfNeeded() {
        if needsRemakeConstraints {
            _remakeConstraints()
        }
    }

    private func _remakeConstraints() {
        needsRemakeConstraints = false
        _remakeConstraints(beginIndex: 0, focusedIndex: focusedIndex)
    }

    private func _remakeConstraints(beginIndex index: UInt, focusedIndex: UInt) {
        if bounds.size.height == 0 || bounds.size.width == 0 { return }
        if _isSafeIndexForGetting(index) {
            _remakeConstraintsForMenuItemView(beginIndex: index, focusedIndex: focusedIndex)
            _remakeConstraintsForScrollIndicator(focusedIndex: focusedIndex == SJPageMenuBar.notFound ? NSNotFound : Int(focusedIndex))
        }
    }

    private func _remakeConstraintsForMenuItemView(beginIndex safeIndex: UInt, focusedIndex: UInt) {
        _remakeConstraintsForMenuItemView(beginIndex: safeIndex, zoomScale: { index in
            focusedIndex == index ? self.maximumZoomScale : self.minimumZoomScale
        }, transitionProgress: { index in
            focusedIndex == index ? 1 : 0
        }, tintColor: { index in
            focusedIndex == index ? self.focusedItemTintColor : self.itemTintColor
        }, baselineOffset: { index in
            focusedIndex == index ? 0 : self.baselineOffset
        })
    }

    private func _remakeConstraintsForScrollIndicator(focusedIndex: Int) {
        if bounds.size.height == 0 || bounds.size.width == 0 { return }
        let size = _sizeForScrollIndicator(at: focusedIndex)
        var frame = CGRect(origin: .zero, size: size)
        frame.origin.y = bounds.size.height - scrollIndicatorBottomInset - scrollIndicatorSize.height
        let centerX = (focusedIndex >= 0 && _isSafeIndexForGetting(UInt(focusedIndex))) ? (viewForItem(at: UInt(focusedIndex))?.center.x ?? 0) : 0
        frame.origin.x = centerX - frame.size.width * 0.5
        scrollIndicator.frame = frame
    }

    private func _scrollInRange(_ range: NSRange, distanceProgress progress: CGFloat) {
        let left = range.location
        let right = NSMaxRange(range)

        if left == right || progress <= 0 {
            scrollToItem(at: UInt(left), animated: true)
        } else if progress >= 1 {
            scrollToItem(at: UInt(right), animated: true)
        } else {
            var startIndexForRemakeConstraints = UInt(left)
            var context: SJPageMenuBarScrollInRangeTransitionContext? = nil
            if let delegate, delegate.responds(to: #selector(SJPageMenuBarDelegate.pageMenuBar(_:tintColorForItemAt:in:))) {
                context = SJPageMenuBarScrollInRangeTransitionContext(range: range, distanceProgress: progress)
                startIndexForRemakeConstraints = 0
            }
            let maximumZoomScale = self.maximumZoomScale
            let minimumZoomScale = self.minimumZoomScale
            _remakeConstraintsForMenuItemView(beginIndex: startIndexForRemakeConstraints, zoomScale: { index in
                let zoomScaleLength = maximumZoomScale - minimumZoomScale
                if index == UInt(left) {
                    return maximumZoomScale - zoomScaleLength * progress
                } else if index == UInt(right) {
                    return minimumZoomScale + zoomScaleLength * progress
                }
                return minimumZoomScale
            }, transitionProgress: { index in
                if index == UInt(left) {
                    return 1 - progress
                } else if index == UInt(right) {
                    return progress
                }
                return 0
            }, tintColor: { index in
                if let context, let delegate = self.delegate {
                    return delegate.pageMenuBar?(self, tintColorForItemAt: index, in: context) ?? self.itemTintColor
                } else if index == UInt(left) {
                    return self.itemTintColor.sj_transition(to: self.focusedItemTintColor, progress: 1 - progress)
                } else if index == UInt(right) {
                    return self.itemTintColor.sj_transition(to: self.focusedItemTintColor, progress: progress)
                }
                return self.itemTintColor
            }, baselineOffset: { index in
                if index == UInt(left) {
                    return self.baselineOffset * progress
                } else if index == UInt(right) {
                    return (1 - progress) * self.baselineOffset
                }
                return self.baselineOffset
            })

            guard let itemViews else { return }
            let leftView = itemViews[left]
            let rightView = itemViews[right]
            let leftSize = _sizeForScrollIndicator(at: left)
            let rightSize = _sizeForScrollIndicator(at: right)
            let factor = 1 - abs(rightSize.width - leftSize.width) / max(rightSize.width, leftSize.width)
            let distance = (rightView.frame.maxX - leftView.frame.minX) * factor
            var indicatorWidth: CGFloat = 0
            // 小于 0.5 开始变长
            if progress < 0.5 {
                indicatorWidth = leftSize.width * (1 - progress) + rightSize.width * progress + distance * progress
            }
            // 超过 0.5 开始缩小
            else {
                indicatorWidth = leftSize.width * (1 - progress) + rightSize.width * progress + distance * (1 - progress)
            }
            let maxOffset = rightView.center.x - leftView.center.x
            let currOffset = leftView.center.x + maxOffset * progress - indicatorWidth * 0.5
            var frame = scrollIndicator.frame
            frame.size.width = indicatorWidth
            frame.origin.x = currOffset
            _scrollIndicator?.frame = frame
        }
    }

    private func _remakeConstraintsForMenuItemView(beginIndex safeIndex: UInt,
                                                   zoomScale zoomScaleBlock: (UInt) -> CGFloat,
                                                   transitionProgress: (UInt) -> CGFloat,
                                                   tintColor tintColorBlock: (UInt) -> UIColor,
                                                   baselineOffset baselineOffsetBlock: (UInt) -> CGFloat) {
        if bounds.size.height == 0 || bounds.size.width == 0 { return }
        guard let itemViews else { return }
        let contentLayoutHeight = bounds.size.height - contentInsets.top - contentInsets.bottom
        let contentLayoutWidth = bounds.size.width - contentInsets.left - contentInsets.right
        let itemSpacing = self.itemSpacing
        let itemWidth = (contentLayoutWidth - itemSpacing * (CGFloat(numberOfItems) - 1)) / CGFloat(numberOfItems)
        var prev: (UIView & SJPageMenuItemViewProtocol)? = (safeIndex >= 1) ? viewForItem(at: safeIndex - 1) : nil
        var index = safeIndex
        while index < UInt(itemViews.count) {
            var curr = itemViews[Int(index)]
            // zoomScale
            let zoomScale = zoomScaleBlock(index)
            // transitionProgress
            let progress = transitionProgress(index)
            // tintColor
            let tintColor = tintColorBlock(index)
            // bounds
            var b = curr.bounds
            let size = _sizeForItem(at: index, transitionProgress: progress)
            switch distribution {
            case .equalSpacing:
                b.size = size
            case .fillEqually:
                b.size.width = itemWidth * 1 / zoomScale
                b.size.height = size.height
            }
            // center
            var center = CGPoint.zero
            // center.x
            center.x = b.size.width * 0.5 * zoomScale
            if let prev {
                let presx = prev.transform.a
                center.x += prev.center.x + prev.bounds.size.width * 0.5 * presx + itemSpacing
            }
            // center.y
            center.y = contentLayoutHeight * 0.5 + baselineOffsetBlock(index)

            // curr 为 class 约束协议存在性 (引用语义), updateForItemView 直接修改同一实例,
            // 故无需写回数组 (写回会触发 'itemViews' 为 let 的报错且语义上是冗余的).
            updateForItemView(&curr, zoomScale: zoomScale, transitionProgress: progress, tintColor: tintColor, bounds: b, center: center)
            prev = curr
            index += 1
        }

        scrollView.contentSize = CGSize(width: itemViews.last?.frame.maxX ?? 0, height: bounds.size.height)
    }

    private func _setContentOffsetForScrollView(toIndex safeIndex: UInt) {
        if distribution == .fillEqually {
            return
        }
        guard let toView = viewForItem(at: safeIndex) else { return }
        var offsetX = toView.center.x + centerPositionOffset - scrollView.bounds.size.width * 0.5
        let minX = -scrollView.contentInset.left
        let maxX = scrollView.contentSize.width + scrollView.contentInset.right - scrollView.bounds.size.width
        if offsetX > maxX { offsetX = maxX }
        if offsetX < minX { offsetX = minX }
        scrollView.contentOffset = CGPoint(x: offsetX, y: -scrollView.contentInset.top)
    }

    private func _resetTintColorForMenuItemViews() {
        itemViews?.enumerated().forEach { idx, obj in
            var v = obj
            v.tintColor = (UInt(idx) == focusedIndex) ? focusedItemTintColor : itemTintColor
        }
    }

    @objc private func _handleTap(_ tap: UITapGestureRecognizer) {
        let location = tap.location(in: tap.view)
        if let handler = gestureHandler.singleTapHandler {
            handler(self, location)
        }
    }

    private func _sizeForScrollIndicator(at index: Int) -> CGSize {
        if numberOfItems == 0 { return .zero }
        guard let itemViews, index >= 0, index < itemViews.count else { return .zero }
        var size = CGSize.zero
        switch scrollIndicatorLayoutMode {
        case .specifiedWidth:
            size = scrollIndicatorSize
        case .equalItemViewContentWidth:
            size = itemViews[index].sizeThatFits(CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude))
            size.height = scrollIndicatorSize.height
        case .equalItemViewLayoutWidth:
            size = CGSize(width: itemViews[index].bounds.size.width, height: scrollIndicatorSize.height)
        }
        size.width += scrollIndicatorExpansionSize.width
        size.height += scrollIndicatorExpansionSize.height
        return size
    }

    private func _perform(animated: Bool, actions: @escaping () -> Void) {
        _perform(animated: animated, actions: actions, completion: nil)
    }

    private func _perform(animated: Bool, actions: @escaping () -> Void, completion: ((Bool) -> Void)?) {
        if animated {
            UIView.animate(withDuration: 0.25, animations: actions, completion: completion)
        } else {
            actions()
        }
    }

    private func _fixedFocusedIndex() -> UInt {
        if numberOfItems == 0 {
            return SJPageMenuBar.notFound
        } else if focusedIndex >= numberOfItems {
            return numberOfItems - 1
        }
        return focusedIndex
    }

    private func _resetMask() {
        if isEnabledFadeIn || isEnabledFadeOut {
            let b = bounds
            if b.size.width == 0 { return }

            CATransaction.begin()
            CATransaction.setDisableActions(true)
            if fadeMaskLayer == nil {
                let layer = CAGradientLayer()
                layer.startPoint = CGPoint(x: 0, y: 0)
                layer.endPoint = CGPoint(x: 1, y: 0)
                layer.frame = bounds
                fadeMaskLayer = layer
            }

            let width: CGFloat = 16
            let widthCenti = width / b.size.width

            var locations: [NSNumber] = []
            var colors: [CGColor] = []
            if isEnabledFadeIn {
                locations.append(contentsOf: [0.0, NSNumber(value: Double(widthCenti))])
                colors.append(contentsOf: [UIColor.clear.cgColor, UIColor.white.cgColor])

                locations.append(contentsOf: [NSNumber(value: Double(widthCenti)), NSNumber(value: Double(1 - widthCenti))])
                colors.append(contentsOf: [UIColor.white.cgColor, UIColor.white.cgColor])
            }

            if isEnabledFadeOut {
                if !isEnabledFadeIn {
                    locations.append(contentsOf: [0, NSNumber(value: Double(1 - widthCenti))])
                    colors.append(contentsOf: [UIColor.white.cgColor, UIColor.white.cgColor])
                }

                locations.append(contentsOf: [NSNumber(value: Double(1 - widthCenti)), 1.0])
                colors.append(contentsOf: [UIColor.white.cgColor, UIColor.clear.cgColor])
            }
            fadeMaskLayer?.locations = locations
            fadeMaskLayer?.colors = colors
            fadeMaskLayer?.frame = b
            CATransaction.commit()

            if layer.mask !== fadeMaskLayer {
                layer.mask = fadeMaskLayer
            }
        } else if fadeMaskLayer != nil {
            layer.mask = nil
            fadeMaskLayer = nil
        }
    }

    private func _sizeForItem(at index: UInt, transitionProgress: CGFloat) -> CGSize {
        delegate?.pageMenuBar(self, sizeForItemAt: index, transitionProgress: transitionProgress) ?? .zero
    }

    private func _isSafeIndexForInserting(_ index: UInt) -> Bool {
        index <= numberOfItems
    }

    private func _isSafeIndexForGetting(_ index: UInt) -> Bool {
        index < numberOfItems
    }

    // MARK: - subclass hooks (对应 SJPageMenuBarSubclass.h)

    /// 子类可重写以自定义 item 的过渡表现, 重写时必须调用 super (对应 NS_REQUIRES_SUPER).
    ///
    /// 注意: ObjC 版方法签名为
    /// `updateForItemView:zoomScale:transitionProgress:tintColor:bounds:center:`,
    /// 这里通过 @objc 选择器保留原名以兼容子类化与 ObjC 调用.
    @objc(updateForItemView:zoomScale:transitionProgress:tintColor:bounds:center:)
    open func updateForItemView(_ itemView: UIView & SJPageMenuItemViewProtocol,
                                zoomScale scale: CGFloat,
                                transitionProgress progress: CGFloat,
                                tintColor: UIColor,
                                bounds: CGRect,
                                center: CGPoint) {
        var v = itemView
        v.transform = CGAffineTransform(scaleX: scale, y: scale)
        v.transitionProgress = progress
        v.tintColor = tintColor
        v.bounds = bounds
        v.center = center
    }

    // 内部 inout 包装: 由于协议存在性 (existential) 在 Swift 中是值语义引用, 这里用引用语义封装,
    // 真正修改的是同一个 UIView 实例 (协议受 class 约束), 故等价于 ObjC 直接消息发送.
    private func updateForItemView(_ itemView: inout (UIView & SJPageMenuItemViewProtocol),
                                   zoomScale scale: CGFloat,
                                   transitionProgress progress: CGFloat,
                                   tintColor: UIColor,
                                   bounds: CGRect,
                                   center: CGPoint) {
        updateForItemView(itemView, zoomScale: scale, transitionProgress: progress, tintColor: tintColor, bounds: bounds, center: center)
    }
}

