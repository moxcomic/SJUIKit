//
//  SJAttributesRecorder.swift
//  SJAttributesFactory
//
//  Created by 畅三江 on 2018/1/27.
//  Copyright © 2018年 畅三江. All rights reserved.
//
//  从 Deprecated/SJAttributesRecorder.h/.m 转换为 Swift, 行为与 ObjC 版严格等价。
//
//  - deprecated (use `NSAttributedString+SJMake.swift`).
//  - 已弃用, 未来可能会删除
//

import UIKit

// MARK: - SJStrokeAttribute
//
// 纯数据记录类型(描边值 + 颜色)。原 ObjC 无线程隔离, 这里同样不做 actor 隔离,
// 以便其 NSMutableCopying 一致性不跨越 MainActor(消除 Swift6 数据竞争报错),
// 同时保持 @objc 选择器与 copy 语义不变。
@objc(SJStrokeAttribute)
public final class SJStrokeAttribute: NSObject, NSMutableCopying {
    @objc public var value: Double = 0
    @objc public var color: UIColor

    @objc public static func stroke(withValue value: Double, color: UIColor) -> SJStrokeAttribute {
        return SJStrokeAttribute(value: value, color: color)
    }

    @objc public init(value: Double, color: UIColor) {
        self.value = value
        self.color = color
        super.init()
    }

    public func mutableCopy(with zone: NSZone? = nil) -> Any {
        return SJStrokeAttribute(value: value, color: color)
    }
}

// MARK: - SJUnderlineAttribute
//
// 纯数据记录类型(下划线/删除线样式 + 颜色)。同 SJStrokeAttribute, 不做 actor 隔离。
@objc(SJUnderlineAttribute)
public final class SJUnderlineAttribute: NSObject, NSMutableCopying {
    @objc public var value: NSUnderlineStyle = []
    @objc public var color: UIColor

    @objc public static func underLine(withStyle value: NSUnderlineStyle, color: UIColor) -> SJUnderlineAttribute {
        return SJUnderlineAttribute(style: value, color: color)
    }

    @objc public init(style value: NSUnderlineStyle, color: UIColor) {
        self.value = value
        self.color = color
        super.init()
    }

    public func mutableCopy(with zone: NSZone? = nil) -> Any {
        return SJUnderlineAttribute(style: value, color: color)
    }
}

// MARK: - SJAttributesRecorder
//
// 富文本属性记录器(纯数据状态机)。原 ObjC 无线程隔离, 这里同样不做 actor 隔离,
// 以便其 NSMutableCopying 一致性不跨越 MainActor(消除 Swift6 数据竞争报错),
// 同时保持 @objc 选择器与 copy 语义不变。其上的 propertyDidChangeExeBlock 回调
// 仍由主线程驱动的 worker 设置与触发, 调用语义不变。
@objc(SJAttributesRecorder)
public final class SJAttributesRecorder: NSObject, NSMutableCopying {
    @objc public var range: NSRange = NSRange(location: 0, length: 0) {
        didSet { if !NSEqualRanges(range, oldValue) { notifyChanged() } }
    }
    @objc public var font: UIFont? {
        didSet { if font !== oldValue { notifyChanged() } }
    }
    @objc public var textColor: UIColor? {
        didSet { if textColor !== oldValue { notifyChanged() } }
    }
    @objc public var expansion: Double = 0 {
        didSet { if expansion != oldValue { notifyChanged() } }
    }
    @objc public var shadow: NSShadow? {
        didSet { if shadow !== oldValue { notifyChanged() } }
    }
    @objc public var backgroundColor: UIColor? {
        didSet { if backgroundColor !== oldValue { notifyChanged() } }
    }
    @objc public var underLine: SJUnderlineAttribute? {
        didSet { if underLine !== oldValue { notifyChanged() } }
    }
    @objc public var strikethrough: SJUnderlineAttribute? {
        didSet { if strikethrough !== oldValue { notifyChanged() } }
    }
    @objc public var stroke: SJStrokeAttribute? {
        didSet { if stroke !== oldValue { notifyChanged() } }
    }
    @objc public var obliqueness: Double = 0 {
        didSet { if obliqueness != oldValue { notifyChanged() } }
    }
    @objc public var letterSpacing: Double = 0 {
        didSet { if letterSpacing != oldValue { notifyChanged() } }
    }
    @objc public var offset: Double = 0 {
        didSet { if offset != oldValue { notifyChanged() } }
    }
    @objc public var link: Bool = false {
        didSet { if link != oldValue { notifyChanged() } }
    }

