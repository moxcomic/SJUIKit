//
//  UIViewController+SJPageViewControllerExtended.swift
//  Pods
//
//  Created by BlueDancer on 2020/2/5.
//
//  由 ObjC 版 UIViewController+SJPageViewControllerExtended.h/.m 转换而来
//  (Swift 6.3, 同属 module SJUIKit)
//

import UIKit
import ObjectiveC.runtime

/// 记录某个子控制器的 scrollView 及其滚动状态
@MainActor
@objc(SJPageScrollViewItem)
public final class SJPageScrollViewItem: NSObject {
    @objc public weak var scrollView: UIScrollView?
    @objc public var intersection: CGFloat = 0
    @objc public var contentOffset: CGPoint = .zero
}

// 仅取地址作为关联对象的唯一 key, 不读写其值; Swift6 严格并发下用 nonisolated(unsafe) 解除全局可变状态约束.
nonisolated(unsafe) private var kSJPageScrollViewItemKey: UInt8 = 0

extension UIViewController {
    /// 关联到子控制器上的 scrollView 状态记录
    @objc public var sj_scrollViewItem: SJPageScrollViewItem? {
        get { objc_getAssociatedObject(self, &kSJPageScrollViewItemKey) as? SJPageScrollViewItem }
        set { objc_setAssociatedObject(self, &kSJPageScrollViewItemKey, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC) }
    }

    /// 在控制器视图层级中查找第一个 scrollView
    @objc(sj_lookupScrollView)
    public func sj_lookupScrollView() -> UIScrollView? {
        _sj_pageLookupScrollView(view)
    }

    private func _sj_pageLookupScrollView(_ view: UIView) -> UIScrollView? {
        if let scrollView = view as? UIScrollView {
            return scrollView
        }
        // 先在直接子视图里找
        for subview in view.subviews {
            if let scrollView = subview as? UIScrollView {
                return scrollView
            }
        }
        // 再递归深入查找
        for subview in view.subviews {
            if let target = _sj_pageLookupScrollView(subview) {
                return target
            }
        }
        return nil
    }
}

