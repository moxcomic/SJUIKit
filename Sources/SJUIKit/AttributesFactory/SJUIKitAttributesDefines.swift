//
//  SJUIKitAttributesDefines.swift
//  AttributesFactory
//
//  Created by 畅三江 on 2019/4/12.
//  Copyright © 2019 SanJiang. All rights reserved.
//
//  从 SJUIKitAttributesDefines.h 转换为 Swift。
//  这里定义了富文本构建器对外暴露的全部协议与块类型, 选择器与 ObjC 版保持一致,
//  以便仍是 ObjC 的消费方继续使用链式 block 调用。
//

import UIKit

// MARK: - 块类型别名 (与 ObjC typedef 一一对应)
//
// 说明: 这些链式 block 在 ObjC 中表现为返回 id<SJUTAttributesProtocol> 的 block。
// 在 Swift 中用 @convention(block) 闭包别名表示, 经 @objc 暴露后 ObjC 端看到的就是
// 原来的 block 属性, 调用方式不变(例如 make.append(@"x").font(...).textColor(...))。

public typealias SJUTFontAttribute = @convention(block) (UIFont) -> SJUTAttributesProtocol
public typealias SJUTColorAttribute = @convention(block) (UIColor) -> SJUTAttributesProtocol
public typealias SJUTKernAttribute = @convention(block) (CGFloat) -> SJUTAttributesProtocol
public typealias SJUTShadowAttribute = @convention(block) (@convention(block) (NSShadow) -> Void) -> SJUTAttributesProtocol
public typealias SJUTStrokeAttribute = @convention(block) (@convention(block) (SJUTStrokeProtocol) -> Void) -> SJUTAttributesProtocol
public typealias SJUTDecorationAttribute = @convention(block) (@convention(block) (SJUTDecorationProtocol) -> Void) -> SJUTAttributesProtocol
public typealias SJUTBaseLineOffsetAttribute = @convention(block) (CGFloat) -> SJUTAttributesProtocol

public typealias SJUTLineSpacingAttribute = @convention(block) (CGFloat) -> SJUTAttributesProtocol
public typealias SJUTParagraphSpacingAttribute = @convention(block) (CGFloat) -> SJUTAttributesProtocol
public typealias SJUTAlignmentAttribute = @convention(block) (NSTextAlignment) -> SJUTAttributesProtocol
public typealias SJUTFirstLineHeadIndentAttribute = @convention(block) (CGFloat) -> SJUTAttributesProtocol
public typealias SJUTHeadIndentAttribute = @convention(block) (CGFloat) -> SJUTAttributesProtocol
public typealias SJUTTailIndentAttribute = @convention(block) (CGFloat) -> SJUTAttributesProtocol
public typealias SJUTLineBreakModeAttribute = @convention(block) (NSLineBreakMode) -> SJUTAttributesProtocol
public typealias SJUTMinimumLineHeightAttribute = @convention(block) (CGFloat) -> SJUTAttributesProtocol
public typealias SJUTMaximumLineHeightAttribute = @convention(block) (CGFloat) -> SJUTAttributesProtocol
public typealias SJUTBaseWritingDirectionAttribute = @convention(block) (NSWritingDirection) -> SJUTAttributesProtocol
public typealias SJUTLineHeightMultipleAttribute = @convention(block) (CGFloat) -> SJUTAttributesProtocol
public typealias SJUTParagraphSpacingBeforeAttribute = @convention(block) (CGFloat) -> SJUTAttributesProtocol
public typealias SJUTHyphenationFactorAttribute = @convention(block) (Float) -> SJUTAttributesProtocol
public typealias SJUTTabStopsAttribute = @convention(block) ([NSTextTab]) -> SJUTAttributesProtocol
public typealias SJUTDefaultTabIntervalAttribute = @convention(block) (CGFloat) -> SJUTAttributesProtocol
public typealias SJUTAllowsDefaultTighteningForTruncationAttribute = @convention(block) (Bool) -> SJUTAttributesProtocol
public typealias SJUTLineBreakStrategyAttribute = @convention(block) (NSParagraphStyle.LineBreakStrategy) -> SJUTAttributesProtocol

public typealias SJUTSetAttribute = @convention(block) (Any?, String) -> SJUTAttributesProtocol

public typealias SJUTAppendImageHandler = @convention(block) (SJUTImageAttachmentProtocol) -> Void

// MARK: - SJUTAttributesProtocol
//
// 富文本属性设置协议。ObjC 名保持为 `SJUTAttributesProtocol`。
@objc(SJUTAttributesProtocol)
@MainActor
public protocol SJUTAttributesProtocol: NSObjectProtocol {
    // text attributes
    @objc var font: SJUTFontAttribute { get }
    @objc var textColor: SJUTColorAttribute { get }
    @objc var backgroundColor: SJUTColorAttribute { get }
    @objc var kern: SJUTKernAttribute { get }
    @objc var shadow: SJUTShadowAttribute { get }
    @objc var stroke: SJUTStrokeAttribute { get }
    @objc var underLine: SJUTDecorationAttribute { get }
    @objc var strikethrough: SJUTDecorationAttribute { get }
    @objc var baseLineOffset: SJUTBaseLineOffsetAttribute { get }

