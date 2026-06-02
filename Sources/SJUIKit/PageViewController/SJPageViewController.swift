//
//  SJPageViewController.swift
//  SJPageViewController_Example
//
//  Created by BlueDancer on 2020/1/9.
//  Copyright © 2020 changsanjiang@gmail.com. All rights reserved.
//
//  https://github.com/changsanjiang/SJPageViewController
//  QQGroup: 930508201
//
//  由 ObjC 版 SJPageViewController.h/.m 转换而来 (Swift 6.3, 同属 module SJUIKit)
//

import UIKit

// MARK: - HeaderMode 枚举

///
/// tracking      - 顶部下拉时, headerView 跟随移动
/// pinnedToTop   - 顶部下拉时, headerView 固定在顶部
/// aspectFill    - 顶部下拉时, headerView 同比放大
///
@objc(SJPageViewControllerHeaderMode)
public enum SJPageViewControllerHeaderMode: UInt {
    case tracking = 0
    case pinnedToTop
    case aspectFill
}

// MARK: - Options Key

/// 对应 ObjC `SJPageViewControllerOptionsKey` (NSString 类型别名)
public typealias SJPageViewControllerOptionsKey = String

/// 页间距 option key
///
/// 注: 全局常量不能标注 @objc (Swift 限制). 此模块已纯 Swift 化, 同 module 内直接以该符号引用即可,
/// 取值与 ObjC 版字符串一致, 不影响 options 字典查表语义.
public let SJPageViewControllerOptionInterPageSpacingKey: SJPageViewControllerOptionsKey = "SJPageViewControllerOptionInterPageSpacingKey"

// MARK: - 协议

/// headerView 可使用 auto layout 时遵循该协议, 由 contentView 自适应高度.
@MainActor
@objc(SJPageViewControllerHeaderViewProtocol)
public protocol SJPageViewControllerHeaderViewProtocol: NSObjectProtocol {
    @objc var contentView: UIView { get }
}

@MainActor
@objc(SJPageViewControllerDataSource)
public protocol SJPageViewControllerDataSource: NSObjectProtocol {
    @objc(numberOfViewControllersInPageViewController:)
    func numberOfViewControllers(in pageViewController: SJPageViewController) -> UInt
    @objc(pageViewController:viewControllerAtIndex:)
    func pageViewController(_ pageViewController: SJPageViewController, viewControllerAt index: Int) -> UIViewController

    /// 请设置 headerView 的 frame, width/height 最好设置为整数
    @objc(viewForHeaderInPageViewController:)
    optional func viewForHeader(in pageViewController: SJPageViewController) -> UIView?
}

@MainActor
@objc(SJPageViewControllerDelegate)
public protocol SJPageViewControllerDelegate: NSObjectProtocol {
    /// HeaderView 钉在顶部时保留的高度
    @objc(heightForHeaderPinToVisibleBoundsWithPageViewController:)
    optional func heightForHeaderPinToVisibleBounds(with pageViewController: SJPageViewController) -> CGFloat

    /// HeaderView 的控制模式
    @objc(modeForHeaderWithPageViewController:)
    optional func modeForHeader(with pageViewController: SJPageViewController) -> SJPageViewControllerHeaderMode

    /// 设置子控制器视图中的 `childScrollView.contentInset.bottom`
    @objc(pageViewController:minimumBottomInsetForViewController:)
    optional func pageViewController(_ pageViewController: SJPageViewController, minimumBottomInsetFor viewController: UIViewController) -> CGFloat

    /// 设置子控制器视图中的 `childScrollView.contentInset.top`
    @objc(pageViewController:maximumTopInsetForViewController:)
    optional func pageViewController(_ pageViewController: SJPageViewController, maximumTopInsetFor viewController: UIViewController) -> CGFloat

    /// HeaderView 可见范围发生改变的回调
    @objc(pageViewController:headerViewVisibleRectDidChange:)
    optional func pageViewController(_ pageViewController: SJPageViewController, headerViewVisibleRectDidChange visibleRect: CGRect)

    /// 正在某个范围内滚动. range.location 为左边, NSMaxRange(range) 为右边; progress 0为最左 1为最右.
    @objc(pageViewController:didScrollInRange:distanceProgress:)
    optional func pageViewController(_ pageViewController: SJPageViewController, didScrollIn range: NSRange, distanceProgress progress: CGFloat)

    @objc(pageViewController:focusedIndexDidChange:)
    optional func pageViewController(_ pageViewController: SJPageViewController, focusedIndexDidChange index: UInt)
    @objc(pageViewController:willDisplayViewController:atIndex:)
    optional func pageViewController(_ pageViewController: SJPageViewController, willDisplay viewController: UIViewController?, at index: Int)
    @objc(pageViewController:didEndDisplayingViewController:atIndex:)
    optional func pageViewController(_ pageViewController: SJPageViewController, didEndDisplaying viewController: UIViewController?, at index: Int)

    @objc(pageViewControllerDidScroll:)
    optional func pageViewControllerDidScroll(_ pageViewController: SJPageViewController)

    @objc(pageViewControllerWillBeginDragging:)
    optional func pageViewControllerWillBeginDragging(_ pageViewController: SJPageViewController)
    @objc(pageViewControllerDidEndDragging:willDecelerate:)
    optional func pageViewControllerDidEndDragging(_ pageViewController: SJPageViewController, willDecelerate decelerate: Bool)

    @objc(pageViewControllerWillBeginDecelerating:)
    optional func pageViewControllerWillBeginDecelerating(_ pageViewController: SJPageViewController)
    @objc(pageViewControllerDidEndDecelerating:)
    optional func pageViewControllerDidEndDecelerating(_ pageViewController: SJPageViewController)

    @objc(pageViewControllerWillLayoutSubviews:)
    optional func pageViewControllerWillLayoutSubviews(_ pageViewController: SJPageViewController)
}

// MARK: - SJPageViewController

