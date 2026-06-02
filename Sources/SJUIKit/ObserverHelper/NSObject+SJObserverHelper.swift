//
//  NSObject+SJObserverHelper.swift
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
//  说明: 由 ObjC 版 NSObject+SJObserverHelper.h/.m 转写为 Swift。
//  - 行为与 ObjC 版严格等价: KVO / 通知 / dealloc 回调均"自动移除", 无需手动清理。
//  - 对外 API 通过 NSObject 的 @objc 扩展暴露, 选择器与原 ObjC 完全一致,
//    仍是 ObjC 的消费方(SJBaseVideoPlayer / 本库 / Example)可继续以原选择器调用。
//  - 全局函数 sjkvo_observe / sjkvo_remove 见 SJKVObserver.swift。
//

import Foundation
import ObjectiveC.runtime

// MARK: - 类型别名 (与 ObjC typedef 等价)

/// 对象销毁时执行的回调任务。
/// 对应 ObjC: typedef void(^SJDeallockCallbackTask)(id obj);
public typealias SJDeallockCallbackTask = @convention(block) (_ obj: Any) -> Void

/// KVO 变化回调。
/// 对应 ObjC: typedef void(^SJKVOObservedChangeHandler)(id target, NSDictionary<NSKeyValueChangeKey,id> *_Nullable change);
public typealias SJKVOObservedChangeHandler = @convention(block) (_ target: Any, _ change: [NSKeyValueChangeKey: Any]?) -> Void

/// KVO 观察令牌。
/// 对应 ObjC: typedef NSInteger SJKVOObserverToken;
public typealias SJKVOObserverToken = Int

// MARK: - 内部: KVO 自动移除哨兵 (双向互引, 任一方销毁即移除观察)

/// 对应 ObjC 内部类 __SJKVOAutoremove。
/// target 与 observer 均用 unowned(unsafe) (= ObjC 的 unsafe_unretained), 与原实现一致。
/// helper 关联在 target 上、sub 关联在 observer 上; 两者互为 factor(弱引用),
/// 任一被销毁时, 其 dealloc 负责执行一次 removeObserver, 并把对方 factor 置空避免重复移除。
private final class __SJKVOAutoremove: NSObject {
    // 关联对象 key (取自身存储地址, 与 ObjC 用 &helper->_key 等价: 每个实例唯一)
    var keyByte: UInt8 = 0

    unowned(unsafe) var target: AnyObject?
    unowned(unsafe) var observer: AnyObject?
    weak var factor: __SJKVOAutoremove?
    var keyPath: String?

    deinit {
        if factor != nil {
            if let target = target, let observer = observer, let keyPath = keyPath {
                target.removeObserver(observer as! NSObject, forKeyPath: keyPath)
            }
            factor = nil
        }
    }
}

// MARK: - 内部: dealloc 回调载体

/// 对应 ObjC 内部类 __SJDeallockCallback。
/// 关联在目标对象上, 随目标销毁而销毁, 在 deinit 中执行回调任务。
private final class __SJDeallockCallback: NSObject {
    var keyByte: UInt8 = 0
    unowned(unsafe) var target: AnyObject?
    var task: SJDeallockCallbackTask?

    deinit {
        if let task = task, let target = target {
            task(target)
        }
    }
}

// MARK: - 关联对象 key (静态地址, 用于 hashSet 存储)

// 仅用作关联对象的唯一 key (取地址用), 不会被写入。
// nonisolated(unsafe): 地址稳定且唯一, 无实际数据竞争。
private nonisolated(unsafe) var sj_observerhashSetKey: UInt8 = 0

// MARK: - 进程级锁 (对应 ObjC 里 dispatch_once 创建的单例信号量)

/// 与 ObjC 版一致: 保护每个对象的 observerhashSet 读写。
/// 全局唯一, nonisolated(unsafe) 因 NSLock 自身线程安全, 仅作为锁载体。
private let __sj_kvo_lock = NSLock()

// MARK: - KVO Helper (@objc 扩展, 选择器与 ObjC 完全一致)

extension NSObject {

    /// 添加观察者, 无需移除 (将会自动移除)。
    /// 选择器: sj_addObserver:forKeyPath:
    @objc(sj_addObserver:forKeyPath:)
    public func sj_addObserver(_ observer: NSObject, forKeyPath keyPath: String) {
        sj_addObserver(observer, forKeyPath: keyPath, context: nil)
    }

