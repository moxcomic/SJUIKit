//
//  UITextField+AsyncLoadImage.swift
//  SJUIKit
//
//  Created by 畅三江 on 2019/9/9.
//  Copyright © 2019 changsanjiang@gmail.com. All rights reserved.
//
//  说明:
//  - UITextField 异步加载背景图扩展, 行为与 ObjC 版严格等价。
//  - 选择器保持原样; UIKit 相关 -> @MainActor。

import UIKit

@MainActor
extension UITextField {

    /// 异步加载并设置 background 图片。
    @objc(asyncLoadBackgroundImage:)
    public func asyncLoadBackgroundImage(_ imageBlock: @escaping () -> UIImage?) {
        weak var weakSelf = self
        SJAsyncLoader.asyncLoad(with: imageBlock) { result in
            guard let self = weakSelf else { return }
            self.background = result as? UIImage
        }
    }
}

