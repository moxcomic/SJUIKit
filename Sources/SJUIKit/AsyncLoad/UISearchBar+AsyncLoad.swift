//
//  UISearchBar+AsyncLoad.swift
//  SJUIKit
//
//  Created by 畅三江 on 2019/1/8.
//  Copyright © 2019 changsanjiang@gmail.com. All rights reserved.
//
//  说明:
//  - UISearchBar 异步加载图标 / 搜索框背景图扩展, 行为与 ObjC 版严格等价。
//  - 选择器保持原样; UIKit 相关 -> @MainActor。

import UIKit

@MainActor
extension UISearchBar {

    /// 异步加载指定图标(icon)在指定状态下的图片。
    @objc(asyncLoadIconImage:forSearchBarIcon:state:)
    public func asyncLoadIconImage(
        _ imageBlock: @escaping () -> UIImage?,
        forSearchBarIcon icon: UISearchBar.Icon,
        state: UIControl.State
    ) {
        weak var weakSelf = self
        SJAsyncLoader.asyncLoad(with: imageBlock) { result in
            guard let self = weakSelf else { return }
            self.setImage(result as? UIImage, for: icon, state: state)
        }
    }

    /// 异步加载指定状态下的搜索框背景图。
    @objc(asyncLoadSearchFieldBackgroundImage:forState:)
    public func asyncLoadSearchFieldBackgroundImage(
        _ imageBlock: @escaping () -> UIImage?,
        for state: UIControl.State
    ) {
        weak var weakSelf = self
        SJAsyncLoader.asyncLoad(with: imageBlock) { result in
            guard let self = weakSelf else { return }
            self.setSearchFieldBackgroundImage(result as? UIImage, for: state)
        }
    }
}