    /// 添加观察者, 无需移除 (将会自动移除)。
    /// 选择器: sj_addObserver:forKeyPath:context:
    @objc(sj_addObserver:forKeyPath:context:)
    public func sj_addObserver(_ observer: NSObject, forKeyPath keyPath: String, context: UnsafeMutableRawPointer?) {
        sj_addObserver(observer, forKeyPath: keyPath, options: [.old, .new], context: context)
    }

    /// 添加观察者, 无需移除 (将会自动移除)。
    /// 选择器: sj_addObserver:forKeyPath:options:context:
    @objc(sj_addObserver:forKeyPath:options:context:)
    public func sj_addObserver(_ observer: NSObject, forKeyPath keyPath: String, options: NSKeyValueObservingOptions, context: UnsafeMutableRawPointer?) {
        // 等价于 ObjC 的 NSParameterAssert + 提前返回
        assert(!keyPath.isEmpty)
        if keyPath.isEmpty { return }

        let hashstr = "\(UInt(bitPattern: observer.hash))-\(keyPath)"

        __sj_kvo_lock.lock()
        let set = sj_observerhashSet()
        if set.contains(hashstr) {
            __sj_kvo_lock.unlock()
            return
        }
        set.add(hashstr)
        __sj_kvo_lock.unlock()

        addObserver(observer, forKeyPath: keyPath, options: options, context: context)

        let helper = __SJKVOAutoremove()
        let sub = __SJKVOAutoremove()

        sub.target = self
        helper.target = self
        sub.observer = observer
        helper.observer = observer
        sub.keyPath = keyPath
        helper.keyPath = keyPath

        helper.factor = sub
        sub.factor = helper

        // observer 销毁时, 从 hashSet 移除对应记录 (与 ObjC 的 __weak set 一致)
        weak var weakSet = set
        observer.sj_addDeallocCallbackTask { _ in
            guard let s = weakSet else { return }
            __sj_kvo_lock.lock()
            s.remove(hashstr)
            __sj_kvo_lock.unlock()
        }

        // helper 关联在 self 上, sub 关联在 observer 上 (RETAIN_NONATOMIC)
        objc_setAssociatedObject(self, &helper.keyByte, helper, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        objc_setAssociatedObject(observer, &sub.keyByte, sub, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    }

    /// 取得 / 懒创建 self 上的 hashSet (用于去重)。对应 ObjC 的 -sj_observerhashSet。
    private func sj_observerhashSet() -> NSMutableSet {
        if let set = objc_getAssociatedObject(self, &sj_observerhashSetKey) as? NSMutableSet {
            return set
        }
        let set = NSMutableSet()
        objc_setAssociatedObject(self, &sj_observerhashSetKey, set, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        return set
    }
}

// MARK: - Notification Helper (@objc 扩展, 选择器与 ObjC 完全一致)

extension NSObject {

    /// 观察通知 (自动移除)。默认主队列。
    /// 选择器: sj_observeWithNotification:target:usingBlock:
    @objc(sj_observeWithNotification:target:usingBlock:)
    public func sj_observe(withNotification notification: NSNotification.Name, target sender: Any?, usingBlock block: @escaping (_ obj: Any, _ note: Notification) -> Void) {
        sj_observe(withNotification: notification, target: sender, queue: OperationQueue.main, usingBlock: block)
    }

    /// 观察通知 (自动移除)。
    /// 选择器: sj_observeWithNotification:target:queue:usingBlock:
    @objc(sj_observeWithNotification:target:queue:usingBlock:)
    public func sj_observe(withNotification notification: NSNotification.Name, target sender: Any?, queue: OperationQueue?, usingBlock block: @escaping (_ obj: Any, _ note: Notification) -> Void) {
        // 与 ObjC 一致: 对 self 弱引用, self 已释放则不回调
        let token = NotificationCenter.default.addObserver(forName: notification, object: sender, queue: queue) { [weak self] note in
            guard let self = self else { return }
            block(self, note)
        }

        // self 销毁时移除通知观察 (token 由 block 强持有, 随 callback 载体一起释放)
        sj_addDeallocCallbackTask { _ in
            NotificationCenter.default.removeObserver(token)
        }
    }
}

// MARK: - Dealloc Callback (@objc 扩展, 选择器与 ObjC 完全一致)

extension NSObject {

    /// 添加一个任务, 当对象销毁时将会执行这些任务。
    /// 选择器: sj_addDeallocCallbackTask:
    @objc(sj_addDeallocCallbackTask:)
    public func sj_addDeallocCallbackTask(_ block: @escaping SJDeallockCallbackTask) {
        let callback = __SJDeallockCallback()
        callback.target = self
        callback.task = block
        objc_setAssociatedObject(self, &callback.keyByte, callback, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    }
}

