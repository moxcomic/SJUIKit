//
//  NSAttributedString+SJMake.swift
//  AttributesFactory
//
//  Created by 畅三江 on 2019/4/12.
//  Copyright © 2019 SanJiang. All rights reserved.
//
//  Project: https://github.com/changsanjiang/SJAttributesFactory
//  Email:  changsanjiang@gmail.com
//
//  从 NSAttributedString+SJMake.h/.m 转换为 Swift, 行为与 ObjC 版严格等价。
//

import UIKit

extension NSAttributedString {
    /// 使用链式构建器创建富文本。
    ///
    ///     let text = NSAttributedString.sj_UIKitText { make in
    ///         make.append("String 1").font(.boldSystemFont(ofSize: 14))
    ///     }
    @MainActor
    @objc(sj_UIKitText:)
    public static func sj_UIKitText(_ block: (SJUIKitTextMakerProtocol) -> Void) -> Self {
        let maker = SJUIKitTextMaker()
        block(maker)
        // install() 返回 NSMutableAttributedString; 通过 self(原 ObjC instancetype 语义)桥接。
        return self.init(attributedString: maker.install())
    }

    @objc(sj_textSize)
    public func sj_textSize() -> CGSize {
        return sj_textSize(forPreferredMaxLayoutWidth: .greatestFiniteMagnitude)
    }

    @objc(sj_textSizeForRange:)
    public func sj_textSize(forRange range: NSRange) -> CGSize {
        if range.length < 1 || range.length > self.length {
            return .zero
        }
        return NSAttributedString._sj_textSize(self.attributedSubstring(from: range), .greatestFiniteMagnitude, .greatestFiniteMagnitude)
    }

    @objc(sj_textSizeForPreferredMaxLayoutWidth:)
    public func sj_textSize(forPreferredMaxLayoutWidth width: CGFloat) -> CGSize {
        return NSAttributedString._sj_textSize(self, width, .greatestFiniteMagnitude)
    }

    @objc(sj_textSizeForPreferredMaxLayoutHeight:)
    public func sj_textSize(forPreferredMaxLayoutHeight height: CGFloat) -> CGSize {
        return NSAttributedString._sj_textSize(self, .greatestFiniteMagnitude, height)
    }

    /// 计算给定约束尺寸下富文本的渲染尺寸(向上取整), 等价于 ObjC 内部静态函数 sj_textSize。
    private static func _sj_textSize(_ attrStr: NSAttributedString, _ width: CGFloat, _ height: CGFloat) -> CGSize {
        if attrStr.length < 1 {
            return .zero
        }
        var bounds = attrStr.boundingRect(
            with: CGSize(width: width, height: height),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            context: nil
        )
        bounds.size.width = ceil(bounds.size.width)
        bounds.size.height = ceil(bounds.size.height)
        return bounds.size
    }
}

