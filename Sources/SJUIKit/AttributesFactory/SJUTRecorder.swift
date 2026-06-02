//
//  SJUTRecorder.swift
//  AttributesFactory
//
//  Created by 畅三江 on 2019/4/12.
//  Copyright © 2019 SanJiang. All rights reserved.
//
//  从 SJUTRecorder.h/.m 转换为 Swift, 行为与 ObjC 版严格等价。
//

import UIKit
import CoreText

// MARK: - SJUTStroke (实现类)
//
// ObjC 名保持为 `SJUTStroke`。
// 纯数据属性载体, 不做 actor 隔离: 其所遵循的 SJUTStrokeProtocol 协议本身非 MainActor,
// 若该类为 @MainActor 则一致性会跨越主 actor(Swift6 数据竞争报错)。原 ObjC 亦无线程隔离。
@objc(SJUTStroke)
public final class SJUTStroke: NSObject, SJUTStrokeProtocol {
    @objc public var color: UIColor?
    @objc public var width: Float = 0
}

// MARK: - SJUTDecoration (实现类)
//
// 纯数据属性载体, 同 SJUTStroke, 不做 actor 隔离。
@objc(SJUTDecoration)
public final class SJUTDecoration: NSObject, SJUTDecorationProtocol {
    @objc public var color: UIColor?
    @objc public var style: NSUnderlineStyle = []
}

// MARK: - SJUTImageAttachment (实现类)
//
// 纯数据属性载体, 同 SJUTStroke, 不做 actor 隔离。
@objc(SJUTImageAttachment)
public final class SJUTImageAttachment: NSObject, SJUTImageAttachmentProtocol {
    @objc public var image: UIImage?
    @objc public var bounds: CGRect = .zero
    @objc public var alignment: SJUTVerticalAlignment = .default
}

// MARK: - SJUTReplace
@objc(SJUTReplace)
@MainActor
public final class SJUTReplace: NSObject {
    @objc public var fromString: String?
    @objc public var block: ((SJUIKitTextMakerProtocol) -> Void)?
}

// MARK: - SJUTRecorder
//
// 记录一段文本/范围/图片的全部属性。对应 ObjC 中以 @package 暴露的内部状态;
// 由于本模块全部 Swift 文件同属一个 module, 这里用默认(internal)访问即可被
// 同模块的 maker/handler 直接读写, 等价于原 @package。
@objc(SJUTRecorder)
@MainActor
public final class SJUTRecorder: NSObject {
    // MARK: text attributes
    var font: UIFont?
    var textColor: UIColor?
    var backgroundColor: UIColor?
    var kern: NSNumber?            // CGFloat
    var shadow: NSShadow?
    var stroke: SJUTStroke?
    var underLine: SJUTDecoration?
    var strikethrough: SJUTDecoration?
    var baseLineOffset: NSNumber? // CGFloat

    // MARK: paragraph attributes
    var lineSpacing: NSNumber?            // CGFloat
    var paragraphSpacing: NSNumber?       // CGFloat
    var alignment: NSNumber?              // NSTextAlignment
    var firstLineHeadIndent: NSNumber?    // CGFloat
    var headIndent: NSNumber?             // CGFloat
    var tailIndent: NSNumber?             // CGFloat
    var lineBreakMode: NSNumber?          // NSLineBreakMode
    var minimumLineHeight: NSNumber?      // CGFloat
    var maximumLineHeight: NSNumber?      // CGFloat
    var baseWritingDirection: NSNumber?   // NSWritingDirection
    var lineHeightMultiple: NSNumber?     // CGFloat
    var paragraphSpacingBefore: NSNumber? // CGFloat
    var hyphenationFactor: NSNumber?      // float
    var tabStops: [NSTextTab]?
    var defaultTabInterval: NSNumber?     // CGFloat
    var allowsDefaultTighteningForTruncation: NSNumber? // BOOL
    var lineBreakStrategy: NSNumber?      // NSLineBreakStrategy

