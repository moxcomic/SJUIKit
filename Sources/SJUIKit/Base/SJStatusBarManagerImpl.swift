//
//  SJStatusBarManagerImpl.swift
//  Pods
//
//  Created by 畅三江 on 2019/1/10.
//
//  由 Objective-C 版 SJStatusBarManager.h/.m 转换为 Swift。
//

import UIKit

/// 状态栏样式管理的默认实现。
///
/// 原 ObjC 实现类名为 `SJStatusBarManager`, 与协议同名 (ObjC 允许类与协议重名)。
/// Swift 不允许类与协议同名, 故 Swift 侧类名为 `SJStatusBarManagerImpl`,
/// 但通过 `@objc(SJStatusBarManager)` 在 ObjC 运行时保留原类名。
///
/// 行为说明: 原 ObjC 的 getter 默认实现存在 BOOL/枚举互换的笔误
/// (prefersStatusBarHidden 默认返回 `UIStatusBarStyleDefault`==0 即 NO;
///  preferredStatusBarStyle 默认返回 `NO`==0 即 .default)。
/// 二者的实际运行值分别恒为 false 与 .default, 这里直接以等价的正确默认值实现,
/// 运行结果与原版完全一致。
@objc(SJStatusBarManager)
@MainActor
public final class SJStatusBarManagerImpl: NSObject, SJStatusBarManager {

    private var _prefersStatusBarHidden: (() -> Bool)?
    private var _preferredStatusBarStyle: (() -> UIStatusBarStyle)?

    @objc public override init() {
        super.init()
    }

    @objc public var prefersStatusBarHidden: () -> Bool {
        get {
            if let block = _prefersStatusBarHidden {
                return block
            }
            return { false }
        }
        set {
            _prefersStatusBarHidden = newValue
        }
    }

    @objc public var preferredStatusBarStyle: () -> UIStatusBarStyle {
        get {
            if let block = _preferredStatusBarStyle {
                return block
            }
            return { .default }
        }
        set {
            _preferredStatusBarStyle = newValue
        }
    }
}

