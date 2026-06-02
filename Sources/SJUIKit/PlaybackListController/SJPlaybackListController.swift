//
//  SJPlaybackListController.swift
//  SJPlaybackListController
//
//  Created by 蓝舞者 on 2021/6/17.
//  Copyright © 2021 changsanjiang@gmail.com. All rights reserved.
//
//  Swift 6.3 迁移：泛型类无法 @objc，按硬约束用 Swift 原生实现；
//  保留原类名 SJPlaybackListController 及全部方法语义，行为与 ObjC 版严格等价。
//

import Foundation

/// 在指定串行队列上同步执行；若已处于该队列（通过 specific 标记判定）则直接执行，避免 `dispatch_sync` 死锁。
/// 等价于 ObjC 版的 `sj_queue_sync` + `mQueueKey` 重入判定。
private let mQueueKey = DispatchSpecificKey<Void>()

private func sj_queue_sync<T>(_ queue: DispatchQueue, _ block: () -> T) -> T {
    if DispatchQueue.getSpecific(key: mQueueKey) != nil {
        return block()
    } else {
        return queue.sync(execute: block)
    }
}

/// 播放列表控制器
///
/// 对应 ObjC `@interface SJPlaybackListController<ItemType> : NSObject<SJPlaybackListController>`。
/// 泛型 `ItemType` 约束为 `SJPlaybackItem`；内部以队列同步保证线程安全（与 ObjC 完全一致）。
///
/// - Note: 因是泛型类，无法 `@objc` 暴露；仍是 ObjC 的消费方需在迁移时改为 Swift 调用。
/// - Note: ObjC 版同时存在同名协议 `SJPlaybackListController`，但 Swift 类与协议共用命名空间无法同名，
///   故删除同名协议、以本泛型类作为单一权威定义；原协议的接口契约由本类的 `public` 成员等价提供。
public final class SJPlaybackListController<ItemType>: NSObject, SJPlaybackControllerObserver, @unchecked Sendable
where ItemType: SJPlaybackItem {

    // MARK: - ivars（对应 ObjC 实例变量）

    private let _queue: DispatchQueue
    private var _items: [any SJPlaybackItem] = []
    private var _supportedModes: SJPlaybackModeMask = .all
    private var _mode: SJPlaybackMode = .inOrder
    private var _curIndex: Int = NSNotFound

    /// 弱引用观察者集合（对应 ObjC `NSHashTable weakObjectsHashTable`）。
    private var _observers: NSHashTable<AnyObject>?

    private weak var _playbackController: (any SJPlaybackController)?

    // MARK: - init

    /// 对应 ObjC `- initWithPlaybackController:queue:`。
    public init(playbackController: (any SJPlaybackController)?, queue: DispatchQueue) {
        _queue = queue
        super.init()
        // 在队列上打标，供 sj_queue_sync 重入判定（值用任意非 nil 标记，键唯一即可）。
        queue.setSpecific(key: mQueueKey, value: ())
        _playbackController = playbackController
        _playbackController?.registerObserver(self)
        _supportedModes = .all
        _curIndex = NSNotFound
    }

    public var playbackController: (any SJPlaybackController)? { _playbackController }

    // MARK: - observer

    public func registerObserver(_ observer: any SJPlaybackListControllerObserver) {
        sj_queue_sync(_queue) {
            if _observers == nil {
                _observers = NSHashTable<AnyObject>.weakObjects()
            }
            _observers?.add(observer as AnyObject)
        }
    }

    public func removeObserver(_ observer: any SJPlaybackListControllerObserver) {
        sj_queue_sync(_queue) {
            _observers?.remove(observer as AnyObject)
        }
    }

    // MARK: - items

    public var numberOfItems: Int {
        sj_queue_sync(_queue) { _items.count }
    }

    public func item(at index: Int) -> (any SJPlaybackItem)? {
        sj_queue_sync(_queue) { _itemAtIndex(index) }
    }

    public func index(of item: any SJPlaybackItem) -> Int {
        sj_queue_sync(_queue) { _indexOfItem(item) }
    }

    /// 向列表中添加单个播放项目
    public func addItem(_ item: any SJPlaybackItem) {
        addItems(from: [item])
    }

    /// 向列表中添加多个播放项目
    public func addItems(from items: [any SJPlaybackItem]) {
        guard !items.isEmpty else { return }
        sj_queue_sync(_queue) {
            for item in items {
                _addItem(item)
            }
            _notifyObserversItemListDidUpdate()
        }
    }

    /// 添加到下一个播放
    public func insertItemToNextPlay(_ item: any SJPlaybackItem) {
        sj_queue_sync(_queue) {
            _insertItemToNextPlay(item)
            _notifyObserversItemListDidUpdate()
        }
    }

    /// 替换列表
    public func replaceItems(from items: [any SJPlaybackItem]) {
        if items.isEmpty {
            removeAllItems()
            return
        }
        sj_queue_sync(_queue) {
            _replaceItems(from: items)
            _stopIfNeeded() // 如果当前播放的 item 不存在就 stop
            _notifyObserversItemListDidUpdate()
        }
    }

    public func replaceItem(at index: Int, with item: any SJPlaybackItem) {
        sj_queue_sync(_queue) {
            _replaceItem(at: index, with: item)
            _stopIfNeeded() // 如果当前播放的 item 不存在就 stop
            _notifyObserversItemListDidUpdate()
        }
    }

    public func removeAllItems() {
        sj_queue_sync(_queue) {
            _removeAllItems()
            _stopIfNeeded()
            _notifyObserversItemListDidUpdate()
        }
    }

    public func removeItem(at index: Int) {
        sj_queue_sync(_queue) {
            _removeItemAtIndex(index)
            _playOrStopIfNeeded()
            _notifyObserversItemListDidUpdate()
        }
    }

    public func enumerateItemsUsingBlock(_ block: (_ item: any SJPlaybackItem, _ index: Int, _ stop: inout Bool) -> Void) {
        sj_queue_sync(_queue) {
            // 复制一份再遍历（对应 ObjC `_items.copy`）
            let snapshot = _items
            var stop = false
            for (idx, obj) in snapshot.enumerated() {
                block(obj, idx, &stop)
                if stop { break }
            }
        }
    }

    // MARK: - playback mode

    public var mode: SJPlaybackMode {
        sj_queue_sync(_queue) { _mode }
    }

    public var supportedModes: SJPlaybackModeMask {
        get {
            sj_queue_sync(_queue) { _supportedModes }
        }
        set {
            assert(newValue.rawValue != 0)
            assert(newValue.rawValue <= SJPlaybackModeMask.all.rawValue)
            sj_queue_sync(_queue) {
                _supportedModes = newValue
            }
        }
    }

    public func `switch`(to mode: SJPlaybackMode) {
        sj_queue_sync(_queue) {
            if _isModeSupported(mode) {
                _switch(to: mode)
            }
        }
    }

    public func switchMode() {
        sj_queue_sync(_queue) {
            var mode = _mode
            // 仅支持当前唯一模式时不切换
            if _supportedModes.rawValue == (1 << mode.rawValue) { return }

            repeat {
                mode = SJPlaybackMode(rawValue: (mode.rawValue + 1) % 3)!
            } while !_isModeSupported(mode)
            _switch(to: mode)
        }
    }

    // MARK: - playback control

    public var curIndex: Int {
        sj_queue_sync(_queue) { _curIndex }
    }

    public func playItem(at index: Int) {
        sj_queue_sync(_queue) {
            _playItemAtIndex(index)
        }
    }

    public func playCurrentItem() {
        sj_queue_sync(_queue) {
            _playItemAtIndex(_curIndex)
        }
    }

    public func playNextItem() {
        sj_queue_sync(_queue) {
            _playNextItem()
        }
    }

    public func playPreviousItem() {
        sj_queue_sync(_queue) {
            _playPreviousItem()
        }
    }

    // MARK: - SJPlaybackControllerObserver

    public func playbackControllerDidFinishPlaying(_ controller: any SJPlaybackController) {
        sj_queue_sync(_queue) {
            if _items.isEmpty { return }

            if _mode == .repeatOne {
                _replay()
                return
            }

            _playNextItem()
        }
    }

    // MARK: - private

    private func _notifyObserversItemListDidUpdate() {
        _enumerateObserversUsingBlock { observer, _, _ in
            observer.itemListDidUpdate(for: self)
        }
    }

    private func _isSafeIndexForGetting(_ index: Int) -> Bool {
        return index >= 0 && index < _items.count
    }

    private func _isSafeIndexForInserting(_ index: Int) -> Bool {
        return index >= 0 && index <= _items.count
    }

    private func _itemAtIndex(_ index: Int) -> (any SJPlaybackItem)? {
        return _isSafeIndexForGetting(index) ? _items[index] : nil
    }

    private func _indexOfItem(_ item: (any SJPlaybackItem)?) -> Int {
        if let item = item {
            for i in 0..<_items.count {
                if _items[i].isEqual(toPlaybackItem: item) {
                    return i
                }
            }
        }
        return NSNotFound
    }

    private func _enumerateObserversUsingBlock(_ block: (_ observer: any SJPlaybackListControllerObserver, _ index: Int, _ stop: inout Bool) -> Void) {
        guard let observers = _observers, observers.count != 0 else { return }
        // 对应 ObjC `NSAllHashTableObjects(_observers)`，取强引用快照后遍历
        let all = observers.allObjects
        var stop = false
        for (idx, obj) in all.enumerated() {
            guard let observer = obj as? any SJPlaybackListControllerObserver else { continue }
            block(observer, idx, &stop)
            if stop { break }
        }
    }

    private func _addItem(_ item: any SJPlaybackItem) {
        // 如果为 curItem, 则 return
        if let cur = _itemAtIndex(_curIndex), cur.isEqual(toPlaybackItem: item) { return }
        _removeItem(item)
        _items.append(item)

        // 添加新的 item 时, 将索引自动置位 0
        if _curIndex == NSNotFound {
            _curIndex = 0
        }
    }

    private func _insertItemToNextPlay(_ item: any SJPlaybackItem) {
        if let cur = _itemAtIndex(_curIndex), cur.isEqual(toPlaybackItem: item) { return }

        if _items.isEmpty {
            _items.append(item)
            _curIndex = 0
        } else {
            _removeItem(item)
            _items.insert(item, at: _curIndex + 1)
        }
    }

    private func _replaceItems(from items: [any SJPlaybackItem]) {
        let curItem = _itemAtIndex(_curIndex)
        _removeAllItems()
        if items.isEmpty { return }
        for item in items {
            _addItem(item)
        }
        let newIndex = _indexOfItem(curItem)
        if newIndex != NSNotFound {
            _curIndex = newIndex
        }
    }

    private func _replaceItem(at index: Int, with item: any SJPlaybackItem) {
        if !_isSafeIndexForGetting(index) { return }
        _items[index] = item
        if index == _curIndex {
            let cur = _itemAtIndex(_curIndex)
            let curMatchesPlaying = cur != nil && _playbackController?.currentItem != nil
                && cur!.isEqual(toPlaybackItem: _playbackController!.currentItem!)
            if !curMatchesPlaying {
                _playbackController?.stop()
            }
        }
    }

    private func _removeItem(_ item: any SJPlaybackItem) {
        _removeItemAtIndex(_indexOfItem(item))
    }

    private func _removeItemAtIndex(_ index: Int) {
        if index != NSNotFound {
            _items.remove(at: index)
            // 删除时, 维护 curIndex
            if index < _curIndex {
                _curIndex -= 1
            }
        }
    }

    private func _removeAllItems() {
        _items.removeAll()
        _curIndex = NSNotFound
    }

    // MARK: - mode

    private func _isModeSupported(_ mode: SJPlaybackMode) -> Bool {
        return (SJPlaybackModeMask(rawValue: 1 << mode.rawValue).rawValue & _supportedModes.rawValue) != 0
    }

    private func _switch(to mode: SJPlaybackMode) {
        if mode != _mode {
            _mode = mode
            DispatchQueue.main.async {
                self._enumerateObserversUsingBlock { observer, _, _ in
                    observer.playbackListController(self, modeDidChange: mode)
                }
            }
        }
    }

    // MARK: - playback helpers

    private func _shufflePlay() {
        let count = _items.count
        if count == 0 { return }

        if count == 1 {
            _playItemAtIndex(0)
            return
        }

        var nextIdx = 0
        repeat {
            nextIdx = Int(arc4random()) % count
        } while nextIdx == _curIndex
        _playItemAtIndex(nextIdx)
    }

    private func _playItemAtIndex(_ index: Int) {
        let item: (any SJPlaybackItem)? = _isSafeIndexForGetting(index) ? _items[index] : nil
        guard let item = item else { return }
        _curIndex = index
        _playbackController?.play(with: item)
    }

    private func _replay() {
        _playbackController?.replay()
    }

    private func _playNextItem() {
        if _mode == .shuffle {
            _shufflePlay()
            return
        }

        let count = _items.count
        if count == 0 { return }

        if count == 1 {
            let item = _itemAtIndex(0)
            if let cur = _playbackController?.currentItem, let item = item, cur.isEqual(toPlaybackItem: item) {
                _replay()
            } else {
                _playItemAtIndex(0)
            }
            return
        }

        var nextIdx = _curIndex + 1
        if nextIdx == count {
            nextIdx = 0
        }
        _playItemAtIndex(nextIdx)
    }

    private func _playPreviousItem() {
        if _mode == .shuffle {
            _shufflePlay()
            return
        }

        let count = _items.count
        if count == 0 { return }

        if count == 1 {
            let item = _itemAtIndex(0)
            if let cur = _playbackController?.currentItem, let item = item, cur.isEqual(toPlaybackItem: item) {
                _replay()
            } else {
                _playItemAtIndex(0)
            }
            return
        }

        var previousIdx = _curIndex - 1
        if previousIdx == -1 {
            previousIdx = count - 1
        }
        _playItemAtIndex(previousIdx)
    }

    private func _stopIfNeeded() {
        let cur = _itemAtIndex(_curIndex)
        let matchesPlaying = cur != nil && _playbackController?.currentItem != nil
            && cur!.isEqual(toPlaybackItem: _playbackController!.currentItem!)
        if _curIndex == NSNotFound || !matchesPlaying {
            // clean currentItem for controller
            _playbackController?.stop()
        }
    }

    private func _playOrStopIfNeeded() {
        let cur = _itemAtIndex(_curIndex)
        let matchesPlaying = cur != nil && _playbackController?.currentItem != nil
            && cur!.isEqual(toPlaybackItem: _playbackController!.currentItem!)
        if _curIndex != NSNotFound && !matchesPlaying {
            let isPaused = _playbackController?.isPaused ?? true
            // `clean currentItem for controller` or `play new item if controller before is playing`
            if isPaused {
                _playbackController?.stop()
            } else {
                _playItemAtIndex(_curIndex)
            }
        }
    }
}