@MainActor
@objc(SJPageViewController)
public class SJPageViewController: UIViewController, UICollectionViewDataSource, SJPageCollectionViewDelegate, UICollectionViewDelegateFlowLayout {

    // KVO 上下文键 (与 ObjC 版 static const 字符串等价)
    private static let kContentOffset = "contentOffset"
    private static let kState = "state"
    private static let kBounds = "bounds"
    private static let kFrame = "frame"
    private static let kReuseIdentifierForCell = "1"

    private var options: [SJPageViewControllerOptionsKey: Any]?
    private var previousBounds: CGRect = .zero
    private var previousOffset: CGFloat = 0

    private var isResponse_focusedIndexDidChange = false
    private var isResponse_willDisplayViewController = false
    private var isResponse_didEndDisplayingViewController = false
    private var isResponse_didScrollInRange = false
    private var isResponse_headerViewVisibleRectDidChange = false
    private var isResponse_minimumBottomInsetForViewController = false
    private var isResponse_maximumTopInsetForViewController = false
    private var isResponse_heightForHeaderPinToVisibleBounds = false
    private var isResponse_modeForHeader = false
    private var isResponse_viewForHeader = false
    private var isResponse_willBeginDragging = false
    private var isResponse_didEndDragging = false
    private var isResponse_didScroll = false
    private var isResponse_willBeginDecelerating = false
    private var isResponse_didEndDecelerating = false
    private var isResponse_willLayoutSubviews = false

    private var needsReloadPageViewController = false
    private var _numberOfViewControllers: Int = 0
    private var _headerView: UIView?
    private var hasHeader = false

    private var viewControllers: [Int: UIViewController] = [:]
    private var _collectionView: SJPageCollectionView?

    private var _heightForHeaderBounds: CGFloat = 0

    // KVO observation tokens (替代 ObjC 基于 context 指针的手动 KVO)
    private var contentOffsetObservers: [ObjectIdentifier: NSKeyValueObservation] = [:]
    private var panStateObservers: [ObjectIdentifier: NSKeyValueObservation] = [:]
    private var headerBoundsObserver: NSKeyValueObservation?
    private var headerFrameObserver: NSKeyValueObservation?

    // MARK: 公开属性