    // MARK: custom attributes
    var _customAttributes: [NSAttributedString.Key: Any]?

    // MARK: sources
    var string: String?
    var range: NSRange = NSRange(location: 0, length: 0)
    var attachment: SJUTImageAttachment?
    var attrStr: NSMutableAttributedString?

    // MARK: - 类级别静态信息

    /// 文本/段落标准属性 key 集合(用于剔除自定义属性时使用)。
    /// 等价于 ObjC +initialize 中构建的 SJUT_Keys。
    private static let keys: [NSAttributedString.Key] = {
        var m: [NSAttributedString.Key] = [
            .font,
            .foregroundColor,
            .backgroundColor,
            .kern,
            .shadow,
            .strokeColor,
            .strokeWidth,
            .underlineStyle,
            .underlineColor,
            .strikethroughStyle,
            .strikethroughColor,
            .baselineOffset,
            .paragraphStyle,
        ]
        // iOS 11.0+: kCTBaselineOffsetAttributeName (最低 iOS 15, 恒成立)
        m.append(NSAttributedString.Key(kCTBaselineOffsetAttributeName as String))
        return m
    }()

    // MARK: - 自定义属性

    /// 设置或移除一个自定义属性。
    @objc public func setValue(_ value: Any?, forAttributeKey key: String) {
        if _customAttributes == nil {
            _customAttributes = [:]
        }
        // 与 ObjC 字典语义一致: value 为 nil 时移除该 key。
        _customAttributes?[NSAttributedString.Key(key)] = value
    }

    /// 批量设置自定义属性。
    func setValuesForAttributeKeys(with keyedValues: [NSAttributedString.Key: Any]) {
        if keyedValues.isEmpty { return }
        if _customAttributes == nil {
            _customAttributes = [:]
        }
        for (k, v) in keyedValues {
            _customAttributes?[k] = v
        }
    }

    // MARK: - 导出属性字典

    /// 文本属性字典(字体/颜色/描边/下划线/删除线/基线偏移等)。
    @objc public func textAttributes() -> [NSAttributedString.Key: Any] {
        var attrs: [NSAttributedString.Key: Any] = [:]
        attrs[.font] = font
        attrs[.foregroundColor] = textColor
        if let backgroundColor = backgroundColor { attrs[.backgroundColor] = backgroundColor }
        if let kern = kern { attrs[.kern] = kern }
        if let shadow = shadow { attrs[.shadow] = shadow }
        if let stroke = stroke {
            attrs[.strokeColor] = stroke.color
            attrs[.strokeWidth] = NSNumber(value: stroke.width)
        }
        if let underLine = underLine {
            attrs[.underlineStyle] = NSNumber(value: underLine.style.rawValue)
            attrs[.underlineColor] = underLine.color
        }
        if let strikethrough = strikethrough {
            attrs[.strikethroughStyle] = NSNumber(value: strikethrough.style.rawValue)
            attrs[.strikethroughColor] = strikethrough.color
        }
        // 与 ObjC 版一致: iOS 14+ 始终写入 baselineOffset(取 doubleValue, nil 视为 0),
        // 并同步写入 CoreText 的 kCTBaselineOffsetAttributeName。最低 iOS 15 恒成立。
        let offset = baseLineOffset?.doubleValue ?? 0
        let offsetNumber = NSNumber(value: offset)
        attrs[.baselineOffset] = offsetNumber
        attrs[NSAttributedString.Key(kCTBaselineOffsetAttributeName as String)] = offsetNumber
        return attrs
    }

