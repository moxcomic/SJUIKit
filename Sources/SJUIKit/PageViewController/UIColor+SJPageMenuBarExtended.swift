//
//  UIColor+SJPageMenuBarExtended.swift
//  SJUIKit
//
//  Created by BlueDancer on 2021/5/8.
//
//  由 ObjC 版 UIColor+SJPageMenuBarExtended.h/.m 转换而来 (Swift 6.3, 同属 module SJUIKit)
//

import UIKit

extension UIColor {
    /// 当前颜色按进度过渡到目标颜色 (RGBA 线性插值)
    @objc(sj_transitionToColor:progress:)
    public func sj_transition(to color: UIColor, progress: CGFloat) -> UIColor {
        if self.isEqual(color) {
            return self
        }

        var curRed: CGFloat = 0, curGreen: CGFloat = 0, curBlue: CGFloat = 0, curAlpha: CGFloat = 0
        var toRed: CGFloat = 0, toGreen: CGFloat = 0, toBlue: CGFloat = 0, toAlpha: CGFloat = 0
        getRed(&curRed, green: &curGreen, blue: &curBlue, alpha: &curAlpha)
        color.getRed(&toRed, green: &toGreen, blue: &toBlue, alpha: &toAlpha)

        return UIColor(red: curRed + (toRed - curRed) * progress,
                       green: curGreen + (toGreen - curGreen) * progress,
                       blue: curBlue + (toBlue - curBlue) * progress,
                       alpha: curAlpha + (toAlpha - curAlpha) * progress)
    }
}

