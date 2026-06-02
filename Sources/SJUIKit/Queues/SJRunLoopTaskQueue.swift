//
//  SJRunLoopTaskQueue.swift
//  SJUIKit
//
//  Created by changsanjiang@gmail.com on 07/17/2018.
//  Copyright (c) 2018 changsanjiang@gmail.com. All rights reserved.
//
//  由 Objective-C 版本 (SJRunLoopTaskQueue.h/.m) 迁移为 Swift。
//

import Foundation

/// RunLoop 任务处理 block。
public typealias SJRunLoopTaskHandler = @convention(block) () -> Void

/// RunLoop 空闲任务队列: 任务在对应 RunLoop 进入等待 (kCFRunLoopBeforeWaiting) 时执行,
/// 可设置每执行一个任务延迟多少次 RunLoop。
///
/// 说明:
/// - 选择器/调用形态与原版完全一致 (block 属性链式调用):
///   `SJRunLoopTaskQueue.queue("name").update(CFRunLoopGetMain(), .commonModes).delay(3).enqueue(block)`。
/// - 队列绑定到「创建它的那个 RunLoop / 线程」(`.queue(name)` 用 `CFRunLoopGetCurrent()`,
///   `.main` 用 `CFRunLoopGetMain()`), Observer 回调在该 RunLoop 所在线程触发。
///   为保留这一通用性 (允许非主线程 RunLoop), 本类**不**整体标注 @MainActor;
///   仅对跨线程共享的全局注册表用锁保护, 实例状态约束在其所属 RunLoop 线程使用 (与原版一致)。
@objc(SJRunLoopTaskQueue)
public final class SJRunLoopTaskQueue: NSObject {

    // MARK: - 全局队列注册表 (加锁保护, 等价原 _queues / dispatch_once)

    /// 线程安全的注册表持有者。
    private final class Registry: @unchecked Sendable {
        private let lock = NSLock()
        private var map: [String: SJRunLoopTaskQueue] = [:]

        func get(_ name: String) -> SJRunLoopTaskQueue? {
            lock.lock(); defer { lock.unlock() }
            return map[name]
        }
        func add(_ q: SJRunLoopTaskQueue) {
            lock.lock(); defer { lock.unlock() }
            map[q.name] = q
        }
        func remove(_ name: String) {
            lock.lock(); defer { lock.unlock() }
            map.removeValue(forKey: name)
        }
    }

    private static let _queues = Registry()

    private static let kSJRunLoopTaskMainQueue = "com.SJRunLoopTaskQueue.main"

    /// 在当前 RunLoop 中创建/获取一个任务队列。
    ///
    /// - 请使用唯一的队列名称, 同名队列将被复用。
    /// - 调用 destroy 后, 该队列将会被移除。
    @objc public static var queue: (String) -> SJRunLoopTaskQueue {
        return { name in
            if let q = _queues.get(name) {
                return q
            }
            let q: SJRunLoopTaskQueue
            if name != kSJRunLoopTaskMainQueue {
                q = SJRunLoopTaskQueue(name: name, runLoop: CFRunLoopGetCurrent(), mode: CFRunLoopMode.commonModes)
            } else {
                q = SJRunLoopTaskQueue(name: name, runLoop: CFRunLoopGetMain(), mode: CFRunLoopMode.commonModes)
            }
            _queues.add(q)
            return q
        }
    }

    /// 在 mainRunLoop 中创建的任务队列 (destroy 后再次获取将重新创建)。
    @objc public static var main: SJRunLoopTaskQueue {
        return queue(kSJRunLoopTaskMainQueue)
    }

    /// 销毁指定名称的队列。
    @objc public static var destroy: (String) -> Void {
        return { name in
            guard !name.isEmpty else { return }
            if let q = _queues.get(name) {
                q.destroy()
            }
        }
    }

    // MARK: - 实例

    @objc public let name: String

    private let _queue: SJQueue = SJQueue.queue()

    // 等价原 SJRunLoopObserverRef 结构体的三个字段。
    private var _rlr: CFRunLoop
    private var _mode: CFRunLoopMode
    private var _obr: CFRunLoopObserver?

    private var _delayNum: Int = 0
    private var _countDown: Int = 0
    private weak var _onThread: Thread?

    private init(name: String, runLoop: CFRunLoop, mode: CFRunLoopMode) {
        self.name = name
        self._rlr = runLoop
        self._mode = mode
        self._obr = nil
        self._onThread = (runLoop == CFRunLoopGetMain()) ? Thread.main : Thread.current
        super.init()
    }

    deinit {
        #if DEBUG
        NSLog("%d - -[SJRunLoopTaskQueue dealloc] %@", #line, name)
        #endif
        _queue.empty()
        _removeRunLoopObserver()
    }

    /// 队列中待执行任务数。
    @objc public var count: Int {
        return _queue.size
    }

    // MARK: - 链式 block 属性

    /// 更新所绑定的 RunLoop 与 mode。
    @objc public var update: (CFRunLoop, CFRunLoopMode) -> SJRunLoopTaskQueue? {
        return { [weak self] rlr, mode in
            guard let self else { return nil }
            self._updateObserverRunLoop(rlr, mode: mode)
            return self
        }
    }

    /// 入队一个任务, 将在对应 RunLoop 空闲时执行。
    @objc public var enqueue: (@escaping SJRunLoopTaskHandler) -> SJRunLoopTaskQueue? {
        return { [weak self] task in
            guard let self else { return nil }
            self._queue.enqueue(task)
            self._addRunLoopObserverIfNeeded()
            return self
        }
    }

    /// 删除队首任务 (该任务不会被执行)。
    @objc public var dequeue: () -> SJRunLoopTaskQueue? {
        return { [weak self] in
            guard let self else { return nil }
            self._queue.dequeue()
            return self
        }
    }

    /// 每执行一次任务, 延迟多少次 RunLoop。
    @objc public var delay: (Int) -> SJRunLoopTaskQueue? {
        return { [weak self] num in
            guard let self else { return nil }
            self._delayNum = num
            return self
        }
    }

    /// 清空队列中的任务。
    @objc public var empty: () -> SJRunLoopTaskQueue? {
        return { [weak self] in
            guard let self else { return nil }
            self._queue.empty()
            return self
        }
    }

    /// 销毁队列。
    @objc public var destroy: () -> Void {
        return { [weak self] in
            guard let self else { return }
            self._queue.empty()
            self._removeRunLoopObserver()
            SJRunLoopTaskQueue._queues.remove(self.name)
        }
    }

    // MARK: - RunLoop Observer 内部实现

    private func _removeRunLoopObserver() {
        if let obr = _obr {
            CFRunLoopRemoveObserver(_rlr, obr, _mode)
            _obr = nil
        }
    }

    private func _updateObserverRunLoop(_ rlr: CFRunLoop, mode: CFRunLoopMode) {
        if _rlr != rlr || _mode != mode {
            _rlr = rlr
            _mode = mode
            if _obr != nil {
                _removeRunLoopObserver()
                _addRunLoopObserverIfNeeded()
            }
        }
    }

    private func _addRunLoopObserverIfNeeded() {
        guard _obr == nil, _queue.size != 0 else { return }
        let obr = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.beforeWaiting.rawValue, true, 0) { [weak self] _, _ in
            guard let self else { return }
            if self._queue.size == 0 { return }

            if self._countDown > 0 {
                self._countDown -= 1
            } else {
                self._countDown = self._delayNum
                if let task = self._queue.dequeue() as? SJRunLoopTaskHandler {
                    task()
                }
            }
        }
        CFRunLoopAddObserver(_rlr, obr, _mode)
        _obr = obr
    }
}

