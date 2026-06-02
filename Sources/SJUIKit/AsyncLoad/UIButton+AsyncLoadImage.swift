//
//  UIButton+AsyncLoadImage.swift
//  SJUIKit
//
//  Created by 畅三江 on 2018/12/14.
//  Copyright © 2018 changsanjiang@gmail.com. All rights reserved.
//
//  说明:
//  - UIButton 异步加载图片 / 背景图 / 富文本标题扩展, 行为与 ObjC 版严格等价。
//  - 选择器保持原样; UIKit 相关 -> @MainActor。

import UIKit

@MainActor
extension UIButton {

    /// 异步加载指定状态的图片(无占位图)。
    @objc(asyncLoadImage:forState:)
    public func asyncLoadImage(_ imageBlock: @escaping () -> UIImage?, for state: UIControl.State) {
        asyncLoadImage(imageBlock, for: state, placeholderImage: nil)
    }

    /// 异步加载指定状态的图片, 加载期间先展示占位图。
    @objc(asyncLoadImage:forState:placeholderImage:)
    public func asyncLoadImage(
        _ imageBlock: @escaping () -> UIImage?,
        for state: UIControl.State,
        placeholderImage: UIImage?
    ) {
        if let placeholderImage = placeholderImage { setImage(placeholderImage, for: state) }
        weak var weakSelf = self
        SJAsyncLoader.asyncLoad(with: imageBlock) { result in
            guard let self = weakSelf else { return }
            self.setImage(result as? UIImage, for: state)
        }
    }

    /// 异步加载指定状态的背景图(无占位图)。
    @objc(asyncLoadBackgroundImage:forState:)
    public func asyncLoadBackgroundImage(_ imageBlock: @escaping () -> UIImage?, for state: UIControl.State) {
        asyncLoadBackgroundImage(imageBlock, for: state, placeholderImage: nil)
    }

    /// 异步加载指定状态的背景图, 加载期间先展示占位图。
    @objc(asyncLoadBackgroundImage:forState:placeholderImage:)
    public func asyncLoadBackgroundImage(
        _ imageBlock: @escaping () -> UIImage?,
        for state: UIControl.State,
        placeholderImage: UIImage?
    ) {
        if let placeholderImage = placeholderImage { setBackgroundImage(placeholderImage, for: state) }
        weak var weakSelf = self
        SJAsyncLoader.asyncLoad(with: imageBlock) { result in
            guard let self = weakSelf else { return }
            self.setBackgroundImage(result as? UIImage, for: state)
        }
    }

    /// 异步加载指定状态的富文本标题。
    @objc(asyncLoadAttributedString:forState:)
    public func asyncLoadAttributedString(
        _ attributedStringBlock: @escaping () -> NSAttributedString?,
        for state: UIControl.State
    ) {
        weak var weakSelf = self
        SJAsyncLoader.asyncLoad(with: attributedStringBlock) { result in
            guard let self = weakSelf else { return }
            self.setAttributedTitle(result as? NSAttributedString, for: state)
        }
    }
}

