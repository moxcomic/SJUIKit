//
//  SJUIKitTextMaker.swift
//  AttributesFactory
//
//  Created by 畅三江 on 2019/4/12.
//  Copyright © 2019 SanJiang. All rights reserved.
//
//  从 SJUIKitTextMaker.h/.m 转换为 Swift, 行为与 ObjC 版严格等价。
//  顶层构建器: 负责收集 append/update/regex/range 操作, 并在 install 时按既定顺序合成富文本。
//

import UIKit

// MARK: - NSMutableAttributedString 内部辅助 (对应 ObjC 分类 SJUTExtended)
extension NSMutableAttributedString {
    /// 将记录器中的文本/段落/自定义属性应用到指定范围。
    @MainActor
    func sjut_addAttributes(for recorder: SJUTRecorder, range subrange: NSRange) {
        // text attributes
        let textAttributes = recorder.textAttributes()
        if !textAttributes.isEmpty { self.addAttributes(textAttributes, range: subrange) }

        // paragraph attributes
        var styleRange = NSRange(location: 0, length: 0)
        var style: NSParagraphStyle? = nil
        if subrange.location < self.length {
            style = self.attribute(.paragraphStyle, at: subrange.location, effectiveRange: &styleRange) as? NSParagraphStyle
        }
        let paragraphAttributes = recorder.paragraphAttributes(for: SJUTRangeContains(styleRange, subrange) ? style : nil)
        self.addAttributes([.paragraphStyle: paragraphAttributes], range: subrange)

        // custom attributes
        let customAttributes = recorder.customAttributes()
        if !customAttributes.isEmpty { self.addAttributes(customAttributes, range: subrange) }
    }
}

@objc(SJUIKitTextMaker)
@MainActor
public final class SJUIKitTextMaker: SJUTAttributes, SJUIKitTextMakerProtocol {
    // 收集到的待处理操作。与 ObjC 版的惰性初始化数组语义一致(install 后置 nil)。
    private var uts: [SJUTAttributes]? = nil
    private var updates: [SJUTAttributes]? = nil
    private var regexs: [SJUTRegexHandler]? = nil
    private var ranges: [SJUTRangeHandler]? = nil

    private func ensureUTs() -> Int {
        if uts == nil { uts = [] }
        return 0
    }

    // MARK: - SJUIKitTextMakerProtocol

    public var append: @convention(block) (String) -> SJUTAttributesProtocol {
        return { [self] str in
            let ut = SJUTAttributes()
            ut.recorder.string = str
            if self.uts == nil { self.uts = [] }
            self.uts?.append(ut)
            return ut
        }
    }

    public var update: @convention(block) (NSRange) -> SJUTAttributesProtocol {
        return { [self] range in
            let ut = SJUTAttributes()
            ut.recorder.range = range
            if self.updates == nil { self.updates = [] }
            self.updates?.append(ut)
            return ut
        }
    }

    public var appendImage: @convention(block) (SJUTAppendImageHandler) -> SJUTAttributesProtocol {
        return { [self] block in
            let ut = SJUTAttributes()
            let attachment = SJUTImageAttachment()
            ut.recorder.attachment = attachment
            block(attachment)
            if self.uts == nil { self.uts = [] }
            self.uts?.append(ut)
            return ut
        }
    }

    public var appendText: @convention(block) (NSAttributedString) -> SJUTAttributesProtocol {
        return { [self] attrStr in
            let ut = SJUTAttributes()
            ut.recorder.attrStr = attrStr.mutableCopy() as? NSMutableAttributedString
            ut.recorder.setValues(for: attrStr)
            if self.uts == nil { self.uts = [] }
            self.uts?.append(ut)
            return ut
        }
    }

    public var regex: @convention(block) (String) -> SJUTRegexHandlerProtocol {
        return { [self] regex in
            let handler = SJUTRegexHandler(regex: regex)
            if self.regexs == nil { self.regexs = [] }
            self.regexs?.append(handler)
            return handler
        }
    }

    public var range: @convention(block) (NSRange) -> SJUTRangeHandlerProtocol {
        return { [self] range in
            let handler = SJUTRangeHandler(range: range)
            if self.ranges == nil { self.ranges = [] }
            self.ranges?.append(handler)
            return handler
        }
    }

    // MARK: - install

    /// 合成并返回最终富文本。处理顺序与 ObjC 版严格一致。
    @objc public func install() -> NSMutableAttributedString {
        // default values
        let recorder = self.recorder
        if recorder.font == nil { recorder.font = UIFont.systemFont(ofSize: 14) }
        if recorder.textColor == nil { recorder.textColor = UIColor.black }

        let result = NSMutableAttributedString()
        _appendUTAttributesToResultIfNeeded(result)
        _executeUpdateHandlersIfNeeded(result)
        _executeRangeHandlersIfNeeded(result)
        _executeUpdateHandlersIfNeeded(result)
        _executeRegexHandlersIfNeeded(result)
        _executeUpdateHandlersIfNeeded(result)
        return result
    }

    private func _appendUTAttributesToResultIfNeeded(_ result: NSMutableAttributedString) {
        if let uts = uts {
            for ut in uts {
                if let current = _convertToUIKitText(for: ut) {
                    result.append(current)
                }
            }
            self.uts = nil
        }
    }

