//
//  SJCornerMask.swift
//  SJUIKit (Swift)
//
//  Created by 畅三江 on 2018/7/17.
//  Swift 迁移: 行为与原 Objective-C 版本严格等价。
//
//  说明:
//  - 原文件为一组 C 全局函数 (SJCornerMaskSetRectCorner / SJCornerMaskSetRound),
//    通过 __attribute__((overloadable)) 提供重载。Swift 无法向 ObjC 暴露同名全局
//    C 函数, 这里以 Swift 全局函数 + 重载保留完全一致的同模块调用签名
//    (AsyncLoad 等同模块调用方按原样 `SJCornerMaskSetRectCorner(self, ...)` 直接调用)。
//  - 这些函数操作 UIView/CALayer, 标注 @MainActor 以满足 Swift6 严格并发。
//  - 依赖同模块 ObserverHelper 的全局函数 sjkvo_observe(_:_:_:) (KVO 自动移除)。

import UIKit
import ObjectiveC

// MARK: - UIView 关联对象: 边框图层

// 仅用作关联对象的唯一 key (取地址用), 不会被写入。
// nonisolated(unsafe): 地址稳定且唯一, 无实际数据竞争。
private nonisolated(unsafe) var kSJBorderLayerKey: UInt8 = 0

@MainActor
extension UIView {
    /// 圆角/圆形遮罩对应的边框图层 (与原 ObjC 分类 sj_borderLayer 等价)。
    /// 使用关联对象存储, OBJC_ASSOCIATION_RETAIN_NONATOMIC。
    fileprivate var sj_borderLayer: CAShapeLayer? {
        get { objc_getAssociatedObject(self, &kSJBorderLayerKey) as? CAShapeLayer }
        set { objc_setAssociatedObject(self, &kSJBorderLayerKey, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC) }
    }
}

// MARK: - rect corner & border

/// 设置矩形圆角与边框。
/// 行为对应原 ObjC: 仅当 view.layer.mask == nil 且 corners != 0 且 radius != 0 时
/// 才创建遮罩与 KVO 观察; 末尾无条件刷新已有 border 的描边颜色与线宽。
@MainActor
public func SJCornerMaskSetRectCorner(_ view: UIView?,
                                      _ corners: UIRectCorner,
                                      _ radius: CGFloat,
                                      _ borderWidth: CGFloat,
                                      _ borderColor: UIColor?) {
    guard let view = view else { return }

    if view.layer.mask == nil && corners != [] && radius != 0 {
        let mask = CAShapeLayer()
        view.layer.mask = mask

        if borderWidth != 0, let borderColor = borderColor {
            let border = CAShapeLayer()
            border.strokeColor = borderColor.cgColor
            border.lineWidth = borderWidth
            border.fillColor = UIColor.clear.cgColor
            view.sj_borderLayer = border
            view.layer.addSublayer(border)
        }

        // 与原实现一致: handler 捕获本次创建的 mask, 通过 target.sj_borderLayer 读取边框图层。
        let handler: SJKVOObservedChangeHandler = { target, _ in
            // target 即被观察的 view
            guard let target = target as? UIView else { return }
            let border = target.sj_borderLayer
            let bounds = target.bounds
            if !bounds.size.equalTo(.zero) {
                mask.frame = bounds
                let path = UIBezierPath(roundedRect: bounds,
                                        byRoundingCorners: corners,
                                        cornerRadii: CGSize(width: radius, height: radius))
                mask.path = path.cgPath

                if let border = border {
                    border.frame = bounds
                    border.path = mask.path
                }
            }
        }

        sjkvo_observe(view, "frame", handler)
        sjkvo_observe(view, "bounds", handler)
    }

    // 末尾: 无条件刷新边框图层 (border 为 nil 时等价于 ObjC 向 nil 发消息, 即空操作)。
    let border = view.sj_borderLayer
    border?.strokeColor = borderColor?.cgColor
    border?.lineWidth = borderWidth
}

/// rect corner (无边框重载)
@MainActor
public func SJCornerMaskSetRectCorner(_ view: UIView?,
                                      _ corners: UIRectCorner,
                                      _ radius: CGFloat) {
    SJCornerMaskSetRectCorner(view, corners, radius, 0, nil)
}

// MARK: - round & border

/// 设置圆形遮罩与边框。
/// 行为对应原 ObjC: 仅当 view.layer.mask == nil 时创建遮罩与 KVO 观察;
/// 圆形半径与圆心均按 bounds.size.width 计算 (与原实现完全一致)。
@MainActor
public func SJCornerMaskSetRound(_ view: UIView?,
                                 _ borderWidth: CGFloat,
                                 _ borderColor: UIColor?) {
    guard let view = view else { return }

    if view.layer.mask == nil {
        let mask = CAShapeLayer()
        view.layer.mask = mask

        // 注意: 原实现在此分支内用局部变量 border 捕获 (而非通过关联对象读取)。
        var border: CAShapeLayer? = nil
        if borderWidth != 0, let borderColor = borderColor {
            let b = CAShapeLayer()
            b.strokeColor = borderColor.cgColor
            b.lineWidth = borderWidth
            b.fillColor = UIColor.clear.cgColor
            view.sj_borderLayer = b
            view.layer.addSublayer(b)
            border = b
        }

        let handler: SJKVOObservedChangeHandler = { target, _ in
            guard let target = target as? UIView else { return }
            let bounds = target.bounds
            if !bounds.size.equalTo(.zero) {
                mask.frame = bounds
                // 与原实现一致: 圆心 (width*0.5, width*0.5)、半径 width*0.5。
                let path = UIBezierPath(arcCenter: CGPoint(x: bounds.size.width * 0.5,
                                                           y: bounds.size.width * 0.5),
                                        radius: bounds.size.width * 0.5,
                                        startAngle: 0,
                                        endAngle: .pi * 2,
                                        clockwise: true)
                mask.path = path.cgPath

                if let border = border {
                    border.frame = bounds
                    border.path = mask.path
                }
            }
        }

        sjkvo_observe(view, "frame", handler)
        sjkvo_observe(view, "bounds", handler)
    }

    // 末尾: 无条件刷新边框图层 (border 为 nil 时等价于 ObjC 向 nil 发消息, 即空操作)。
    let border = view.sj_borderLayer
    border?.strokeColor = borderColor?.cgColor
    border?.lineWidth = borderWidth
}

/// round (无边框重载)
@MainActor
public func SJCornerMaskSetRound(_ view: UIView?) {
    SJCornerMaskSetRound(view, 0, nil)
}

