//
//  SJUTRangeHandler.swift
//  AttributesFactory
//
//  Created by 畅三江 on 2019/4/13.
//  Copyright © 2019 SanJiang. All rights reserved.
//
//  从 SJUTRangeHandler.h/.m 转换为 Swift, 行为与 ObjC 版严格等价。
//

import Foundation

@objc(SJUTRangeRecorder)
@MainActor
public final class SJUTRangeRecorder: NSObject {
    @objc public var range: NSRange = NSRange(location: 0, length: 0)
    @objc public var utOfReplaceWithString: SJUTAttributesProtocol?
    @objc public var replaceWithText: ((SJUIKitTextMakerProtocol) -> Void)?
    @objc public var update: ((SJUTAttributesProtocol) -> Void)?
}

@objc(SJUTRangeHandler)
@MainActor
public final class SJUTRangeHandler: NSObject, SJUTRangeHandlerProtocol {
    @objc public let recorder: SJUTRangeRecorder

    @objc public init(range: NSRange) {
        let r = SJUTRangeRecorder()
        r.range = range
        self.recorder = r
        super.init()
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
}

