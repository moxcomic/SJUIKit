//
//  SJBaseProtocols.swift
//  SJUIKit
//
//  Created by 畅三江 on 2018/12/23.
//  Copyright © 2018 changsanjiang@gmail.com. All rights reserved.
//
//  由 Objective-C 版 SJBaseProtocols.h 转换为 Swift。
//

import UIKit

/// 视图控制器出现状态。
///
/// 用 `@objc` 枚举暴露给 ObjC 消费方; 通过 `@objc(...)` 保留与原 ObjC 完全一致的
/// case 选择器名 (SJAppearState_Unknown 等)。原 ObjC 为 `typedef enum: NSUInteger`,
/// 这里底层类型用 `UInt` 保持等价。
@objc(SJAppearState)
public enum SJAppearState: UInt, Sendable {
    @objc(SJAppearState_Unknown)
    case unknown
    @objc(SJAppearState_WillAppear)
    case willAppear
    @objc(SJAppearState_DidAppear)
    case didAppear
    @objc(SJAppearState_WillDisappear)
    case willDisappear
    @objc(SJAppearState_DidDisappear)
    case didDisappear
}

/// 提供视图控制器出现状态的协议。
@objc(SJAppearProtocol)
@MainActor
public protocol SJAppearProtocol: NSObjectProtocol {
    /// 当前出现状态。
    @objc var appearState: SJAppearState { get }

    /// 获取一个会自动移除的出现状态观察者。
    @objc func getAppearStateObserver() -> SJAppearStateObserver
}

/// 视图控制器出现状态观察者协议。
///
/// 原 ObjC 协议名同为 `SJAppearStateObserver`, 与实现类同名。Swift 中保留协议名,
/// 实现类命名为 `SJAppearStateObserverImpl` 以避免 Swift 不允许类与协议同名的限制;
/// 但通过 `@objc(SJAppearStateObserver)` 让该实现类在 ObjC 运行时仍以原名暴露。
@objc(SJAppearStateObserverProtocol)
@MainActor
public protocol SJAppearStateObserver: NSObjectProtocol {
    /// 用被观察的视图控制器初始化。
    @objc(initWithViewController:)
    init(viewController: SJAppearProtocol?)

    @objc var vc_viewWillAppearExeBlock: ((SJAppearProtocol) -> Void)? { get set }
    @objc var vc_viewDidAppearExeBlock: ((SJAppearProtocol) -> Void)? { get set }
    @objc var vc_viewWillDisappearExeBlock: ((SJAppearProtocol) -> Void)? { get set }
    @objc var vc_viewDidDisappearExeBlock: ((SJAppearProtocol) -> Void)? { get set }
}

/// 是否需要隐藏导航栏的协议。
@objc(SJHiddenNavigationBarProtocol)
@MainActor
public protocol SJHiddenNavigationBarProtocol: NSObjectProtocol {
    /// 是否隐藏导航栏。默认 NO。
    @objc var mNeedsNavigationBarHidden: Bool { get set }
}

/// 状态栏管理协议。
///
/// 两个 block 属性 (null_resettable): 置 nil 时回到内部默认实现。
@objc(SJStatusBarManager)
@MainActor
public protocol SJStatusBarManager: NSObjectProtocol {
    @objc var prefersStatusBarHidden: () -> Bool { get set }
    @objc var preferredStatusBarStyle: () -> UIStatusBarStyle { get set }
}