    private var _paragraphStyleM: NSMutableParagraphStyle?
    /// 段落样式(可变)。首次访问时以默认段落样式初始化。
    @objc public var paragraphStyleM: NSMutableParagraphStyle {
        get {
            if let p = _paragraphStyleM { return p }
            let p = NSParagraphStyle.default.mutableCopy() as! NSMutableParagraphStyle
            _paragraphStyleM = p
            return p
        }
        set {
            var v: NSMutableParagraphStyle = newValue
            // 与 ObjC `isMemberOfClass:[NSParagraphStyle class]` 等价: 不可变实例则复制为可变。
            if type(of: newValue as NSParagraphStyle) == NSParagraphStyle.self {
                v = newValue.mutableCopy() as! NSMutableParagraphStyle
            }
            if v !== _paragraphStyleM {
                _paragraphStyleM = v
                notifyChanged()
            }
        }
    }

    @objc public var lineSpacing: Double {
        get { Double(paragraphStyleM.lineSpacing) }
        set {
            if Double(paragraphStyleM.lineSpacing) == newValue { return }
            paragraphStyleM.lineSpacing = CGFloat(newValue)
            notifyChanged()
        }
    }
    @objc public var paragraphSpacing: Double {
        get { Double(paragraphStyleM.paragraphSpacing) }
        set {
            if Double(paragraphStyleM.paragraphSpacing) == newValue { return }
            paragraphStyleM.paragraphSpacing = CGFloat(newValue)
            notifyChanged()
        }
    }
    @objc public var paragraphSpacingBefore: Double {
        get { Double(paragraphStyleM.paragraphSpacingBefore) }
        set {
            if Double(paragraphStyleM.paragraphSpacingBefore) == newValue { return }
            paragraphStyleM.paragraphSpacingBefore = CGFloat(newValue)
            notifyChanged()
        }
    }
    @objc public var firstLineHeadIndent: Double {
        get { Double(paragraphStyleM.firstLineHeadIndent) }
        set {
            if Double(paragraphStyleM.firstLineHeadIndent) == newValue { return }
            paragraphStyleM.firstLineHeadIndent = CGFloat(newValue)
            notifyChanged()
        }
    }
    @objc public var headIndent: Double {
        get { Double(paragraphStyleM.headIndent) }
        set {
            if Double(paragraphStyleM.headIndent) == newValue { return }
            paragraphStyleM.headIndent = CGFloat(newValue)
            notifyChanged()
        }
    }
    @objc public var tailIndent: Double {
        get { Double(paragraphStyleM.tailIndent) }
        set {
            if Double(paragraphStyleM.tailIndent) == newValue { return }
            paragraphStyleM.tailIndent = CGFloat(newValue)
            notifyChanged()
        }
    }

    /// 对齐方式。ObjC 中以 NSNumber 暴露(可空), 并同步写入段落样式。
    private var _alignment: NSNumber?
    @objc public var alignment: NSNumber? {
        get { _alignment }
        set {
            _alignment = newValue
            let a = NSTextAlignment(rawValue: newValue?.intValue ?? 0) ?? .left
            if paragraphStyleM.alignment == a { return }
            paragraphStyleM.alignment = a
            notifyChanged()
        }
    }

    @objc public var lineBreakMode: NSLineBreakMode {
        get { paragraphStyleM.lineBreakMode }
        set {
            if paragraphStyleM.lineBreakMode == newValue { return }
            paragraphStyleM.lineBreakMode = newValue
            notifyChanged()
        }
    }

    @objc public var propertyDidChangeExeBlock: ((SJAttributesRecorder) -> Void)?

    private func notifyChanged() {
        propertyDidChangeExeBlock?(self)
    }

    @objc public override init() {
        super.init()
    }

    public func mutableCopy(with zone: NSZone? = nil) -> Any {
        let obj = SJAttributesRecorder()
        obj.range = range
        obj.font = font
        obj.textColor = textColor
        obj.expansion = expansion
        obj.shadow = shadow
        obj.backgroundColor = backgroundColor
        obj.underLine = underLine
        obj.strikethrough = strikethrough
        obj.stroke = stroke
        obj.obliqueness = obliqueness
        obj.letterSpacing = letterSpacing
        obj.offset = offset
        obj.link = link
        obj.paragraphStyleM = _paragraphStyleM ?? (NSParagraphStyle.default.mutableCopy() as! NSMutableParagraphStyle)
        return obj
    }
}

