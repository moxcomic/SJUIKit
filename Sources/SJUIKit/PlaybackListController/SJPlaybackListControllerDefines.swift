//
//  SJPlaybackListControllerDefines.swift
//  SJPlaybackListController
//
//  Created by 蓝舞者 on 2021/6/17.
//  Copyright © 2021 changsanjiang@gmail.com. All rights reserved.
//
//  Swift 6.3 迁移：保留原 ObjC 类型/常量名（SJ 前缀），行为与 ObjC 版严格等价。
//

import Foundation

/// 播放模式
///
/// 对应 ObjC `typedef NS_ENUM(NSUInteger, SJPlaybackMode)`。
/// 仍被 ObjC 协议（如 `SJPlaybackListControllerObserver.modeDidChange:`）使用，故标 `@objc` 保持选择器/取值一致。
/// raw 值顺序与 ObjC 完全一致：InOrder=0、RepeatOne=1、Shuffle=2。
@objc public enum SJPlaybackMode: UInt, Sendable {
    /// 顺序播放
    case inOrder = 0
    /// 单曲循环
    case repeatOne = 1
    /// 随机
    case shuffle = 2
}

/// 播放模式掩码
///
/// 对应 ObjC `typedef NS_OPTIONS(NSUInteger, SJPlaybackModeMask)`。
/// NS_OPTIONS 在 Swift 的原生形态即 `OptionSet`（无法 `@objc` 表达为选项集）；
/// 该类型仅被 Swift 原生的泛型类 `SJPlaybackListController` 的 `supportedModes` 使用，不跨 ObjC 边界，故用原生实现即可。
/// 各 rawValue 与 ObjC `1 << SJPlaybackModeXxx` 完全等价。
public struct SJPlaybackModeMask: OptionSet, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }

    /// 1 << SJPlaybackModeInOrder
    public static let inOrder   = SJPlaybackModeMask(rawValue: 1 << SJPlaybackMode.inOrder.rawValue)
    /// 1 << SJPlaybackModeRepeatOne
    public static let repeatOne = SJPlaybackModeMask(rawValue: 1 << SJPlaybackMode.repeatOne.rawValue)
    /// 1 << SJPlaybackModeShuffle
    public static let shuffle   = SJPlaybackModeMask(rawValue: 1 << SJPlaybackMode.shuffle.rawValue)

    /// 全部模式
    public static let all: SJPlaybackModeMask = [.inOrder, .repeatOne, .shuffle]
}

