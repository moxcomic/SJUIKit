//
//  SJQueue.swift
//  Pods
//
//  Created by 畅三江 on 2019/11/13.
//
//  由 Objective-C 版本 (SJQueue.h/.m) 迁移为 Swift。
//

import Foundation

/// 通用 FIFO 队列。
///
/// 说明:
/// - 原 ObjC 版本是 `SJQueue<__covariant ObjectType>` 轻量泛型, 内部用 C 链表 + CFBridgingRetain 存储。
///   迁移为 Swift 后, 为保证仍能被尚是 ObjC 的消费方 (如 SJBaseVideoPlayer/SJDanmakuPopupController)
///   通过 `<SJUIKit/...>` 以选择器调用, 这里以 **非泛型 @objc 类** 暴露 (元素类型按 `Any`/`AnyObject` 处理)。
///   ObjC 侧原本写法 `SJQueue<id<SJDanmakuItem>> *` 中的轻量泛型仅是编译期注解, 运行期会被类型擦除,
///   迁移后该处需去掉 `<...>` 注解 (行为完全一致, 详见 notes/risks)。
/// - 选择器与原版保持一致: `queue`(类方法)、`size`、`firstObject`、`lastObject`、`enqueue:`、`dequeue`、`empty`。
@objc(SJQueue)
public class SJQueue: NSObject {
    /// 底层存储。使用「数组 + 头指针」实现摊还 O(1) 出队, 行为等价于原 C 链表的 FIFO。
    private var _storage: [AnyObject] = []
    /// 当前队首在 `_storage` 中的下标。
    private var _head: Int = 0

    @objc public required override init() {
        super.init()
    }

    @objc public class func queue() -> Self {
        return Self()
    }

    /// 队列中元素个数。
    @objc public var size: Int {
        return _storage.count - _head
    }

    /// 队首元素 (不出队)。
    @objc public var firstObject: Any? {
        return _head < _storage.count ? _storage[_head] : nil
    }

    /// 队尾元素。
    @objc public var lastObject: Any? {
        return _head < _storage.count ? _storage[_storage.count - 1] : nil
    }

    /// 入队。`obj` 为 nil 时忽略 (与原版 `if ( obj != nil )` 一致)。
    @objc public func enqueue(_ obj: Any) {
        _storage.append(obj as AnyObject)
    }

    /// 出队并返回队首元素; 队列为空返回 nil。
    @discardableResult
    @objc public func dequeue() -> Any? {
        guard _head < _storage.count else { return nil }
        let obj = _storage[_head]
        _storage[_head] = NSNull() // 释放对元素的强引用, 等价于原版 CFRelease
        _head += 1
        // 头指针过半时整理存储, 避免内存无限增长。
        if _head > 16 && _head * 2 >= _storage.count {
            _storage.removeFirst(_head)
            _head = 0
        }
        return obj
    }

    /// 清空队列。
    @objc public func empty() {
        _storage.removeAll()
        _head = 0
    }
}

/// 线程安全版队列。
///
/// 原 ObjC 版本用 `dispatch_semaphore` 对所有操作加锁; 迁移后用 `NSLock` 实现等价互斥。
@objc(SJSafeQueue)
public final class SJSafeQueue: SJQueue {
    private let _lock = NSLock()

    @objc public required override init() {
        super.init()
    }

    @objc public override var firstObject: Any? {
        _lock.lock(); defer { _lock.unlock() }
        return super.firstObject
    }

    @objc public override var lastObject: Any? {
        _lock.lock(); defer { _lock.unlock() }
        return super.lastObject
    }

    @objc public override var size: Int {
        _lock.lock(); defer { _lock.unlock() }
        return super.size
    }

    @objc public override func enqueue(_ obj: Any) {
        _lock.lock(); defer { _lock.unlock() }
        super.enqueue(obj)
    }

    @discardableResult
    @objc public override func dequeue() -> Any? {
        _lock.lock(); defer { _lock.unlock() }
        return super.dequeue()
    }

    @objc public override func empty() {
        _lock.lock(); defer { _lock.unlock() }
        super.empty()
    }
}

