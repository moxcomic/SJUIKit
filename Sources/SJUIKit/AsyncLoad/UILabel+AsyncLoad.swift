//
//  UILabel+AsyncLoad.swift
//  SJUIKit
//
//  Created by 畅三江 on 2018/12/22.
//  Copyright © 2018 changsanjiang@gmail.com. All rights reserved.
//
//  说明:
//  - UILabel 异步加载富文本扩展, 行为与 ObjC 版严格等价。
//  - 选择器保持原样; UIKit 相关 -> @MainActor。

import UIKit

@MainActor
extension UILabel {

    /// 异步加载富文本并设置 attributedText。
    @objc(asyncLoadAttributedString:)
    public func asyncLoadAttributedString(_ attributedStringBlock: @escaping () -> NSAttributedString?) {
        weak var weakSelf = self
        SJAsyncLoader.asyncLoad(with: attributedStringBlock) { result in
            guard let self = weakSelf else { return }
            self.attributedText = result as? NSAttributedString
        }
    }
}