    /// 在给定段落样式基础上叠加记录的段落属性, 返回不可变副本。
    @objc public func paragraphAttributes(for style: NSParagraphStyle?) -> NSParagraphStyle {
        let m: NSMutableParagraphStyle = (style ?? NSParagraphStyle.default).mutableCopy() as! NSMutableParagraphStyle
        if let lineSpacing = lineSpacing { m.lineSpacing = CGFloat(lineSpacing.doubleValue) }
        if let paragraphSpacing = paragraphSpacing { m.paragraphSpacing = CGFloat(paragraphSpacing.doubleValue) }
        if let alignment = alignment, let a = NSTextAlignment(rawValue: alignment.intValue) { m.alignment = a }
        if let firstLineHeadIndent = firstLineHeadIndent { m.firstLineHeadIndent = CGFloat(firstLineHeadIndent.doubleValue) }
        if let headIndent = headIndent { m.headIndent = CGFloat(headIndent.doubleValue) }
        if let tailIndent = tailIndent { m.tailIndent = CGFloat(tailIndent.doubleValue) }
        if let lineBreakMode = lineBreakMode, let b = NSLineBreakMode(rawValue: lineBreakMode.intValue) { m.lineBreakMode = b }
        if let minimumLineHeight = minimumLineHeight { m.minimumLineHeight = CGFloat(minimumLineHeight.doubleValue) }
        if let maximumLineHeight = maximumLineHeight { m.maximumLineHeight = CGFloat(maximumLineHeight.doubleValue) }
        if let baseWritingDirection = baseWritingDirection, let d = NSWritingDirection(rawValue: baseWritingDirection.intValue) { m.baseWritingDirection = d }
        if let lineHeightMultiple = lineHeightMultiple { m.lineHeightMultiple = CGFloat(lineHeightMultiple.doubleValue) }
        if let paragraphSpacingBefore = paragraphSpacingBefore { m.paragraphSpacingBefore = CGFloat(paragraphSpacingBefore.doubleValue) }
        if let hyphenationFactor = hyphenationFactor { m.hyphenationFactor = hyphenationFactor.floatValue }
        if let tabStops = tabStops { m.tabStops = tabStops }
        if let defaultTabInterval = defaultTabInterval { m.defaultTabInterval = CGFloat(defaultTabInterval.doubleValue) }
        // iOS 9.0+ (最低 iOS 15, 恒成立)
        if let allowsDefaultTighteningForTruncation = allowsDefaultTighteningForTruncation {
            m.allowsDefaultTighteningForTruncation = allowsDefaultTighteningForTruncation.boolValue
        }
        if let lineBreakStrategy = lineBreakStrategy {
            m.lineBreakStrategy = NSParagraphStyle.LineBreakStrategy(rawValue: UInt(lineBreakStrategy.intValue))
        }
        return m.copy() as! NSParagraphStyle
    }

    /// 自定义属性字典(副本)。
    @objc public func customAttributes() -> [NSAttributedString.Key: Any] {
        return _customAttributes ?? [:]
    }

    // MARK: - 合并公共记录器

