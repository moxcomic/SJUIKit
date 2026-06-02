//
//  SJMakeView.swift
//  SJUIKit
//
//  Created by 畅三江 on 2019/2/27.
//  Copyright © 2019 畅三江. All rights reserved.
//
//  说明: 由 ObjC 版 SJMakeView.h/.m 转写而来。
//  原实现通过 KVC(setValue:forKey:) 把链式设置的值记录进字典 _m, 然后在
//  install 中再次用 KVC 套用到 result 视图上; 这里改为类型安全的存储属性 +
//  在 install 中直接赋值, 行为与原版严格等价。
//  链式调用属性均为返回闭包的只读计算属性, 闭包接收参数并返回 self, 与原 ObjC
//  的 `make.frame(...).backgroundColor(...)` 调用形式保持一致。
//

import UIKit

// MARK: - UIView

/// 视图构建器基类。
/// 对应 ObjC 的 `SJMakeView`。链式设置后调用 `install` 生成并配置视图。
@MainActor
@objc(SJMakeView)
public class SJMakeView: NSObject {
    // 记录待套用的配置值。使用可选值表示"未设置", 仅对已设置项进行赋值,
    // 与原版仅把出现过的 key 写入 _m 字典、install 时只 enumerate 这些 key 的行为一致。
    fileprivate var _frame: CGRect?
    fileprivate var _backgroundColor: UIColor?
    fileprivate var _contentMode: UIView.ContentMode?
    fileprivate var _clipsToBounds: Bool?

    public override init() {
        super.init()
        // 默认背景色白色(对应原版 init 中 self.backgroundColor([UIColor whiteColor]))。
        _ = self.backgroundColor(.white)
    }

    /// 设置 frame。
    @objc public var frame: (CGRect) -> SJMakeView {
        return { [unowned self] value in
            self._frame = value
            return self
        }
    }

    /// 设置背景色。默认 white。
    @objc public var backgroundColor: (UIColor) -> SJMakeView {
        return { [unowned self] value in
            self._backgroundColor = value
            return self
        }
    }

    /// 设置 contentMode。
    @objc public var contentMode: (UIView.ContentMode) -> SJMakeView {
        return { [unowned self] value in
            self._contentMode = value
            return self
        }
    }

    /// 设置 clipsToBounds。
    @objc public var clipsToBounds: (Bool) -> SJMakeView {
        return { [unowned self] value in
            self._clipsToBounds = value
            return self
        }
    }

    /// 子类重写以提供具体的视图实例(对应 ObjC 的 -result)。
    func result() -> UIView {
        return UIView(frame: .zero)
    }

    /// 把记录的配置套用到新建视图上并返回。对应 ObjC 的 -install。
    @objc public func install() -> UIView {
        let view = result()
        applyBaseAttributes(to: view)
        return view
    }

    /// 套用 SJMakeView 层级记录的基础属性。
    /// 子类在重写 result() 时由本类负责套用基础属性, 子类自有属性在各自的 install 流程中套用。
    fileprivate func applyBaseAttributes(to view: UIView) {
        if let v = _frame { view.frame = v }
        if let v = _backgroundColor { view.backgroundColor = v }
        if let v = _contentMode { view.contentMode = v }
        if let v = _clipsToBounds { view.clipsToBounds = v }
    }
}

// MARK: - UIImageView

/// 图片视图构建器。对应 ObjC 的 `SJMakeImageView`。
@MainActor
@objc(SJMakeImageView)
public class SJMakeImageView: SJMakeView {
    private var _image: UIImage?

    public override init() {
        super.init()
        // 默认 clipsToBounds = YES(对应原版 init)。
        _ = self.clipsToBounds(true)
    }

    /// 设置图片。
    @objc public var image: (UIImage) -> SJMakeImageView {
        return { [unowned self] value in
            self._image = value
            return self
        }
    }

    override func result() -> UIView {
        return UIImageView(frame: .zero)
    }

