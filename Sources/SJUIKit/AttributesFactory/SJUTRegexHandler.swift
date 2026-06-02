//
//  SJUTRegexHandler.swift
//  AttributesFactory
//
//  Created by 畅三江 on 2019/4/12.
//  Copyright © 2019 SanJiang. All rights reserved.
//
//  从 SJUTRegexHandler.h/.m 转换为 Swift, 行为与 ObjC 版严格等价。
//

import Foundation

@objc(SJUTRegexRecorder)
@MainActor
public final class SJUTRegexRecorder: NSObject {
    @objc public var regularExpressionOptions: NSRegularExpression.Options = []
    @objc public var matchingOptions: NSRegularExpression.MatchingOptions
    @objc public var utOfReplaceWithString: SJUTAttributesProtocol?
    @objc public var regex: String?
    @objc public var replaceWithText: ((SJUIKitTextMakerProtocol) -> Void)?
    @objc public var update: ((SJUTAttributesProtocol) -> Void)?
    @objc public var handler: ((NSMutableAttributedString, NSTextCheckingResult) -> Void)?

    @objc public override init() {
        // 与 ObjC 版默认值一致。
        self.matchingOptions = .withoutAnchoringBounds
        super.init()
    }
}

@objc(SJUTRegexHandler)
@MainActor
public final class SJUTRegexHandler: NSObject, SJUTRegexHandlerProtocol {
    @objc public let recorder: SJUTRegexRecorder

    @objc public init(regex: String) {
        let r = SJUTRegexRecorder()
        r.regex = regex
        self.recorder = r
        super.init()
    }

    public var handler: @convention(block) (@escaping @convention(block) (NSMutableAttributedString, NSTextCheckingResult) -> Void) -> Void {
        return { [self] block in
            self.recorder.handler = block
        }
    }

    public var replaceWithText: @convention(block) (@escaping @convention(block) (SJUIKitTextMakerProtocol) -> Void) -> Void {
        return { [self] block in
            self.recorder.replaceWithText = block
        }
    }

    public var replaceWithString: @convention(block) (String) -> SJUTAttributesProtocol {
        return { [self] string in
            let attr = SJUTAttributes()
            attr.recorder.string = string
            self.recorder.utOfReplaceWithString = attr
            return attr
        }
    }

    public var update: @convention(block) (@escaping @convention(block) (SJUTAttributesProtocol) -> Void) -> Void {
        return { [self] block in
            self.recorder.update = block
        }
    }

    public var matchingOptions: @convention(block) (NSRegularExpression.MatchingOptions) -> SJUTRegexHandlerProtocol {
        return { [self] ops in
            self.recorder.matchingOptions = ops
            return self
        }
    }

    public var regularExpressionOptions: @convention(block) (NSRegularExpression.Options) -> SJUTRegexHandlerProtocol {
        return { [self] ops in
            self.recorder.regularExpressionOptions = ops
            return self
        }
    }
}