    // paragraph attributes
    @objc var lineSpacing: SJUTLineSpacingAttribute { get }
    @objc var paragraphSpacing: SJUTParagraphSpacingAttribute { get }
    @objc var alignment: SJUTAlignmentAttribute { get }
    @objc var firstLineHeadIndent: SJUTFirstLineHeadIndentAttribute { get }
    @objc var headIndent: SJUTHeadIndentAttribute { get }
    @objc var tailIndent: SJUTTailIndentAttribute { get }
    @objc var lineBreakMode: SJUTLineBreakModeAttribute { get }
    @objc var minimumLineHeight: SJUTMinimumLineHeightAttribute { get }
    @objc var maximumLineHeight: SJUTMaximumLineHeightAttribute { get }
    @objc var baseWritingDirection: SJUTBaseWritingDirectionAttribute { get }
    @objc var lineHeightMultiple: SJUTLineHeightMultipleAttribute { get }
    @objc var paragraphSpacingBefore: SJUTParagraphSpacingBeforeAttribute { get }
    @objc var hyphenationFactor: SJUTHyphenationFactorAttribute { get }
    @objc var tabStops: SJUTTabStopsAttribute { get }
    @objc var defaultTabInterval: SJUTDefaultTabIntervalAttribute { get }
    @objc var allowsDefaultTighteningForTruncation: SJUTAllowsDefaultTighteningForTruncationAttribute { get }
    @objc var lineBreakStrategy: SJUTLineBreakStrategyAttribute { get }

    // custom attributes
    /// 添加或删除自定义的 attribute。
    @objc var set: SJUTSetAttribute { get }
}

// MARK: - SJUIKitTextMakerProtocol
//
// 顶层文本构建器协议(继承自属性协议)。ObjC 名保持为 `SJUIKitTextMakerProtocol`。
@objc(SJUIKitTextMakerProtocol)
@MainActor
public protocol SJUIKitTextMakerProtocol: SJUTAttributesProtocol {
    /// 追加一段字符串。
    @objc var append: @convention(block) (String) -> SJUTAttributesProtocol { get }
    /// 追加一个图片附件。
    @objc var appendImage: @convention(block) (SJUTAppendImageHandler) -> SJUTAttributesProtocol { get }
    /// 追加一段已有的富文本。
    @objc var appendText: @convention(block) (NSAttributedString) -> SJUTAttributesProtocol { get }
    /// 更新指定范围的属性。
    @objc var update: @convention(block) (NSRange) -> SJUTAttributesProtocol { get }
    /// 使用正则处理文本。
    @objc var regex: @convention(block) (String) -> SJUTRegexHandlerProtocol { get }
    /// 编辑指定范围的子文本。
    @objc var range: @convention(block) (NSRange) -> SJUTRangeHandlerProtocol { get }
}

// MARK: - SJUTRangeHandlerProtocol
@objc(SJUTRangeHandlerProtocol)
@MainActor
public protocol SJUTRangeHandlerProtocol: NSObjectProtocol {
    @objc var update: @convention(block) (@escaping @convention(block) (SJUTAttributesProtocol) -> Void) -> Void { get }
    @objc var replaceWithText: @convention(block) (@escaping @convention(block) (SJUIKitTextMakerProtocol) -> Void) -> Void { get }
    @objc var replaceWithString: @convention(block) (String) -> SJUTAttributesProtocol { get }
}

// MARK: - SJUTRegexHandlerProtocol
@objc(SJUTRegexHandlerProtocol)
@MainActor
public protocol SJUTRegexHandlerProtocol: SJUTRangeHandlerProtocol {
    @objc var handler: @convention(block) (@escaping @convention(block) (NSMutableAttributedString, NSTextCheckingResult) -> Void) -> Void { get }
    @objc var regularExpressionOptions: @convention(block) (NSRegularExpression.Options) -> SJUTRegexHandlerProtocol { get }
    @objc var matchingOptions: @convention(block) (NSRegularExpression.MatchingOptions) -> SJUTRegexHandlerProtocol { get }
}

// MARK: - SJUTStroke / SJUTDecoration / SJUTImageAttachment 协议
//
// 注意: ObjC 中协议与实现类同名(@protocol SJUTStroke / @interface SJUTStroke)。
// Swift 不允许协议与类同名, 故协议加后缀 `Protocol`, 但通过 @objc(原名) 让 ObjC 端
// 仍看到原始名 `SJUTStroke` / `SJUTDecoration` / `SJUTImageAttachment`。
@objc(SJUTStroke)
public protocol SJUTStrokeProtocol: NSObjectProtocol {
    @objc var color: UIColor? { get set }
    @objc var width: Float { get set }
}

@objc(SJUTDecoration)
public protocol SJUTDecorationProtocol: NSObjectProtocol {
    @objc var color: UIColor? { get set }
    @objc var style: NSUnderlineStyle { get set }
}

/// 图片附件的垂直对齐方式。ObjC 名保持为 `SJUTVerticalAlignment`。
@objc(SJUTVerticalAlignment)
public enum SJUTVerticalAlignment: UInt, Sendable {
    case `default` = 0
    case center = 1
}

@objc(SJUTImageAttachment)
public protocol SJUTImageAttachmentProtocol: NSObjectProtocol {
    @objc var image: UIImage? { get set }
    /// Text 为统一字体时生效。
    @objc var alignment: SJUTVerticalAlignment { get set }
    @objc var bounds: CGRect { get set }
}

