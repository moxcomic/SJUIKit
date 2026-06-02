//
//  SJPlaceholderView.swift
//  SJUIKit
//
//  Created by 畅三江 on 2016/5/28.
//  Copyright © 2018年 changsanjiang@gmail.com. All rights reserved.
//

import UIKit

/// 列表为空时的占位视图, 对应原 ObjC `SJPlaceholderView`。
///
/// 是一个 `UIControl`, 点击触发 `clickedBackgroundExeBlock`。
@objc(SJPlaceholderView)
@MainActor
public final class SJPlaceholderView: UIControl {

    /// 提示文案标签。懒加载, 与原版一致(首次访问时才创建并加约束)。
    @objc public var label: UILabel {
        if let label = _label {
            return label
        }
        let label = UILabel()
        _label = label
        addSubview(label)
        needRefreshLabelConstraints(_insets)
        return label
    }
    private var _label: UILabel?

    /// 文案四周内边距, 变更时刷新标签约束。
    @objc public var insets: UIEdgeInsets {
        get { _insets }
        set {
            guard _insets != newValue else { return }
            _insets = newValue
            needRefreshLabelConstraints(newValue)
        }
    }
    private var _insets: UIEdgeInsets = .zero

    /// 点击占位视图(背景)时的回调。
    @objc public var clickedBackgroundExeBlock: ((SJPlaceholderView) -> Void)?

    @objc public override init(frame: CGRect) {
        super.init(frame: frame)
        addTarget(self, action: #selector(clickedBackground(_:)), for: .touchUpInside)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func clickedBackground(_ sender: UIControl) {
        clickedBackgroundExeBlock?(self)
    }

    /// 根据 insets 重建标签约束(与原 ObjC `_needRefreshLabelConstraints:` 等价)。
    private func needRefreshLabelConstraints(_ insets: UIEdgeInsets) {
        guard let label = _label else { return }

        // 移除与 label 相关的旧约束
        for cons in constraints.reversed() {
            if (cons.secondItem as? UILabel) === label || (cons.firstItem as? UILabel) === label {
                removeConstraint(cons)
            }
        }

        label.translatesAutoresizingMaskIntoConstraints = false
        let views = ["_label": label]
        let vFormat = "V:|-\(insets.top)-[_label]-\(insets.bottom)-|"
        let hFormat = "H:|-\(insets.left)-[_label]-\(insets.right)-|"
        addConstraints(NSLayoutConstraint.constraints(withVisualFormat: vFormat,
                                                      options: .alignAllLeading,
                                                      metrics: nil,
                                                      views: views))
        addConstraints(NSLayoutConstraint.constraints(withVisualFormat: hFormat,
                                                      options: .alignAllLeading,
                                                      metrics: nil,
                                                      views: views))
    }
}

