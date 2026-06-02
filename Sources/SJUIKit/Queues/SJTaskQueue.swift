//
//  SJTaskQueue.swift
//  Pods
//
//  Created by 畅三江 on 2019/2/28.
//
//  由 Objective-C 版本 (SJTaskQueue.h/.m) 迁移为 Swift。
//

import Foundation

/// 任务处理 block。
public typealias SJTaskHandler = @convention(block) () -> Void

/// 延时任务队列: 每执行一个任务后延迟若干秒再执行下一个。
///
/// 说明:
/// - 选择器/调用形态与原版完全一致 (block 属性链式调用):
///   `SJTaskQueue.queue("name").delay(1.0).enqueue(block).enqueue(block2).empty()`。
/// - 原版依赖 `performSelector:withObject:afterDelay:` 与 `cancelPreviousPerformRequests`,
///   这两者绑定调用线程的 RunLoop; 实际用法均在主线程, 故标注 `@MainActor` 以满足
///   Swift6 严格并发, 同时保持延时调度行为等价。
@MainActor
@objc(SJTaskQueue)
public final class SJTaskQueue: NSObject {

    // MARK: - 全局队列注册表 (主线程隔离, 等价原 _queues / dispatch_once)

    private static var _queues: [String: SJTaskQueue] = [:]

    private static let kSJTaskMainQueue = "com.SJTaskQueue.main"

    /// 获取/创建指定名称的队列 (同名复用)。
    @objc public static var queue: (String) -> SJTaskQueue {
        return { name in
            if let q = _queues[name] {
                return q
            }
            let q = SJTaskQueue(name: name)
            _queues[name] = q
            return q
        }
    }

    /// 主队列 (固定名称复用)。
    @objc public static var main: SJTaskQueue {
        return queue(kSJTaskMainQueue)
    }

    /// 销毁指定名称的队列。
    @objc public static var destroy: (String) -> Void {
        return { name in
            guard !name.isEmpty else { return }
            if let q = _queues[name] {
                q.destroy()
            }
        }
    }

    // MARK: - 实例

    @objc public let name: String

    private let _queue: SJQueue = SJQueue.queue()
    private var _delaySecs: TimeInterval = 0
    private var _isDelaying: Bool = false

    private init(name: String) {
        self.name = name
        super.init()
    }

    deinit {
        // 注意: deinit 不在 MainActor 上下文。这里仅做非隔离清理。
        // 取消 perform 请求与清空队列在 destroy()/empty() 中已处理;
        // 残余任务的释放交由 ARC, 等价于原版 dealloc 调用 [_queue empty]。
        #if DEBUG
        NSLog("%d - -[SJTaskQueue dealloc] %@", #line, name)
        #endif
    }

    /// 队列中待执行任务数。
    @objc public var count: Int {
        return _queue.size
    }

    // MARK: - 链式 block 属性

    /// 每执行一次任务, 延迟多少秒。
    @objc public var delay: (TimeInterval) -> SJTaskQueue? {
        return { [weak self] secs in
            guard let self else { return nil }
            self._delaySecs = secs
            return self
        }
    }

    /// 入队一个任务, 入队后将被自动执行。
    @objc public var enqueue: (@escaping SJTaskHandler) -> SJTaskQueue? {
        return { [weak self] task in
            guard let self else { return nil }
            self._queue.enqueue(task)
            self._performNextTaskIfNeeded()
            return self
        }
    }

    /// 删除队首任务 (该任务不会被执行)。
    @objc public var dequeue: () -> SJTaskQueue? {
        return { [weak self] in
            guard let self else { return nil }
            self._queue.dequeue()
            return self
        }
    }

    /// 清空队列中的任务。
    @objc public var empty: () -> SJTaskQueue? {
        return { [weak self] in
            guard let self else { return nil }
            self._cancelPreviousPerformRequests()
            self._queue.empty()
            return self
        }
    }

    /// 销毁队列。
    @objc public var destroy: () -> Void {
        return { [weak self] in
            guard let self else { return }
            self._cancelPreviousPerformRequests()
            _ = self.empty()
            SJTaskQueue._queues.removeValue(forKey: self.name)
        }
    }

    // MARK: - 内部调度

    private func _performNextTaskIfNeeded() {
        if _isDelaying || _queue.size == 0 { return }
        _isDelaying = true
        let task = _queue.dequeue()
        // 等价原版 performSelector:withObject:afterDelay:, 绑定当前 (主) RunLoop, 可被取消。
        perform(#selector(_performTask(_:)), with: task as AnyObject?, afterDelay: _delaySecs)
    }

    @objc private func _performTask(_ task: AnyObject?) {
        if let handler = task as? SJTaskHandler {
            handler()
        }
        _isDelaying = false
        _performNextTaskIfNeeded()
    }

    private func _cancelPreviousPerformRequests() {
        if _isDelaying {
            NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(_performTask(_:)), object: nil)
            _isDelaying = false
        }
    }
}