    /// 以 `recorder` 中的值填补当前记录器缺失(nil)的字段。
    /// 等价于 ObjC -setValuesForCommonRecorder:。
    func setValuesForCommonRecorder(_ recorder: SJUTRecorder) {
        // 注意: ObjC 版顺序中 _customAttributes 被合并了两次(开头与结尾),
        // 因二者均为 `if 当前为 nil 则取对方`, 重复执行无副作用, 此处保持一次即可等价。
        if _customAttributes == nil { _customAttributes = recorder._customAttributes }

        // text attributes
        if font == nil { font = recorder.font }
        if textColor == nil { textColor = recorder.textColor }
        if backgroundColor == nil { backgroundColor = recorder.backgroundColor }
        if kern == nil { kern = recorder.kern }
        if shadow == nil { shadow = recorder.shadow }
        if stroke == nil { stroke = recorder.stroke }
        if underLine == nil { underLine = recorder.underLine }
        if strikethrough == nil { strikethrough = recorder.strikethrough }
        if baseLineOffset == nil { baseLineOffset = recorder.baseLineOffset }

        // paragraph attributes
        if lineSpacing == nil { lineSpacing = recorder.lineSpacing }
        if paragraphSpacing == nil { paragraphSpacing = recorder.paragraphSpacing }
        if alignment == nil { alignment = recorder.alignment }
        if firstLineHeadIndent == nil { firstLineHeadIndent = recorder.firstLineHeadIndent }
        if headIndent == nil { headIndent = recorder.headIndent }
        if tailIndent == nil { tailIndent = recorder.tailIndent }
        if lineBreakMode == nil { lineBreakMode = recorder.lineBreakMode }
        if minimumLineHeight == nil { minimumLineHeight = recorder.minimumLineHeight }
        if maximumLineHeight == nil { maximumLineHeight = recorder.maximumLineHeight }
        if baseWritingDirection == nil { baseWritingDirection = recorder.baseWritingDirection }
        if lineHeightMultiple == nil { lineHeightMultiple = recorder.lineHeightMultiple }
        if paragraphSpacingBefore == nil { paragraphSpacingBefore = recorder.paragraphSpacingBefore }
        if hyphenationFactor == nil { hyphenationFactor = recorder.hyphenationFactor }
        if tabStops == nil { tabStops = recorder.tabStops }
        if defaultTabInterval == nil { defaultTabInterval = recorder.defaultTabInterval }
        if allowsDefaultTighteningForTruncation == nil { allowsDefaultTighteningForTruncation = recorder.allowsDefaultTighteningForTruncation }
        if lineBreakStrategy == nil { lineBreakStrategy = recorder.lineBreakStrategy }

        // custom attributes (再次合并, 与 ObjC 一致, 幂等)
        if _customAttributes == nil { _customAttributes = recorder._customAttributes }
    }

    // MARK: - 从已有富文本回填属性