    public override func install() -> UIView {
        let view = result()
        applyBaseAttributes(to: view)
        if let imageView = view as? UIImageView, let v = _image {
            imageView.image = v
        }
        return view
    }
}

// MARK: - UIScrollView

/// 滚动视图构建器。对应 ObjC 的 `SJMakeScrollView`。
@MainActor
@objc(SJMakeScrollView)
public class SJMakeScrollView: SJMakeView {
    fileprivate var _contentOffset: CGPoint?
    fileprivate var _contentSize: CGSize?
    fileprivate var _contentInset: UIEdgeInsets?
    // delegate 在原版用 IMP4 存入 _m 字典, install 时通过 KVC 套用到 UIScrollView。
    // weak 持有以避免循环引用, 与 UIScrollView.delegate 的语义一致。
    fileprivate weak var _delegate: UIScrollViewDelegate?
    fileprivate var _pagingEnabled: Bool?
    fileprivate var _scrollEnabled: Bool?
    fileprivate var _showsHorizontalScrollIndicator: Bool?
    fileprivate var _showsVerticalScrollIndicator: Bool?
    fileprivate var _scrollIndicatorInsets: UIEdgeInsets?
    fileprivate var _indicatorStyle: UIScrollView.IndicatorStyle?
    fileprivate var _keyboardDismissMode: UIScrollView.KeyboardDismissMode?

    @objc public var contentOffset: (CGPoint) -> SJMakeScrollView {
        return { [unowned self] value in
            self._contentOffset = value
            return self
        }
    }

    @objc public var contentSize: (CGSize) -> SJMakeScrollView {
        return { [unowned self] value in
            self._contentSize = value
            return self
        }
    }

    @objc public var contentInset: (UIEdgeInsets) -> SJMakeScrollView {
        return { [unowned self] value in
            self._contentInset = value
            return self
        }
    }

    @objc public var delegate: (UIScrollViewDelegate) -> SJMakeScrollView {
        return { [unowned self] value in
            self._delegate = value
            return self
        }
    }

    @objc public var pagingEnabled: (Bool) -> SJMakeScrollView {
        return { [unowned self] value in
            self._pagingEnabled = value
            return self
        }
    }

    @objc public var scrollEnabled: (Bool) -> SJMakeScrollView {
        return { [unowned self] value in
            self._scrollEnabled = value
            return self
        }
    }

    @objc public var showsHorizontalScrollIndicator: (Bool) -> SJMakeScrollView {
        return { [unowned self] value in
            self._showsHorizontalScrollIndicator = value
            return self
        }
    }

    @objc public var showsVerticalScrollIndicator: (Bool) -> SJMakeScrollView {
        return { [unowned self] value in
            self._showsVerticalScrollIndicator = value
            return self
        }
    }

    @objc public var scrollIndicatorInsets: (UIEdgeInsets) -> SJMakeScrollView {
        return { [unowned self] value in
            self._scrollIndicatorInsets = value
            return self
        }
    }

    @objc public var indicatorStyle: (UIScrollView.IndicatorStyle) -> SJMakeScrollView {
        return { [unowned self] value in
            self._indicatorStyle = value
            return self
        }
    }

    @objc public var keyboardDismissMode: (UIScrollView.KeyboardDismissMode) -> SJMakeScrollView {
        return { [unowned self] value in
            self._keyboardDismissMode = value
            return self
        }
    }

    override func result() -> UIView {
        return UIScrollView(frame: .zero)
    }

    public override func install() -> UIView {
        let view = result()
        applyBaseAttributes(to: view)
        if let scrollView = view as? UIScrollView {
            applyScrollViewAttributes(to: scrollView)
        }
        return view
    }

