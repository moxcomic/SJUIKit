//
//  SJUTAttributes.swift
//  AttributesFactory
//
//  Created by 畅三江 on 2019/4/12.
//  Copyright © 2019 SanJiang. All rights reserved.
//
//  从 SJUTAttributes.h/.m 转换为 Swift, 行为与 ObjC 版严格等价。
//  这里实现链式 block 属性: 每个属性返回一个把对应值写入 recorder 后返回 self 的 block。
//

import UIKit

@objc(SJUTAttributes)
@MainActor
public class SJUTAttributes: NSObject, SJUTAttributesProtocol {
    private var _recorder: SJUTRecorder?
    @objc public var recorder: SJUTRecorder {
        if let r = _recorder { return r }
        let r = SJUTRecorder()
        _recorder = r
        return r
    }

    // MARK: - text attributes

    public var font: SJUTFontAttribute {
        return { [self] value in self.recorder.font = value; return self }
    }

    public var textColor: SJUTColorAttribute {
        return { [self] value in self.recorder.textColor = value; return self }
    }

    public var backgroundColor: SJUTColorAttribute {
        return { [self] value in self.recorder.backgroundColor = value; return self }
    }

    ///
    /// Thanks @donggelaile
    /// https://github.com/changsanjiang/SJAttributesFactory/issues/9
    ///
    public var kern: SJUTKernAttribute {
        return { [self] value in self.recorder.kern = NSNumber(value: Double(value)); return self }
    }

    public var shadow: SJUTShadowAttribute {
        return { [self] block in
            let shadow: NSShadow
            if let s = self.recorder.shadow {
                shadow = s
            } else {
                shadow = NSShadow()
                self.recorder.shadow = shadow
            }
            block(shadow)
            return self
        }
    }

    public var stroke: SJUTStrokeAttribute {
        return { [self] block in
            let stroke: SJUTStroke
            if let s = self.recorder.stroke {
                stroke = s
            } else {
                stroke = SJUTStroke()
                self.recorder.stroke = stroke
            }
            block(stroke)
            return self
        }
    }

    public var underLine: SJUTDecorationAttribute {
        return { [self] block in
            let decoration: SJUTDecoration
            if let d = self.recorder.underLine {
                decoration = d
            } else {
                decoration = SJUTDecoration()
                self.recorder.underLine = decoration
            }
            block(decoration)
            return self
        }
    }

    public var strikethrough: SJUTDecorationAttribute {
        return { [self] block in
            let decoration: SJUTDecoration
            if let d = self.recorder.strikethrough {
                decoration = d
            } else {
                decoration = SJUTDecoration()
                self.recorder.strikethrough = decoration
            }
            block(decoration)
            return self
        }
    }

    public var baseLineOffset: SJUTBaseLineOffsetAttribute {
        return { [self] value in self.recorder.baseLineOffset = NSNumber(value: Double(value)); return self }
    }

    // MARK: - paragraph attributes

    public var lineSpacing: SJUTLineSpacingAttribute {
        return { [self] value in self.recorder.lineSpacing = NSNumber(value: Double(value)); return self }
    }

    public var paragraphSpacing: SJUTParagraphSpacingAttribute {
        return { [self] value in self.recorder.paragraphSpacing = NSNumber(value: Double(value)); return self }
    }

    public var alignment: SJUTAlignmentAttribute {
        return { [self] value in self.recorder.alignment = NSNumber(value: value.rawValue); return self }
    }

    public var firstLineHeadIndent: SJUTFirstLineHeadIndentAttribute {
        return { [self] value in self.recorder.firstLineHeadIndent = NSNumber(value: Double(value)); return self }
    }

    public var headIndent: SJUTHeadIndentAttribute {
        return { [self] value in self.recorder.headIndent = NSNumber(value: Double(value)); return self }
    }

    public var tailIndent: SJUTTailIndentAttribute {
        return { [self] value in self.recorder.tailIndent = NSNumber(value: Double(value)); return self }
    }

    public var lineBreakMode: SJUTLineBreakModeAttribute {
        return { [self] value in self.recorder.lineBreakMode = NSNumber(value: value.rawValue); return self }
    }

    public var minimumLineHeight: SJUTMinimumLineHeightAttribute {
        return { [self] value in self.recorder.minimumLineHeight = NSNumber(value: Double(value)); return self }
    }

    public var maximumLineHeight: SJUTMaximumLineHeightAttribute {
        return { [self] value in self.recorder.maximumLineHeight = NSNumber(value: Double(value)); return self }
    }

    public var baseWritingDirection: SJUTBaseWritingDirectionAttribute {
        return { [self] value in self.recorder.baseWritingDirection = NSNumber(value: value.rawValue); return self }
    }

    public var lineHeightMultiple: SJUTLineHeightMultipleAttribute {
        return { [self] value in self.recorder.lineHeightMultiple = NSNumber(value: Double(value)); return self }
    }

    public var paragraphSpacingBefore: SJUTParagraphSpacingBeforeAttribute {
        return { [self] value in self.recorder.paragraphSpacingBefore = NSNumber(value: Double(value)); return self }
    }

    public var hyphenationFactor: SJUTHyphenationFactorAttribute {
        return { [self] value in self.recorder.hyphenationFactor = NSNumber(value: value); return self }
    }

    public var tabStops: SJUTTabStopsAttribute {
        return { [self] value in self.recorder.tabStops = value; return self }
    }

    public var defaultTabInterval: SJUTDefaultTabIntervalAttribute {
        return { [self] value in self.recorder.defaultTabInterval = NSNumber(value: Double(value)); return self }
    }

    public var allowsDefaultTighteningForTruncation: SJUTAllowsDefaultTighteningForTruncationAttribute {
        return { [self] value in self.recorder.allowsDefaultTighteningForTruncation = NSNumber(value: value); return self }
    }

    public var lineBreakStrategy: SJUTLineBreakStrategyAttribute {
        return { [self] value in self.recorder.lineBreakStrategy = NSNumber(value: value.rawValue); return self }
    }

    // MARK: - custom attributes

    public var set: SJUTSetAttribute {
        return { [self] value, forKey in
            self.recorder.setValue(value, forAttributeKey: forKey)
            return self
        }
    }
}