    @objc public weak var dataSource: SJPageViewControllerDataSource? {
        didSet {
            if dataSource !== oldValue {
                isResponse_viewForHeader = dataSource?.responds(to: #selector(SJPageViewControllerDataSource.viewForHeader(in:))) ?? false
                reloadPageViewController()
            }
        }
    }

    @objc public weak var delegate: SJPageViewControllerDelegate? {
        didSet {
            if delegate !== oldValue {
                let d = delegate
                isResponse_heightForHeaderPinToVisibleBounds = d?.responds(to: #selector(SJPageViewControllerDelegate.heightForHeaderPinToVisibleBounds(with:))) ?? false
                isResponse_modeForHeader = d?.responds(to: #selector(SJPageViewControllerDelegate.modeForHeader(with:))) ?? false
                isResponse_focusedIndexDidChange = d?.responds(to: #selector(SJPageViewControllerDelegate.pageViewController(_:focusedIndexDidChange:))) ?? false
                isResponse_willDisplayViewController = d?.responds(to: #selector(SJPageViewControllerDelegate.pageViewController(_:willDisplay:at:))) ?? false
                isResponse_didEndDisplayingViewController = d?.responds(to: #selector(SJPageViewControllerDelegate.pageViewController(_:didEndDisplaying:at:))) ?? false
                isResponse_didScrollInRange = d?.responds(to: #selector(SJPageViewControllerDelegate.pageViewController(_:didScrollIn:distanceProgress:))) ?? false
                isResponse_headerViewVisibleRectDidChange = d?.responds(to: #selector(SJPageViewControllerDelegate.pageViewController(_:headerViewVisibleRectDidChange:))) ?? false
                isResponse_didScroll = d?.responds(to: #selector(SJPageViewControllerDelegate.pageViewControllerDidScroll(_:))) ?? false
                isResponse_willBeginDragging = d?.responds(to: #selector(SJPageViewControllerDelegate.pageViewControllerWillBeginDragging(_:))) ?? false
                isResponse_didEndDragging = d?.responds(to: #selector(SJPageViewControllerDelegate.pageViewControllerDidEndDragging(_:willDecelerate:))) ?? false
                isResponse_willBeginDecelerating = d?.responds(to: #selector(SJPageViewControllerDelegate.pageViewControllerWillBeginDecelerating(_:))) ?? false
                isResponse_didEndDecelerating = d?.responds(to: #selector(SJPageViewControllerDelegate.pageViewControllerDidEndDecelerating(_:))) ?? false
                isResponse_maximumTopInsetForViewController = d?.responds(to: #selector(SJPageViewControllerDelegate.pageViewController(_:maximumTopInsetFor:))) ?? false
                isResponse_minimumBottomInsetForViewController = d?.responds(to: #selector(SJPageViewControllerDelegate.pageViewController(_:minimumBottomInsetFor:))) ?? false
                isResponse_willLayoutSubviews = d?.responds(to: #selector(SJPageViewControllerDelegate.pageViewControllerWillLayoutSubviews(_:))) ?? false
            }
        }
    }

    @objc public private(set) var focusedIndex: Int = NSNotFound {
        didSet {
            // 注意: 真正的去重判断在 setFocusedIndex 中完成, 这里不再处理.
        }
    }

    /// childScrollView.contentInset.top
    @objc public var maximumTopInset: CGFloat = 0
    /// childScrollView.contentInset.bottom
    @objc public var minimumBottomInset: CGFloat = 0
    @objc public var bounces: Bool = false {
        didSet {
            _collectionView?.bounces = bounces
        }
    }

    @objc public var numberOfViewControllers: Int {
        _numberOfViewControllers
    }

    @objc public var focusedViewController: UIViewController? {
        viewController(at: focusedIndex)
    }

    @objc public var cachedViewControllers: [UIViewController]? {
        Array(viewControllers.values)
    }

    @objc public var headerView: UIView? {
        _headerView
    }

    @objc public var heightForHeaderBounds: CGFloat {
        get { _heightForHeaderBounds }
        set { _heightForHeaderBounds = newValue }
    }

    @objc public var heightForHeaderPinToVisibleBounds: CGFloat {
        if isResponse_heightForHeaderPinToVisibleBounds {
            return delegate?.heightForHeaderPinToVisibleBounds?(with: self) ?? 0
        }
        return 0
    }

    @objc public var panGestureRecognizer: UIPanGestureRecognizer {
        collectionView.panGestureRecognizer
    }

    @objc public var contentOffset: CGPoint {
        _collectionView?.contentOffset ?? .zero
    }

    @objc(isDragging) public var isDragging: Bool {
        _collectionView?.isDragging ?? false
    }

    @objc(isDecelerating) public var isDecelerating: Bool {
        _collectionView?.isDecelerating ?? false
    }

    // SJPageMenuBarControl 分类: 设置 pageMenuBar 进行联动
    @objc public var pageMenuBar: SJPageMenuBar? {
        didSet {
            oldValue?.pageViewController = nil
            pageMenuBar?.pageViewController = self
            if let bar = pageMenuBar {
                let idx = Int(bitPattern: UInt(bar.focusedIndex))
                let focused = bar.focusedIndex
                if focused != NSNotFound && Int(focused) != focusedIndex {
                    setViewController(at: Int(focused))
                }
                _ = idx
            }
        }
    }

    // MARK: - 初始化

    @objc(pageViewControllerWithOptions:)
    public class func pageViewController(options: [SJPageViewControllerOptionsKey: Any]?) -> SJPageViewController {
        SJPageViewController(options: options)
    }

    @objc(initWithOptions:)
    public init(options: [SJPageViewControllerOptionsKey: Any]?) {
        super.init(nibName: nil, bundle: nil)
        edgesForExtendedLayout = []
        focusedIndex = NSNotFound
        self.options = options
        needsReloadPageViewController = true
    }

    public override init(nibName nibNameOrNil: String?, bundle nibBundleOrNil: Bundle?) {
        super.init(nibName: nil, bundle: nil)
        edgesForExtendedLayout = []
        focusedIndex = NSNotFound
        self.options = nil
        needsReloadPageViewController = true
    }

    @objc public required init?(coder: NSCoder) {
        super.init(coder: coder)
        edgesForExtendedLayout = []
        focusedIndex = NSNotFound
        needsReloadPageViewController = true
    }

    deinit {
        // KVO observation 在持有 token 释放时自动注销, 与 ObjC 版 dealloc 中移除观察等价.
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        _setupViews()
    }

    // MARK: - 公开方法

    @objc public func reloadPageViewController() {
        _setNeedsReloadPageViewController()
    }

    @objc(setViewControllerAtIndex:)
    public func setViewController(at index: Int) {
        _reloadPageViewControllerIfNeeded()
        if _isSafeIndex(index) {
            UIView.performWithoutAnimation {
                if collectionView.bounds.size.width != 0 {
                    let offset = CGFloat(index) * collectionView.bounds.size.width
                    collectionView.setContentOffset(CGPoint(x: offset, y: 0), animated: false)
                }
            }
            _setFocusedIndex(index)
        }
    }

    @objc(viewControllerAtIndex:)
    public func viewController(at index: Int) -> UIViewController? {
        _reloadPageViewControllerIfNeeded()
        if _isSafeIndex(index) {
            if let vc = viewControllers[index] {
                return vc
            }
            guard let dataSource else { return nil }
            let vc = dataSource.pageViewController(self, viewControllerAt: index)
            viewControllers[index] = vc
            return vc
        }
        return nil
    }

    @objc(indexOfViewController:)
    public func index(of viewController: UIViewController) -> Int {
        _reloadPageViewControllerIfNeeded()
        for (key, obj) in viewControllers {
            if viewController === obj {
                return key
            }
        }
        return NSNotFound
    }

    @objc(isViewControllerVisibleAtIndex:)
    public func isViewControllerVisible(at idx: Int) -> Bool {
        if _isSafeIndex(idx) {
            if idx == focusedIndex { return true }
            for indexPath in collectionView.indexPathsForVisibleItems {
                if indexPath.item == idx {
                    guard let cell = collectionView.cellForItem(at: indexPath) as? SJPageViewControllerItemCell else { return false }
                    return cell.viewController != nil &&
                        cell.convert(cell.bounds, to: view).contains(collectionView.convert(collectionView.bounds, to: view))
                }
            }
        }
        return false
    }

    // MARK: - focusedIndex setter

    // 私有内部 setter, 含去重判断与 delegate 回调.
    // 命名为 _setFocusedIndex 以避免与属性 focusedIndex 自动生成的 setter 访问器 (setFocusedIndex:) 冲突.
    private func _setFocusedIndex(_ newValue: Int) {
        if newValue != focusedIndex {
            focusedIndex = newValue
            if isResponse_focusedIndexDidChange {
                delegate?.pageViewController?(self, focusedIndexDidChange: UInt(newValue))
            }
        }
    }

    // MARK: - SJPageCollectionView (UIScrollViewDelegate via UICollectionViewDelegate)

    public func scrollViewDidScroll(_ scrollView: UIScrollView) {
        if scrollView.isDragging || scrollView.isDecelerating {
            _updateFocusedIndex()
            _callScrollInRange()
        }
        _insertHeaderViewForRootViewController()

        if isResponse_didScroll {
            delegate?.pageViewControllerDidScroll?(self)
        }
    }

    public func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        if isResponse_willBeginDragging {
            delegate?.pageViewControllerWillBeginDragging?(self)
        }
    }

    public func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate { _insertHeaderViewForFocusedViewController() }

        if isResponse_didEndDragging {
            delegate?.pageViewControllerDidEndDragging?(self, willDecelerate: decelerate)
        }
    }

    public func scrollViewWillBeginDecelerating(_ scrollView: UIScrollView) {
        if isResponse_willBeginDecelerating {
            delegate?.pageViewControllerWillBeginDecelerating?(self)
        }
    }

    public func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        _insertHeaderViewForFocusedViewController()

        if isResponse_didEndDecelerating {
            delegate?.pageViewControllerDidEndDecelerating?(self)
        }
    }

    // MARK: - child scroll view KVO 处理

    private func _childScrollViewContentOffsetDidChange(_ childScrollView: UIScrollView, oldOffset: CGPoint, newOffset: CGPoint) {
        if collectionView.isDecelerating || collectionView.isDragging { return }

        let newValue = newOffset.y
        let oldValue = oldOffset.y

        if newValue == oldValue { return }
        _setupContentInsetForChildScrollView(childScrollView)

        // 同步 scrollViewItem, 当前 child scrollView 的 contentOffset
        if !childScrollView.sj_locked() {
            for vc in viewControllers.values {
                if let scrollViewItem = vc.sj_scrollViewItem, childScrollView === scrollViewItem.scrollView {
                    scrollViewItem.contentOffset = childScrollView.contentOffset
                    break
                }
            }
        }

        // header的悬浮控制
        if childScrollView === currentVisibleViewController?.sj_scrollViewItem?.scrollView {

            _insertHeaderViewForFocusedViewController()

            let offset = childScrollView.contentOffset.y
            var frame = _headerView?.frame ?? .zero

            let topInset = _maximumTopInsetForChildScrollView(childScrollView)
            let headerHeight = heightForHeaderBounds
            let maxTopOffset = headerHeight + topInset
            let pinnedHeight = heightForHeaderPinToVisibleBounds
            let headerMode = modeForHeader
            let pinnedOffset = offset - headerHeight + pinnedHeight
            var y = frame.origin.y
            // 向上移动
            if newValue >= oldValue {
                if y <= pinnedOffset { y = pinnedOffset }
            }
            // 向下移动
            else {
                y += newValue - oldValue
                if y <= -maxTopOffset { y = -maxTopOffset }
            }

            switch headerMode {
            case .tracking:
                frame.origin.x = 0
                frame.origin.y = y
            case .pinnedToTop:
                if offset <= -maxTopOffset {
                    y = offset
                }
                frame.origin.x = 0
                frame.origin.y = y
            case .aspectFill:
                var extend: CGFloat = 0
                if offset <= -maxTopOffset {
                    extend = (-offset - maxTopOffset)
                    y = offset
                }
                frame.origin.x = -extend * 0.5
                frame.origin.y = y
                frame.size.width = view.bounds.size.width + extend
                frame.size.height = headerHeight + extend
            }

            _headerView?.sj_lock()
            _headerView?.frame = frame
            _headerView?.sj_unlock()
            if headerMode == .aspectFill { _headerView?.layoutIfNeeded() }

            var indictorTopInset = headerHeight
            if y <= -headerHeight { indictorTopInset = -y }
            if childScrollView.scrollIndicatorInsets.top != indictorTopInset {
                childScrollView.scrollIndicatorInsets = UIEdgeInsets(top: indictorTopInset, left: 0, bottom: 0, right: 0)
            }

            if isResponse_headerViewVisibleRectDidChange {
                var progress = 1 - abs(y - offset) / maxTopOffset
                if progress <= 0 { progress = 0 }
                else if progress >= 1 { progress = 1 }
                let rect = CGRect(x: 0, y: 0, width: frame.size.width, height: frame.size.height * progress)
                delegate?.pageViewController?(self, headerViewVisibleRectDidChange: rect)
            }
        }
    }

    // MARK: -

    private func _setupViews() {
        view.clipsToBounds = true
        view.addSubview(collectionView)
    }

    private var collectionView: SJPageCollectionView {
        if _collectionView == nil {
            let spacing = (options?[SJPageViewControllerOptionInterPageSpacingKey] as? NSNumber)?.doubleValue ?? 0
            let layout = UICollectionViewFlowLayout()
            layout.scrollDirection = .horizontal
            layout.minimumLineSpacing = CGFloat(spacing)
            layout.minimumInteritemSpacing = 0
            let cv = SJPageCollectionView(frame: .zero, collectionViewLayout: layout)
            cv.backgroundColor = .clear
            cv.isPagingEnabled = true
            cv.showsVerticalScrollIndicator = false
            cv.showsHorizontalScrollIndicator = false
            cv.contentInset = UIEdgeInsets(top: 0, left: 0, bottom: 0, right: CGFloat(spacing))
            cv.bounces = bounces
            cv.contentInsetAdjustmentBehavior = .never
            cv.register(SJPageViewControllerItemCell.self, forCellWithReuseIdentifier: SJPageViewController.kReuseIdentifierForCell)
            cv.dataSource = self
            cv.delegate = self
            _collectionView = cv
        }
        return _collectionView!
    }

    // MARK: - UICollectionViewDataSource / Delegate

    public func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        _numberOfViewControllers
    }

    public func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        collectionView.dequeueReusableCell(withReuseIdentifier: SJPageViewController.kReuseIdentifierForCell, for: indexPath)
    }

    public func collectionView(_ collectionView: UICollectionView, willDisplay cell: UICollectionViewCell, forItemAt indexPath: IndexPath) {
        guard let cell = cell as? SJPageViewControllerItemCell else { return }
        let idx = indexPath.item
        let oldViewController = cell.viewController
        let newViewController = viewController(at: indexPath.item)
        cell.viewController = newViewController

        if oldViewController !== newViewController {
            _removePageChildViewController(oldViewController)

            if let newViewController {
                addChild(newViewController)
                newViewController.view.frame = cell.bounds
                cell.contentView.addSubview(newViewController.view)
                newViewController.view.layoutIfNeeded()

                if hasHeader {
                    guard let childScrollView = newViewController.sj_lookupScrollView() else {
                        assertionFailure("The scrollView can't be nil!")
                        return
                    }
                    let cellBounds = cell.bounds
                    var scrollViewItem = newViewController.sj_scrollViewItem
                    if scrollViewItem == nil {
                        let item = SJPageScrollViewItem()
                        item.scrollView = childScrollView
                        newViewController.sj_scrollViewItem = item
                        scrollViewItem = item

                        // scrollViewItem 为空, 则为首次出现:
                        //   - 修正 scrollIndicatorInsets & contentInset & contentOffset
                        //   - 是否需要添加 headerView 到第一个显示的 childScrollView
                        //   - kvo contentOffset
                        childScrollView.frame = cellBounds
                        childScrollView.automaticallyAdjustsScrollIndicatorInsets = false
                        childScrollView.contentInsetAdjustmentBehavior = .never
                        let heightForHeaderBounds = self.heightForHeaderBounds
                        let topInset = _maximumTopInsetForChildScrollView(childScrollView)
                        let offset = heightForHeaderBounds + topInset
                        if _headerView?.superview == nil {
                            _headerView?.sj_lock()
                            _headerView?.frame = CGRect(x: 0, y: -offset, width: cellBounds.size.width, height: heightForHeaderBounds)
                            _headerView?.sj_unlock()
                            if let header = _headerView {
                                childScrollView.addSubview(header)
                            }
                        }
                        childScrollView.scrollIndicatorInsets = UIEdgeInsets(top: offset, left: 0, bottom: 0, right: 0)
                        _setupContentInsetForChildScrollView(childScrollView)
                        childScrollView.setContentOffset(CGPoint(x: 0, y: -offset), animated: false)
                        _observeChildScrollView(childScrollView)
                        item.contentOffset = CGPoint(x: 0, y: -topInset)
                    } else {
                        _setupContentInsetForChildScrollView(childScrollView)
                    }

                    if let item = scrollViewItem, let sv = item.scrollView, sv.sj_locked() == false {
                        let intersection = heightForIntersectionBounds
                        var contentOffset = item.contentOffset
                        contentOffset.y += item.intersection - intersection
                        if sv.contentOffset != contentOffset {
                            sv.sj_lock()
                            sv.setContentOffset(contentOffset, animated: false)
                            sv.sj_unlock()
                        }
                    }

                    if focusedIndex == idx && !collectionView.isDecelerating && !collectionView.isDragging {
                        _insertHeaderViewForFocusedViewController()
                    }
                }
            }
        }

        if isResponse_willDisplayViewController {
            delegate?.pageViewController?(self, willDisplay: newViewController, at: idx)
        }
    }

    public func collectionView(_ collectionView: UICollectionView, didEndDisplaying cell: UICollectionViewCell, forItemAt indexPath: IndexPath) {
        guard let cell = cell as? SJPageViewControllerItemCell else { return }
        let viewController = cell.viewController
        if hasHeader {
            if let scrollViewItem = viewController?.sj_scrollViewItem {
                scrollViewItem.intersection = heightForIntersectionBounds
                scrollViewItem.contentOffset = scrollViewItem.scrollView?.contentOffset ?? .zero
            }
        }

        if isResponse_didEndDisplayingViewController {
            delegate?.pageViewController?(self, didEndDisplaying: viewController, at: indexPath.item)
        }

        _removePageChildViewController(viewController)
        cell.viewController = nil
    }

    public func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        view.bounds.size
    }

    // MARK: - SJPageCollectionViewDelegate

    public func collectionView(_ collectionView: UICollectionView,
                               gestureRecognizer: UIPanGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        if gestureRecognizer.state == .failed || gestureRecognizer.state == .cancelled {
            return false
        }

        if gestureRecognizer === collectionView.panGestureRecognizer && numberOfViewControllers != 0 {
            let location = gestureRecognizer.location(in: view)
            if hasHeader {
                if let header = _headerView, let superview = header.superview,
                   superview.convert(header.frame, to: view).contains(location) {
                    gestureRecognizer.state = .cancelled
                    return false
                }
            }

            let leftEdgeRect = _rect(for: .left)
            let rightEdgeRect = _rect(for: .right)
            if leftEdgeRect.contains(location) {
                if let webCls = NSClassFromString("UIWebTouchEventsGestureRecognizer"), otherGestureRecognizer.isKind(of: webCls) {
                    otherGestureRecognizer.state = .cancelled
                    return true
                }
                if otherGestureRecognizer is UIPanGestureRecognizer {
                    let translate = gestureRecognizer.translation(in: collectionView)
                    if translate.x > 0 && translate.y == 0 && focusedIndex != 0 {
                        otherGestureRecognizer.state = .cancelled
                        return true
                    }
                }
            } else if rightEdgeRect.contains(location) {
                if let webCls = NSClassFromString("UIWebTouchEventsGestureRecognizer"), otherGestureRecognizer.isKind(of: webCls) {
                    otherGestureRecognizer.state = .cancelled
                    return true
                }
                if otherGestureRecognizer is UIPanGestureRecognizer {
                    let translate = gestureRecognizer.translation(in: collectionView)
                    if translate.x < 0 && translate.y == 0 && focusedIndex != numberOfViewControllers - 1 {
                        otherGestureRecognizer.state = .cancelled
                        return true
                    }
                }
            }
        }
        return false
    }

    // MARK: -

    /// childScrollView.contentInset.top
    private func _maximumTopInsetForChildScrollView(_ childScrollView: UIScrollView) -> CGFloat {
        if isResponse_maximumTopInsetForViewController,
           let vc = childScrollView.sj_page_lookupResponder(for: UIViewController.self) as? UIViewController {
            return delegate?.pageViewController?(self, maximumTopInsetFor: vc) ?? maximumTopInset
        }
        return maximumTopInset
    }

    /// childScrollView.contentInset.bottom
    private func _minimumBottomInsetForChildScrollView(_ childScrollView: UIScrollView) -> CGFloat {
        if isResponse_minimumBottomInsetForViewController,
           let vc = childScrollView.sj_page_lookupResponder(for: UIViewController.self) as? UIViewController {
            return delegate?.pageViewController?(self, minimumBottomInsetFor: vc) ?? minimumBottomInset
        }
        return minimumBottomInset
    }

    private var heightForIntersectionBounds: CGFloat {
        if let header = _headerView {
            let rect = header.convert(header.bounds, to: view)
            let intersection = view.bounds.intersection(rect)
            return (intersection.isEmpty || intersection.isNull) ? 0 : intersection.size.height
        }
        return 0
    }

    private var modeForHeader: SJPageViewControllerHeaderMode {
        if isResponse_modeForHeader {
            return delegate?.modeForHeader?(with: self) ?? .tracking
        }
        return .tracking
    }

    private var currentVisibleViewController: UIViewController? {
        (collectionView.visibleCells.last as? SJPageViewControllerItemCell)?.viewController
    }

    public override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let bounds = view.bounds
        if previousBounds != bounds {
            previousBounds = bounds
            _remakeConstraints()
        }
        if isResponse_willLayoutSubviews {
            delegate?.pageViewControllerWillLayoutSubviews?(self)
        }
    }

    public override func willMove(toParent parent: UIViewController?) {
        parent?.edgesForExtendedLayout = []
        super.willMove(toParent: parent)
    }

    // MARK: -

    private func _callScrollInRange() {
        let horizontalOffset = collectionView.contentOffset.x
        let width = collectionView.bounds.size.width
        guard width != 0 else { return }
        let position = horizontalOffset / width

        let left = Int(floor(position))
        let right = Int(ceil(position))

        if left >= 0 && right < numberOfViewControllers {
            let progress = position - CGFloat(left)
            let range = NSRange(location: left, length: right - left)

            if isResponse_didScrollInRange {
                delegate?.pageViewController?(self, didScrollIn: NSRange(location: left, length: right - left), distanceProgress: progress)
            } else if let bar = pageMenuBar {
                bar.scrollInRange(range, distanceProgress: progress)
            }
        }
    }

    private func _updateFocusedIndex() {
        let horizontalOffset = collectionView.contentOffset.x
        let width = collectionView.bounds.size.width
        guard width != 0 else { return }
        let position = horizontalOffset / width
        _setFocusedIndex(Int(horizontalOffset > previousOffset ? ceil(position) : position))
        previousOffset = horizontalOffset
    }

    private func _insertHeaderViewForRootViewController() {
        if hasHeader, let header = _headerView, let superview = header.superview {
            let horizontalOffset = collectionView.contentOffset.x
            var frame = superview.convert(header.frame, to: view)
            let lastItemOffset = CGFloat(numberOfViewControllers - 1) * collectionView.bounds.size.width
            if horizontalOffset <= 0 {
                frame.origin.x = -horizontalOffset
            } else if horizontalOffset >= lastItemOffset {
                frame.origin.x = lastItemOffset - horizontalOffset
            } else {
                frame.origin.x = 0
            }
            frame.size = CGSize(width: view.bounds.size.width, height: heightForHeaderBounds)
            header.sj_lock()
            header.frame = frame
            header.sj_unlock()
            if header.superview !== view {
                view.insertSubview(header, aboveSubview: collectionView)
            }
        }
    }

    private func _insertHeaderViewForFocusedViewController() {
        if hasHeader, let header = _headerView, let superview = header.superview {
            // 停止滑动时, 将 headerView 恢复到 child scrollView 中
            guard let childScrollView = focusedViewController?.sj_scrollViewItem?.scrollView else { return }
            let frame = superview.convert(header.frame, to: childScrollView)
            header.sj_lock()
            header.frame = frame
            header.sj_unlock()
            childScrollView.addSubview(header)
        }
    }

    private func _isSafeIndex(_ index: Int) -> Bool {
        index < numberOfViewControllers && index >= 0
    }

    private func _rect(for edge: UIRectEdge) -> CGRect {
        var rect = CGRect.zero
        if edge.contains(.left) {
            rect.size.width = 50
            rect.size.height = view.bounds.size.height
        } else if edge.contains(.right) {
            rect.origin.x = view.bounds.size.width - 50
            rect.size.width = 50
            rect.size.height = view.bounds.size.height
        }
        return rect
    }

    private func _setupContentInsetForChildScrollView(_ childScrollView: UIScrollView?) {
        guard let childScrollView else { return }
        let heightForHeaderBounds = self.heightForHeaderBounds
        let heightForHeaderPinToVisibleBounds = self.heightForHeaderPinToVisibleBounds

        let minimumBottomInset = _minimumBottomInsetForChildScrollView(childScrollView)
        let maximumTopInset = _maximumTopInsetForChildScrollView(childScrollView)

        let bounds = view.bounds
        let boundsHeight = bounds.size.height
        let contentHeight = childScrollView.contentSize.height

        let topInset = heightForHeaderBounds + maximumTopInset
        var bottomInset = minimumBottomInset
        if contentHeight < boundsHeight {
            bottomInset = ceil(boundsHeight - contentHeight - heightForHeaderPinToVisibleBounds)
        }
        if bottomInset < minimumBottomInset { bottomInset = minimumBottomInset }

        var insets = childScrollView.contentInset
        if insets.top != topInset || insets.bottom != bottomInset {
            insets.top = topInset
            insets.bottom = bottomInset
            childScrollView.contentInset = insets
        }
    }

    private func _setNeedsReloadPageViewController() {
        needsReloadPageViewController = true
        performSelector(onMainThread: #selector(_reloadPageViewControllerIfNeeded), with: nil, waitUntilDone: false, modes: [RunLoop.Mode.common.rawValue])
    }

    @objc private func _reloadPageViewControllerIfNeeded() {
        if needsReloadPageViewController {
            _reloadPageViewController()
        }
    }

    private func _reloadPageViewController() {
        needsReloadPageViewController = false

        _removeHeaderView()
        _removeViewControllers()
        _reloadViewControllers()
        if _numberOfViewControllers != 0 { _reloadHeaderView() }
        _fixFocusedIndex()
    }

    private func _remakeConstraints() {
        let bounds = view.bounds
        let spacing = (options?[SJPageViewControllerOptionInterPageSpacingKey] as? NSNumber)?.doubleValue ?? 0
        collectionView.frame = CGRect(x: 0, y: 0, width: bounds.size.width + CGFloat(spacing), height: bounds.size.height)

        if hasHeader, let header = _headerView {
            var frame = header.frame
            let width = bounds.size.width
            if frame.size.width != width {
                frame.size.width = width
                header.frame = frame
            }
        }

        collectionView.reloadData()
        setViewController(at: focusedIndex)
    }

    private func _fixFocusedIndex() {
        if _numberOfViewControllers != 0 {
            var fixed = focusedIndex
            if fixed == NSNotFound {
                fixed = 0
            } else if fixed >= _numberOfViewControllers {
                fixed = _numberOfViewControllers - 1
            }
            setViewController(at: fixed)
        }
    }

    private func _reloadViewControllers() {
        _numberOfViewControllers = Int(dataSource?.numberOfViewControllers(in: self) ?? 0)
        collectionView.reloadData()
    }

    private func _reloadHeaderView() {
        if isResponse_viewForHeader {
            _headerView = dataSource?.viewForHeader?(in: self) ?? nil
            if let header = _headerView {
                hasHeader = true
                let target: UIView = (header as? SJPageViewControllerHeaderViewProtocol)?.contentView ?? header
                // 用 NSKeyValueObservation 替代基于 context 指针的手动 KVO, 行为等价 (initial + new)
                headerBoundsObserver = target.observe(\.bounds, options: [.new, .initial]) { [weak self] obj, _ in
                    MainActor.assumeIsolated {
                        self?._headerTargetSizeDidChange(target: obj)
                    }
                }
                headerFrameObserver = target.observe(\.frame, options: [.new, .initial]) { [weak self] obj, _ in
                    MainActor.assumeIsolated {
                        self?._headerTargetSizeDidChange(target: obj)
                    }
                }
            }
        }
    }

    // 对应 ObjC observeValueForKeyPath 中 kBounds / kFrame 分支
    private func _headerTargetSizeDidChange(target: UIView) {
        guard let header = _headerView, !header.sj_locked() else { return }
        let height = target.bounds.size.height
        if height != _heightForHeaderBounds {
            let offsetY = height - _heightForHeaderBounds
            _heightForHeaderBounds = height
            if target !== header {
                var bounds = header.frame
                bounds.size.height = _heightForHeaderBounds
                header.sj_lock()
                header.frame = bounds
                header.sj_unlock()
            }
            _setupContentInsetForChildScrollView(focusedViewController?.sj_lookupScrollView())
            if let childScrollView = focusedViewController?.sj_lookupScrollView() {
                _setupContentInsetForChildScrollView(childScrollView)
                var offset = childScrollView.contentOffset
                offset.y -= offsetY
                childScrollView.setContentOffset(offset, animated: false)
            }
        }
    }

    private func _observeChildScrollView(_ childScrollView: UIScrollView) {
        let key = ObjectIdentifier(childScrollView)
        contentOffsetObservers[key] = childScrollView.observe(\.contentOffset, options: [.new, .old]) { [weak self] obj, change in
            guard let oldValue = change.oldValue, let newValue = change.newValue else { return }
            MainActor.assumeIsolated {
                self?._childScrollViewContentOffsetDidChange(obj, oldOffset: oldValue, newOffset: newValue)
            }
        }
        let pan = childScrollView.panGestureRecognizer
        let panKey = ObjectIdentifier(pan)
        panStateObservers[panKey] = pan.observe(\.state, options: [.new]) { [weak self] gesture, _ in
            MainActor.assumeIsolated {
                if gesture.state == .began {
                    self?._insertHeaderViewForFocusedViewController()
                }
            }
        }
    }

    private func _removeViewControllers() {
        for vc in viewControllers.values {
            if let item = vc.sj_scrollViewItem {
                if let sv = item.scrollView {
                    let pan = sv.panGestureRecognizer
                    panStateObservers[ObjectIdentifier(pan)] = nil
                    contentOffsetObservers[ObjectIdentifier(sv)] = nil
                }
                vc.sj_scrollViewItem = nil
            }
        }
        viewControllers.removeAll()
    }

    private func _removeHeaderView() {
        if _headerView != nil {
            headerBoundsObserver?.invalidate()
            headerBoundsObserver = nil
            headerFrameObserver?.invalidate()
            headerFrameObserver = nil
            _headerView?.removeFromSuperview()
            _headerView = nil
            hasHeader = false
        }
    }

    private func _removePageChildViewController(_ viewController: UIViewController?) {
        guard let viewController else { return }
        viewController.willMove(toParent: nil)
        viewController.view.removeFromSuperview()
        viewController.removeFromParent()
        viewController.didMove(toParent: nil)
    }
}

// MARK: - SJPageItem

@MainActor
@objc(SJPageItem)
public final class SJPageItem: NSObject {
    private var _size: CGSize = .zero
    private var _viewControllerLoader: (() -> UIViewController?)?
    private var _menuViewLoader: (() -> (UIView & SJPageMenuItemViewProtocol)?)?

    @objc public private(set) var tag: Int = 0

    private var _viewController: UIViewController?
    @objc public var viewController: UIViewController? {
        get {
            if _viewController == nil, let loader = _viewControllerLoader {
                _viewController = loader()
            }
            return _viewController
        }
        set { _viewController = newValue }
    }

    private var _menuView: (UIView & SJPageMenuItemViewProtocol)?
    @objc public var menuView: (UIView & SJPageMenuItemViewProtocol)? {
        get {
            if _menuView == nil, let loader = _menuViewLoader {
                _menuView = loader()
            }
            return _menuView
        }
        set { _menuView = newValue }
    }

    // MARK: 初始化器 (与 ObjC 版一一对应)

    @objc(initWithViewControllerLoader:menuViewLoader:)
    public convenience init(viewControllerLoader: (() -> UIViewController?)?,
                            menuViewLoader: (() -> (UIView & SJPageMenuItemViewProtocol)?)?) {
        self.init(tag: 0, viewControllerLoader: viewControllerLoader, menuViewLoader: menuViewLoader)
    }
    @objc(initWithViewControllerLoader:)
    public convenience init(viewControllerLoader: (() -> UIViewController?)?) {
        self.init(tag: 0, viewControllerLoader: viewControllerLoader, menuViewLoader: nil)
    }
    @objc(initWithViewController:menuView:)
    public convenience init(viewController: UIViewController?, menuView: (UIView & SJPageMenuItemViewProtocol)?) {
        self.init(tag: 0, viewController: viewController, menuView: menuView)
    }
    @objc(initWithViewController:)
    public convenience init(viewController: UIViewController?) {
        self.init(tag: 0, viewController: viewController, menuView: nil)
    }
    @objc(initWithMenuViewLoader:)
    public convenience init(menuViewLoader: (() -> (UIView & SJPageMenuItemViewProtocol)?)?) {
        self.init(tag: 0, viewControllerLoader: nil, menuViewLoader: menuViewLoader)
    }
    @objc(initWithMenuView:)
    public convenience init(menuView: (UIView & SJPageMenuItemViewProtocol)?) {
        self.init(tag: 0, viewController: nil, menuView: menuView)
    }
    @objc(initWithTag:viewControllerLoader:menuViewLoader:)
    public convenience init(tag: Int,
                            viewControllerLoader: (() -> UIViewController?)?,
                            menuViewLoader: (() -> (UIView & SJPageMenuItemViewProtocol)?)?) {
        self.init(tag: tag)
        if let viewControllerLoader { _viewControllerLoader = viewControllerLoader }
        if let menuViewLoader { _menuViewLoader = menuViewLoader }
    }
    @objc(initWithTag:viewControllerLoader:)
    public convenience init(tag: Int, viewControllerLoader: (() -> UIViewController?)?) {
        self.init(tag: tag, viewControllerLoader: viewControllerLoader, menuViewLoader: nil)
    }
    @objc(initWithTag:viewController:menuView:)
    public convenience init(tag: Int, viewController: UIViewController?, menuView: (UIView & SJPageMenuItemViewProtocol)?) {
        self.init(tag: tag)
        if let viewController { _viewController = viewController }
        if let menuView { _menuView = menuView }
    }
    @objc(initWithTag:viewController:)
    public convenience init(tag: Int, viewController: UIViewController?) {
        self.init(tag: tag, viewController: viewController, menuView: nil)
    }
    @objc(initWithTag:menuViewLoader:)
    public convenience init(tag: Int, menuViewLoader: (() -> (UIView & SJPageMenuItemViewProtocol)?)?) {
        self.init(tag: tag, viewControllerLoader: nil, menuViewLoader: menuViewLoader)
    }
    @objc(initWithTag:menuView:)
    public convenience init(tag: Int, menuView: (UIView & SJPageMenuItemViewProtocol)?) {
        self.init(tag: tag, viewController: nil, menuView: menuView)
    }
    @objc(initWithTag:)
    public init(tag: Int) {
        super.init()
        if tag != 0 { self.tag = tag }
    }

    @objc(sizeForMenuViewWithTransitionProgress:)
    public func sizeForMenuView(withTransitionProgress transitionProgress: CGFloat) -> CGSize {
        if _size.width == 0 {
            sizeToFit()
        }
        return _size
    }

    @objc public func sizeToFit() {
        let view = menuView
        view?.sizeToFit()
        _size = view?.bounds.size ?? .zero
    }
}

// MARK: - SJPageItemManager

@MainActor
@objc(SJPageItemManager)
public final class SJPageItemManager: NSObject {
    private var items: [SJPageItem]?

    @objc public var numberOfPageItems: Int {
        items?.count ?? 0
    }

    @objc(viewControllerAtIndex:)
    public func viewController(at index: Int) -> UIViewController? {
        if _isGettingSafeIndex(index) {
            return items?[index].viewController
        }
        return nil
    }

    @objc(menuViewAtIndex:)
    public func menuView(at index: Int) -> (UIView & SJPageMenuItemViewProtocol)? {
        if _isGettingSafeIndex(index) {
            return items?[index].menuView
        }
        return nil
    }

    @objc(pageItemForTag:)
    public func pageItem(forTag tag: Int) -> SJPageItem? {
        items?.first { $0.tag == tag }
    }

    @objc(pageItemForViewController:)
    public func pageItem(for viewController: UIViewController) -> SJPageItem? {
        items?.first { $0.viewController === viewController }
    }

    @objc(pageItemAtIndex:)
    public func pageItem(at index: Int) -> SJPageItem? {
        items?[index]
    }

    @objc(sizeForMenuViewAtIndex:transitionProgress:)
    public func sizeForMenuView(at index: Int, transitionProgress: CGFloat) -> CGSize {
        items?[index].sizeForMenuView(withTransitionProgress: transitionProgress) ?? .zero
    }

    @objc(addPageItem:)
    public func addPageItem(_ pageItem: SJPageItem?) {
        guard let pageItem else { return }
        if items == nil { items = [] }
        items?.append(pageItem)
    }

    @objc(addPageItemWithType:viewController:menuView:)
    public func addPageItem(withType type: Int, viewController: UIViewController, menuView: UIView & SJPageMenuItemViewProtocol) {
        addPageItem(SJPageItem(tag: type, viewController: viewController, menuView: menuView))
    }

    @objc public func removeAllPageItems() {
        items?.removeAll()
    }

    private func _isGettingSafeIndex(_ index: Int) -> Bool {
        index >= 0 && index < (items?.count ?? 0)
    }
}

