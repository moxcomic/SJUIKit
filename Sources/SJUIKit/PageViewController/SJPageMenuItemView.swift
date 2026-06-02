//
//  SJPageMenuItemView.swift
//  SJPageViewController_Example
//
//  Created by BlueDancer on 2020/2/11.
//  Copyright © 2020 changsanjiang@gmail.com. All rights reserved.
//
//  由 ObjC 版 SJPageMenuItemView.h/.m 转换而来 (Swift 6.3, 同属 module SJUIKit)
//
//  此处为 ItemView 的一种实现, 可以直接使用, 但更多用意是作为示例, 鼓励自定义该视图.
//

import UIKit

@MainActor
@objc(SJPageMenuItemView)
public final class SJPageMenuItemView: UIView, SJPageMenuItemViewProtocol {
    private let label: UILabel

    // MARK: - SJPageMenuItemView 协议
    @objc(isFocusedMenuItem) public var isFocusedMenuItem: Bool = false
    @objc public var transitionProgress: CGFloat = 0

    // MARK: - 初始化

    @objc(initWithText:font:)
    public convenience init(text: String, font: UIFont) {
        self.init(frame: .zero)
        label.text = text
        label.font = font
    }

    @objc(initWithAttributedText:)
    public convenience init(attributedText: NSAttributedString) {
        self.init(frame: .zero)
        label.attributedText = attributedText
    }

    public override init(frame: CGRect) {
        label = UILabel(frame: .zero)
        super.init(frame: frame)
        label.font = UIFont.systemFont(ofSize: 20)
        label.textAlignment = .center
        label.textColor = .white
        addSubview(label)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - 文本相关属性

    @objc public var font: UIFont! {
        get { label.font }
        set { label.font = newValue }
    }

    @objc public var text: String? {
        get { label.text }
        set { label.text = newValue }
    }

    @objc public var attributedText: NSAttributedString? {
        get { label.attributedText }
        set { label.attributedText = newValue }
    }

    // MARK: - tintColor (映射到 label.textColor)

    public override var tintColor: UIColor! {
        get { label.textColor }
        set { label.textColor = newValue }
    }

    // MARK: - 布局

    public override var bounds: CGRect {
        didSet {
            label.center = CGPoint(x: bounds.size.width * 0.5, y: bounds.size.height * 0.5)
        }
    }

    public override func sizeThatFits(_ size: CGSize) -> CGSize {
        label.sizeThatFits(size)
    }

    public override func sizeToFit() {
        label.sizeToFit()
        var b = bounds
        b.size = label.bounds.size
        bounds = b
    }
}

// 说明: 同上, 类名与协议名在 ObjC 中均为 SJPageMenuItemView, Swift 不允许重名;
// 协议在 Swift 侧用别名 SJPageMenuItemViewProtocol 引用 (ObjC 运行时协议名仍是 SJPageMenuItemView).
public typealias SJPageMenuItemViewProtocol = SJPageMenuItemView_ObjCProtocol