    /// 套用 SJMakeScrollView 层级记录的属性。
    fileprivate func applyScrollViewAttributes(to scrollView: UIScrollView) {
        if let v = _contentOffset { scrollView.contentOffset = v }
        if let v = _contentSize { scrollView.contentSize = v }
        if let v = _contentInset { scrollView.contentInset = v }
        if let v = _delegate { scrollView.delegate = v }
        if let v = _pagingEnabled { scrollView.isPagingEnabled = v }
        if let v = _scrollEnabled { scrollView.isScrollEnabled = v }
        if let v = _showsHorizontalScrollIndicator { scrollView.showsHorizontalScrollIndicator = v }
        if let v = _showsVerticalScrollIndicator { scrollView.showsVerticalScrollIndicator = v }
        if let v = _scrollIndicatorInsets { scrollView.scrollIndicatorInsets = v }
        if let v = _indicatorStyle { scrollView.indicatorStyle = v }
        if let v = _keyboardDismissMode { scrollView.keyboardDismissMode = v }
    }
}

// MARK: - UITableView

/// 表格视图构建器。对应 ObjC 的 `SJMakeTableView`。
@MainActor
@objc(SJMakeTableView)
public class SJMakeTableView: SJMakeScrollView {
    // style 在原版用 IMP2 存入 ivar(而非 _m 字典), 因为它需要在构造 UITableView 时使用,
    // 不能等到 install 后再 KVC 设置。给定默认值 .plain(对应原版 init)。
    private var _style: UITableView.Style = .plain
    private var _dataSource: UITableViewDataSource?
    private var _separatorStyle: UITableViewCell.SeparatorStyle?
    private var _separatorColor: UIColor?
    private var _rowHeight: CGFloat?

    public override init() {
        super.init()
        // 默认: style plain, rowHeight 44, separatorStyle none(对应原版 init)。
        _ = self.style(.plain)
        _ = self.rowHeight(44)
        _ = self.separatorStyle(.none)
    }

    /// 设置表格样式。需要在构造时使用, 因此存入 ivar。
    @objc public var style: (UITableView.Style) -> SJMakeTableView {
        return { [unowned self] value in
            self._style = value
            return self
        }
    }

    /// 设置 delegate。原版此处为 @dynamic, 复用父类 SJMakeScrollView 的 delegate 存储,
    /// 这里覆写以保证返回类型为 SJMakeTableView, 行为(写入同一 _delegate)等价。
    @objc public var tableViewDelegate: (UITableViewDelegate) -> SJMakeTableView {
        return { [unowned self] value in
            // UITableViewDelegate 继承自 UIScrollViewDelegate, 复用父类存储。
            self._delegate = value
            return self
        }
    }

    /// 设置 dataSource。
    @objc public var dataSource: (UITableViewDataSource) -> SJMakeTableView {
        return { [unowned self] value in
            self._dataSource = value
            return self
        }
    }

    /// 设置分隔线样式。
    @objc public var separatorStyle: (UITableViewCell.SeparatorStyle) -> SJMakeTableView {
        return { [unowned self] value in
            self._separatorStyle = value
            return self
        }
    }

    /// 设置分隔线颜色。
    @objc public var separatorColor: (UIColor) -> SJMakeTableView {
        return { [unowned self] value in
            self._separatorColor = value
            return self
        }
    }

    /// 设置行高。
    @objc public var rowHeight: (CGFloat) -> SJMakeTableView {
        return { [unowned self] value in
            self._rowHeight = value
            return self
        }
    }

    override func result() -> UIView {
        // 用记录的 style 构造表格视图, 与原版 -result 的 [[UITableView alloc] initWithFrame:style:] 一致。
        return UITableView(frame: .zero, style: _style)
    }

    public override func install() -> UIView {
        let view = result()
        applyBaseAttributes(to: view)
        if let tableView = view as? UITableView {
            // 套用父类(ScrollView)层级属性, 包括通过父类存储的 delegate。
            applyScrollViewAttributes(to: tableView)
            // 套用本层级属性。
            if let v = _dataSource { tableView.dataSource = v }
            if let v = _separatorStyle { tableView.separatorStyle = v }
            if let v = _separatorColor { tableView.separatorColor = v }
            if let v = _rowHeight { tableView.rowHeight = v }
        }
        return view
    }
}