    /// 解析 `attributedString` 的全局有效属性并回填到记录器。
    /// 等价于 ObjC -setValuesForAttributedString:。
    func setValues(for attributedString: NSAttributedString) {
        var attrs = _getGlobalAttributes(for: attributedString)
        if attrs.isEmpty { return }

        // text attributes
        font = attrs[.font] as? UIFont
        textColor = attrs[.foregroundColor] as? UIColor
        backgroundColor = attrs[.backgroundColor] as? UIColor
        kern = attrs[.kern] as? NSNumber
        shadow = attrs[.shadow] as? NSShadow

        let strokeColor = attrs[.strokeColor] as? UIColor
        let strokeWidth = attrs[.strokeWidth] as? NSNumber
        if strokeColor != nil || strokeWidth != nil {
            let s = SJUTStroke()
            s.color = strokeColor
            s.width = strokeWidth?.floatValue ?? 0
            stroke = s
        }

        let underLineColor = attrs[.underlineColor] as? UIColor
        let underLineStyle = attrs[.underlineStyle] as? NSNumber
        if underLineColor != nil || underLineStyle != nil {
            let d = SJUTDecoration()
            d.color = underLineColor
            d.style = NSUnderlineStyle(rawValue: underLineStyle?.intValue ?? 0)
            underLine = d
        }

        let strikethroughColor = attrs[.strikethroughColor] as? UIColor
        let strikethroughStyle = attrs[.strikethroughStyle] as? NSNumber
        if strikethroughColor != nil || strikethroughStyle != nil {
            let d = SJUTDecoration()
            d.color = strikethroughColor
            d.style = NSUnderlineStyle(rawValue: strikethroughStyle?.intValue ?? 0)
            strikethrough = d
        }
        baseLineOffset = attrs[.baselineOffset] as? NSNumber

        // paragraph attributes
        if let paragraphAttributes = attrs[.paragraphStyle] as? NSParagraphStyle {
            // 与 ObjC 宏 SJUT_SET_PARAGRAPH_ATTRIBUTE_NSNumber 一致: 仅当值 != 0 时回填。
            if paragraphAttributes.lineSpacing != 0 { lineSpacing = NSNumber(value: Double(paragraphAttributes.lineSpacing)) }
            if paragraphAttributes.paragraphSpacing != 0 { paragraphSpacing = NSNumber(value: Double(paragraphAttributes.paragraphSpacing)) }
            if paragraphAttributes.alignment.rawValue != 0 { alignment = NSNumber(value: paragraphAttributes.alignment.rawValue) }
            if paragraphAttributes.firstLineHeadIndent != 0 { firstLineHeadIndent = NSNumber(value: Double(paragraphAttributes.firstLineHeadIndent)) }
            if paragraphAttributes.headIndent != 0 { headIndent = NSNumber(value: Double(paragraphAttributes.headIndent)) }
            if paragraphAttributes.tailIndent != 0 { tailIndent = NSNumber(value: Double(paragraphAttributes.tailIndent)) }
            if paragraphAttributes.lineBreakMode.rawValue != 0 { lineBreakMode = NSNumber(value: paragraphAttributes.lineBreakMode.rawValue) }
            if paragraphAttributes.minimumLineHeight != 0 { minimumLineHeight = NSNumber(value: Double(paragraphAttributes.minimumLineHeight)) }
            if paragraphAttributes.maximumLineHeight != 0 { maximumLineHeight = NSNumber(value: Double(paragraphAttributes.maximumLineHeight)) }
            if paragraphAttributes.baseWritingDirection.rawValue != 0 { baseWritingDirection = NSNumber(value: paragraphAttributes.baseWritingDirection.rawValue) }
            if paragraphAttributes.lineHeightMultiple != 0 { lineHeightMultiple = NSNumber(value: Double(paragraphAttributes.lineHeightMultiple)) }
            if paragraphAttributes.paragraphSpacingBefore != 0 { paragraphSpacingBefore = NSNumber(value: Double(paragraphAttributes.paragraphSpacingBefore)) }
            if paragraphAttributes.hyphenationFactor != 0 { hyphenationFactor = NSNumber(value: paragraphAttributes.hyphenationFactor) }
            tabStops = paragraphAttributes.tabStops
            if paragraphAttributes.defaultTabInterval != 0 { defaultTabInterval = NSNumber(value: Double(paragraphAttributes.defaultTabInterval)) }
            // iOS 9.0+ (最低 iOS 15, 恒成立)
            if paragraphAttributes.allowsDefaultTighteningForTruncation { allowsDefaultTighteningForTruncation = NSNumber(value: true) }
            if paragraphAttributes.lineBreakStrategy.rawValue != 0 { lineBreakStrategy = NSNumber(value: paragraphAttributes.lineBreakStrategy.rawValue) }
        }

        // custom attributes: 移除标准 key 后剩余作为自定义属性。
        for k in SJUTRecorder.keys {
            attrs.removeValue(forKey: k)
        }
        setValuesForAttributeKeys(with: attrs)
    }

    /// 求整段文本的全局公共属性(在整段范围内都相同的属性)。
    /// 等价于 ObjC -_getGlobalAttributesForAttributedString:。
    private func _getGlobalAttributes(for attributedString: NSAttributedString) -> [NSAttributedString.Key: Any] {
        let textRange = SJUTGetTextRange(attributedString)
        if textRange.length == 0 { return [:] }
        var longestEffectiveRange = NSRange(location: 0, length: 0)
        var attrs = attributedString.attributes(at: 0, longestEffectiveRange: &longestEffectiveRange, in: textRange)
        if SJUTRangeContains(longestEffectiveRange, textRange) {
            return attrs
        }

        while !attrs.isEmpty && NSMaxRange(longestEffectiveRange) != NSMaxRange(textRange) {
            let next = attributedString.attributes(at: NSMaxRange(longestEffectiveRange), effectiveRange: &longestEffectiveRange)
            var tmp = attrs
            for (key, obj) in attrs {
                // 与 ObjC `![obj isEqual:next[key]]` 等价。
                let other = next[key]
                let equal = (other as? NSObject)?.isEqual(obj as? NSObject) ?? false
                if !equal {
                    tmp.removeValue(forKey: key)
                }
            }
            attrs = tmp
        }
        return attrs
    }
}

