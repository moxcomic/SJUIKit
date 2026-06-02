//
//  SJPageMenuBarScrollIndicator.swift
//  SJPageViewController_Example
//
//  Created by BlueDancer on 2020/2/11.
//  Copyright © 2020 changsanjiang@gmail.com. All rights reserved.
//
//  由 ObjC 版 SJPageMenuBarScrollIndicator.h/.m 转换而来 (Swift 6.3, 同属 module SJUIKit)
//

import UIKit

/// 菜单栏默认滚动指示器实现 (胶囊形状)
@MainActor
@objc(SJPageMenuBarScrollIndicator)
public final class SJPageMenuBarScrollIndicator: UIView, SJPageMenuBarScrollIndicatorProtocol {
    public override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = bounds.size.height * 0.5
    }
}

// 说明: ObjC 中类名 SJPageMenuBarScrollIndicator 与协议名 SJPageMenuBarScrollIndicator 同名,
// Swift 不允许类与协议重名. 为保证对 ObjC 暴露的协议名不变 (@objc(SJPageMenuBarScrollIndicator) 在
// SJPageMenuBarInterfaces.swift 中), 此处给协议在 Swift 侧起别名 SJPageMenuBarScrollIndicatorProtocol,
// 真正的 ObjC 运行时协议名仍是 SJPageMenuBarScrollIndicator.
public typealias SJPageMenuBarScrollIndicatorProtocol = SJPageMenuBarScrollIndicator_ObjCProtocol