    private func _convertToUIKitText(for attr: SJUTAttributes) -> NSMutableAttributedString? {
        var current: NSMutableAttributedString? = nil
        let recorder = attr.recorder
        if let string = recorder.string {
            current = NSMutableAttributedString(string: string)
        } else if let attrStr = recorder.attrStr {
            current = attrStr
        } else if let attachmentInfo = recorder.attachment {
            let alignment = attachmentInfo.alignment
            let image = attachmentInfo.image
            let bounds = attachmentInfo.bounds
            let attachment = NSTextAttachment()
            attachment.image = attachmentInfo.image
            attachment.bounds = _adjustVerticalOffsetOfImageAttachment(
                for: bounds,
                imageSize: image?.size ?? .zero,
                alignment: alignment,
                commonFont: self.recorder.font ?? UIFont.systemFont(ofSize: 14)
            )
            current = (NSAttributedString(attachment: attachment).mutableCopy() as! NSMutableAttributedString)
        }

        if let current = current {
            recorder.setValuesForCommonRecorder(self.recorder)
            current.sjut_addAttributes(for: recorder, range: SJUTGetTextRange(current))
        }
        return current
    }

    private func _executeRangeHandlersIfNeeded(_ result: NSMutableAttributedString) {
        if let ranges = ranges {
            for handler in ranges {
                let recorder = handler.recorder
                if SJUTRangeContains(SJUTGetTextRange(result), recorder.range) {
                    if let ut = recorder.utOfReplaceWithString {
                        _executeReplaceWithString(result, ut: ut, inRange: recorder.range)
                    } else if let replaceWithText = recorder.replaceWithText {
                        _executeReplaceWithText(result, handler: replaceWithText, inRange: recorder.range)
                    } else if let update = recorder.update {
                        _appendUpdateHandlerToUpdates(update, inRange: recorder.range)
                    }
                }
            }
            self.ranges = nil
        }
    }

    private func _executeRegexHandlersIfNeeded(_ result: NSMutableAttributedString) {
        if let regexs = regexs {
            for handler in regexs {
                let string = result.string
                let resultRange = NSRange(location: 0, length: result.length)
                let recorder = handler.recorder
                guard let pattern = recorder.regex, pattern.count >= 1 else { continue }

                guard let regular = try? NSRegularExpression(pattern: pattern, options: recorder.regularExpressionOptions) else { continue }
                var results: [NSTextCheckingResult] = []
                regular.enumerateMatches(in: string, options: recorder.matchingOptions, range: resultRange) { match, _, _ in
                    if let match = match { results.append(match) }
                }

                // 逆序处理, 与 ObjC NSEnumerationReverse 一致。
                for obj in results.reversed() {
                    let range = obj.range
                    if let update = recorder.update {
                        _appendUpdateHandlerToUpdates(update, inRange: range)
                    } else if let ut = recorder.utOfReplaceWithString {
                        _executeReplaceWithString(result, ut: ut, inRange: range)
                    } else if let replaceWithText = recorder.replaceWithText {
                        _executeReplaceWithText(result, handler: replaceWithText, inRange: range)
                    } else if let h = recorder.handler {
                        h(result, obj)
                    }
                }
            }
            self.regexs = nil
        }
    }

    private func _executeReplaceWithString(_ result: NSMutableAttributedString, ut: SJUTAttributesProtocol, inRange range: NSRange) {
        if SJUTRangeContains(SJUTGetTextRange(result), range) {
            guard let uta = ut as? SJUTAttributes else { return }
            _setSubtextCommonValues(to: uta.recorder, inRange: range, result: result)
            if let subtext = _convertToUIKitText(for: uta) {
                result.replaceCharacters(in: range, with: subtext)
            }
        }
    }

    private func _executeReplaceWithText(_ result: NSMutableAttributedString, handler: (SJUIKitTextMakerProtocol) -> Void, inRange range: NSRange) {
        if SJUTRangeContains(SJUTGetTextRange(result), range) {
            let maker = SJUIKitTextMaker()
            maker.recorder.setValuesForCommonRecorder(self.recorder)
            _setSubtextCommonValues(to: maker.recorder, inRange: range, result: result)
            handler(maker)
            result.replaceCharacters(in: range, with: maker.install())
        }
    }

    private func _executeUpdateHandlersIfNeeded(_ result: NSMutableAttributedString) {
        if let updates = updates {
            let resultRange = NSRange(location: 0, length: result.length)
            for ut in updates {
                let recorder = ut.recorder
                let range = recorder.range
                if SJUTRangeContains(resultRange, range) {
                    recorder.setValuesForCommonRecorder(self.recorder)
                    result.sjut_addAttributes(for: recorder, range: range)
                }
            }
            self.updates = nil
        }
    }

    private func _appendUpdateHandlerToUpdates(_ handler: (SJUTAttributesProtocol) -> Void, inRange range: NSRange) {
        let ut = SJUTAttributes()
        ut.recorder.range = range
        handler(ut)
        if self.updates == nil { self.updates = [] }
        self.updates?.append(ut)
    }

    private func _setSubtextCommonValues(to recorder: SJUTRecorder, inRange range: NSRange, result: NSAttributedString) {
        if SJUTRangeContains(SJUTGetTextRange(result), range) {
            let subtext = result.attributedSubstring(from: range)
            let dict = subtext.attributes(at: 0, effectiveRange: nil)
            recorder.font = dict[.font] as? UIFont
            recorder.textColor = dict[.foregroundColor] as? UIColor
        }
    }

    private func _adjustVerticalOffsetOfImageAttachment(for bounds: CGRect, imageSize: CGSize, alignment: SJUTVerticalAlignment, commonFont font: UIFont) -> CGRect {
        var bounds = bounds
        switch alignment {
        case .center:
            if bounds.size == .zero {
                bounds.size = imageSize
            }
            let fontHeight = font.lineHeight
            let centerline = fontHeight * 0.5 - abs(font.descender)
            bounds.origin.y = centerline - imageSize.height * 0.5
        case .default:
            break
        }
        return bounds
    }
}

