//
//  SJAppearStateObserverImpl.swift
//  SJUIKit_Example
//
//  Created by 畅三江 on 2018/12/23.
//  Copyright © 2018 changsanjiang@gmail.com. All rights reserved.
//
//  由 Objective-C 版 SJAppearStateObserver.h/.m 转换为 Swift。
//

import UIKit

/// 视图控制器出现状态观察者的默认实现。
///
/// 原 ObjC 实现类名为 `SJAppearStateObserver`, 与协议同名。Swift 侧类名为
/// `SJAppearStateObserverImpl`, 通过 `@objc(SJAppearStateObserver)` 在 ObjC 运行时
/// 保留原类名, 保证仍是 ObjC 的消费方按原名 / 原选择器调用。
///
/// 实现等价说明: 原版用手动 KVO (`sj_addObserver:forKeyPath:context:` +
/// `observeValueForKeyPath:` 回调) 观察 `appearState`, 且在 old==new 时忽略。
/// 这里改用同 module 内 ObserverHelper 提供的 `sjkvo_observe(_:_:_:)` block 形式
/// (自动移除, 无需手动释放)。因 SJBaseViewController 的 appearState setter 本身已在
/// 值未变化时不触发赋值, KVO 仅在真正变化时回调, 与原 old!=new 判断行为一致。
@objc(SJAppearStateObserver)
@MainActor
public final class SJAppearStateObserverImpl: NSObject, SJAppearStateObserver {

    @objc public var vc_viewWillAppearExeBlock: ((SJAppearProtocol) -> Void)?
    @objc public var vc_viewDidAppearExeBlock: ((SJAppearProtocol) -> Void)?
    @objc public var vc_viewWillDisappearExeBlock: ((SJAppearProtocol) -> Void)?
    @objc public var vc_viewDidDisappearExeBlock: ((SJAppearProtocol) -> Void)?

    /// 被观察的视图控制器 (弱引用, 与原 __weak 一致)。
    private weak var viewController: (SJAppearProtocol & NSObject)?

    @objc(initWithViewController:)
    public init(viewController: SJAppearProtocol?) {
        self.viewController = viewController as? (SJAppearProtocol & NSObject)
        super.init()
        guard let target = self.viewController else { return }
        // 观察 appearState 变化 (自动移除)。
        _ = sjkvo_observe(target, "appearState") { [weak self] observedTarget, _ in
            MainActor.assumeIsolated {
                guard let self = self,
                      let vc = observedTarget as? SJAppearProtocol else { return }
                self.handleAppearStateChange(vc)
            }
        }
    }

    private func handleAppearStateChange(_ vc: SJAppearProtocol) {
        switch vc.appearState {
        case .unknown:
            break
        case .willAppear:
            vc_viewWillAppearExeBlock?(vc)
        case .didAppear:
            vc_viewDidAppearExeBlock?(vc)
        case .willDisappear:
            vc_viewWillDisappearExeBlock?(vc)
        case .didDisappear:
            vc_viewDidDisappearExeBlock?(vc)
        }
    }
}

