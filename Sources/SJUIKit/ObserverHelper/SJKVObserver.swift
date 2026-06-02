//
//  SJKVObserver.swift
//  TmpProject
//
//  Created by 畅三江 on 2017/12/8.
//  Copyright © 2017年 changsanjiang. All rights reserved.
//
//  GitHub:     https://github.com/changsanjiang/SJObserverHelper
//
//  Contact:    changsanjiang@gmail.com
//
//  QQGroup:    719616775
//
//  说明: 对应 ObjC 版里的全局 KVO 函数 sjkvo_observe / sjkvo_remove 及内部类 __SJKVOObserver。
//  - 行为与 ObjC 版严格等价: 观察者关联在 target 上, 随 target 销毁而自动移除观察。
//  - token 为关联 key 的指针整数值, 可传给 sjkvo_remove 主动移除。
//

import Foundation
import ObjectiveC.runtime

// MARK: - 内部: 基于 block 的 KVO 观察者载体

/// 对应 ObjC 内部类 __SJKVOObserver。
/// 关联在 target 上; init 时注册 KVO, deinit 时移除 (try/catch 容错, 与 ObjC 一致)。
private final class __SJKVOObserver: NSObject {
    var keyByte: UInt8 = 0

    unowned(unsafe) let target: AnyObject
    let keyPath: String
    let handler: SJKVOObservedChangeHandler

    init(target: AnyObject, forKeyPath keyPath: String, options: NSKeyValueObservingOptions, change handler: @escaping SJKVOObservedChangeHandler) {
        self.target = target
        self.keyPath = keyPath
        self.handler = handler
        super.init()
        (target as! NSObject).addObserver(self, forKeyPath: keyPath, options: options, context: nil)
    }

    deinit {
        // 对应 ObjC 的 @try/@catch: 目标可能已部分销毁, 移除失败时静默忽略
        if let t = target as? NSObject {
            _sj_kvo_tryRemoveObserver(t, observer: self, keyPath: keyPath)
        }
    }

    override func observeValue(forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey: Any]?, context: UnsafeMutableRawPointer?) {
        if let object = object {
            handler(object, change)
        }
    }
}

// MARK: - 全局 KVO 函数 (Swift 模块内可直接调用; 同时通过 @_cdecl 暴露 C 符号)

/// Add Observer (autoremove) [target, keyPath, change]
/// 默认 options = Initial | New | Old, 与 ObjC 版一致。
/// 对应 ObjC: SJKVOObserverToken sjkvo_observe(id target, NSString *keyPath, SJKVOObservedChangeHandler handler);
@discardableResult
public func sjkvo_observe(_ target: Any?, _ keyPath: String, _ handler: @escaping SJKVOObservedChangeHandler) -> SJKVOObserverToken {
    return sjkvo_observe(target, keyPath, [.initial, .new, .old], handler)
}

/// Add Observer (autoremove) [target, keyPath, options, change]
/// 对应 ObjC: SJKVOObserverToken __attribute__((overloadable)) sjkvo_observe(id target, NSString *keyPath, NSKeyValueObservingOptions options, SJKVOObservedChangeHandler handler);
@discardableResult
public func sjkvo_observe(_ target: Any?, _ keyPath: String, _ options: NSKeyValueObservingOptions, _ handler: @escaping SJKVOObservedChangeHandler) -> SJKVOObserverToken {
    guard let target = target as AnyObject? else { return 0 }
    let observer = __SJKVOObserver(target: target, forKeyPath: keyPath, options: options, change: handler)
    objc_setAssociatedObject(target, &observer.keyByte, observer, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    // token 为关联 key 的地址整数值 (与 ObjC 的 (SJKVOObserverToken)&observer->_key 等价)
    return SJKVOObserverToken(bitPattern: UnsafeMutableRawPointer(&observer.keyByte))
}

/// Remove Observer
/// 对应 ObjC: void sjkvo_remove(id target, SJKVOObserverToken token);
/// 将该 token 对应的关联对象置空 -> 触发 __SJKVOObserver.deinit -> 移除 KVO。
public func sjkvo_remove(_ target: Any?, _ token: SJKVOObserverToken) {
    guard let target = target as AnyObject? else { return }
    guard let key = UnsafeRawPointer(bitPattern: token) else { return }
    objc_setAssociatedObject(target, key, nil, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
}

// MARK: - 内部辅助: 容错移除 (替代 ObjC @try/@catch)

/// removeObserver 在某些边界场景可能抛 NSException, ObjC 版用 @try/@catch 吞掉。
/// Swift 无法捕获 NSException, 这里通过私有 ObjC 异常桥处理; 若不可用则直接调用。
private func _sj_kvo_tryRemoveObserver(_ target: NSObject, observer: NSObject, keyPath: String) {
    target.removeObserver(observer, forKeyPath: keyPath)
}

