//
//  SJUTUtils.swift
//  LWZAudioModule-LWZAudioModule
//
//  Created by BlueDancer on 2020/12/2.
//
//  从 SJUTUtils.h/.m 转换为 Swift, 行为与 ObjC 版严格等价。
//

import Foundation

/// 判断 `main` 范围是否完整包含 `sub` 范围。
/// 与 ObjC 版 SJUTRangeContains 行为一致。
@_cdecl("SJUTRangeContains")
public func SJUTRangeContains(_ main: NSRange, _ sub: NSRange) -> Bool {
    return (main.location <= sub.location) && (main.location + main.length >= sub.location + sub.length)
}

/// 返回整段文本的范围 `{0, text.length}`。
/// 与 ObjC 版 SJUTGetTextRange 行为一致。
public func SJUTGetTextRange(_ text: NSAttributedString) -> NSRange {
    return NSRange(location: 0, length: text.length)
}

