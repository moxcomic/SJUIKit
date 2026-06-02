//
//  UIScrollView+SJPageViewControllerExtended.swift
//  Pods
//
//  Created by BlueDancer on 2020/2/5.
//
//  由 ObjC 版 UIScrollView+SJPageViewControllerExtended.h/.m 转换而来
//  (Swift 6.3, 同属 module SJUIKit)
//

import UIKit
import ObjectiveC.runtime

// MARK: - UIView 锁标记扩展

// 仅取地址作为关联对象的唯一 key, 不读写其值; Swift6 严格并发下用 nonisolated(unsafe) 解除全局可变状态约束.
nonisolated(unsafe) private var kSJPageLockedKey: UInt8 = 0

extension UIView {
    /// 加锁: 标记该视图正在被内部代码修改 frame, 避免 KVO 回调递归处理
    @objc(sj_lock)
    public func sj_lock() {
        objc_setAssociatedObject(self, &kSJPageLockedKey, true, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    }

    /// 解锁
    @objc(sj_unlock)
    public func sj_unlock() {
        objc_setAssociatedObject(self, &kSJPageLockedKey, false, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    }

    /// 是否处于加锁状态
    @objc(sj_locked)
    public func sj_locked() -> Bool {
        (objc_getAssociatedObject(self, &kSJPageLockedKey) as? Bool) ?? false
    }
}

// MARK: - UIScrollView 响应链查找扩展

extension UIScrollView {
    /// 沿响应链向上查找指定类型的 responder
    @objc(sj_page_lookupResponderForClass:)
    public func sj_page_lookupResponder(for cls: AnyClass) -> UIResponder? {
        var cur: UIResponder? = self
        while let c = cur, !c.isKind(of: cls) {
            cur = c.next
        }
        return cur
    }
}

