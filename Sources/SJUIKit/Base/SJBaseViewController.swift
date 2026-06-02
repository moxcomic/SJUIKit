//
//  SJBaseViewController.swift
//  SJUIKit_Example
//
//  Created by 畅三江 on 2018/12/23.
//  Copyright © 2018 changsanjiang@gmail.com. All rights reserved.
//
//  由 Objective-C 版 SJBaseViewController.h/.m 转换为 Swift。
//

import UIKit

/// 基础视图控制器。
///
/// 暴露给 ObjC (含子类化), 保留原类名 SJBaseViewController 与全部选择器。
/// 整合了原 ObjC 多个分类的能力:
/// - HiddenNavigationBar (SJHiddenNavigationBarProtocol)
/// - AppearState (SJAppearProtocol)
/// - Once
/// - StatusBarManager
///
/// 生命周期方法在 ObjC 中标注 NS_REQUIRES_SUPER; Swift 子类重写时同样必须调用 super。
@objc(SJBaseViewController)
@MainActor
open class SJBaseViewController: UIViewController,
                                SJHiddenNavigationBarProtocol,
                                SJAppearProtocol {

    // MARK: - AppearState

    /// 视图控制器出现状态。可被 KVO 观察 (SJAppearStateObserver 依赖之)。
    ///
    /// 用 @objc dynamic 暴露并支持 KVO; 仅在值真正变化时赋值, 与原 ObjC setter
    /// 中 `appearState == _appearState` 的短路判断一致。
    @objc public private(set) dynamic var appearState: SJAppearState = .unknown {
        didSet {
            base_showOrHiddenNavigationBarIfNeeded()
            base_invokeOnceMethodsIfNeeded()
        }
    }

    /// 获取一个会自动移除的出现状态观察者, 无需手动释放。
    @objc public func getAppearStateObserver() -> SJAppearStateObserver {
        SJAppearStateObserverImpl(viewController: self)
    }

    // MARK: - HiddenNavigationBar

    private var _mNeedsNavigationBarHidden = false

    /// 是否隐藏导航栏。默认 NO。
    @objc open var mNeedsNavigationBarHidden: Bool {
        get { _mNeedsNavigationBarHidden }
        set {
            guard newValue != _mNeedsNavigationBarHidden else { return }
            _mNeedsNavigationBarHidden = newValue
            base_showOrHiddenNavigationBarIfNeeded()
        }
    }

    // MARK: - Once

    private var is_invoked_once_viewDidAppear_method = false

    // MARK: - StatusBarManager

    private var sj_base_statusBarManager: SJStatusBarManager?

    /// 状态栏管理器 (懒加载)。
    @objc public var statusBarManager: SJStatusBarManager {
        if let manager = sj_base_statusBarManager {
            return manager
        }
        let manager = SJStatusBarManagerImpl()
        sj_base_statusBarManager = manager
        return manager
    }

    // MARK: - Lifecycle (REQUIRES SUPER)

    open override func viewDidLoad() {
        super.viewDidLoad()
        sj_base_setupViews()
        // Do any additional setup after loading the view.
    }

    private func sj_base_setupViews() {
        view.backgroundColor = .white
        edgesForExtendedLayout = []
        navigationItem.backBarButtonItem = UIBarButtonItem(title: "", style: .done, target: nil, action: nil)
    }

    open override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        appearState = .willAppear
    }

    open override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        appearState = .didAppear
    }

    open override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        appearState = .willDisappear
    }

    open override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        appearState = .didDisappear
    }

    // MARK: - Status bar

    open override var prefersStatusBarHidden: Bool {
        guard let manager = sj_base_statusBarManager else { return false }
        return manager.prefersStatusBarHidden()
    }

    open override var preferredStatusBarStyle: UIStatusBarStyle {
        guard let manager = sj_base_statusBarManager else { return .default }
        return manager.preferredStatusBarStyle()
    }

    open override var prefersHomeIndicatorAutoHidden: Bool {
        true
    }

    // MARK: - Once method

    /// 仅会执行一次的方法, 不应直接调用。子类重写须调用 super (对应 NS_REQUIRES_SUPER)。
    @objc open func once_viewDidAppear_method() {
        is_invoked_once_viewDidAppear_method = true
    }

    // MARK: - Private

    /// 根据出现状态显示或隐藏导航栏。
    private func base_showOrHiddenNavigationBarIfNeeded() {
        if appearState == .willAppear {
            if _mNeedsNavigationBarHidden {
                navigationController?.setNavigationBarHidden(true, animated: true)
            } else if let nav = navigationController,
                      nav.isNavigationBarHidden,
                      nav.viewControllers.contains(self) {
                nav.setNavigationBarHidden(false, animated: true)
            }
        } else if appearState == .willDisappear {
            /// 是否恢复导航栏显示
            /// - 当前导航栏已隐藏
            /// - 只需考虑 `push` 的情况
            if _mNeedsNavigationBarHidden, presentedViewController == nil {
                if let appear = navigationController?.children.last as? SJBaseViewController,
                   appear.mNeedsNavigationBarHidden {
                    return
                }
                navigationController?.setNavigationBarHidden(false, animated: true) // 恢复显示
            }
        }
    }

    private func base_invokeOnceMethodsIfNeeded() {
        if appearState == .didAppear {
            if !is_invoked_once_viewDidAppear_method {
                once_viewDidAppear_method()
            }
        }
    }
}

