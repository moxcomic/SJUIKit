//
//  SJPresentationQueue.swift
//  Pods
//
//  Created by BlueDancer on 2020/5/8.
//
//  由 Objective-C 版本 (SJPresentationQueue.h/.m) 迁移为 Swift。
//

import UIKit
import ObjectiveC.runtime

/// 呈现优先级。
@objc(SJPresentationPriority)
public enum SJPresentationPriority: UInt {
    /// 可抛弃的
    case droppable
    /// 必须呈现的, 优先级高的将优先呈现
    case low
    /// 必须呈现的, 优先级高的将优先呈现
    case normal
    /// 必须呈现的, 优先级高的将优先呈现
    case high
    /// 必须呈现的, 此选项将优先呈现
    case veryHigh
}

/// 可被 `SJPresentationQueue` 呈现的视图协议。
@objc(SJPresentViewProtocol)
public protocol SJPresentViewProtocol: NSObjectProtocol {
    @objc var priority: SJPresentationPriority { get }
    @objc func show(inSourceView source: UIView, dismissedCallback callback: @escaping () -> Void)
}

/// 呈现队列。
///
/// 在 `sourceView` 上呈现 `presentView`, 只有前一个 `presentView` 消失后才会继续后续任务;
/// 若 `sourceView` 释放, 则后续相关任务不会执行。
///
/// 说明: 涉及 UIView 关联对象与视图呈现, 标注 `@MainActor`。
@MainActor
@objc(SJPresentationQueue)
public final class SJPresentationQueue: NSObject {

    @objc public static let shared = SJPresentationQueue()

    private override init() {
        super.init()
    }

    /// 在 `sourceView` 上呈现 `presentView`。
    /// 只有前一个 `presentView` 消失后才会继续后续任务; 若 `sourceView` 释放, 后续相关任务不会执行。
    @objc public static func enqueueToPresent(_ presentView: UIView & SJPresentViewProtocol, sourceView: UIView) {
        shared._enqueueToPresent(presentView, sourceView: sourceView)
    }

    private func _enqueueToPresent(_ presentView: UIView & SJPresentViewProtocol, sourceView: UIView) {
        if sourceView.sjpq_currentPresentView == nil {
            _present(presentView, showInSourceView: sourceView)
        } else {
            if presentView.priority == .droppable {
                return // 抛弃此次任务
            }
            sourceView.sjpq_waitingViews.add(presentView)
            // 升序排序: 优先级高的排在前面, 取出时从末尾取 (lastObject), 等价原版逻辑。
            sourceView.sjpq_waitingViews.sort { v1, v2 in
                guard let p1 = (v1 as? SJPresentViewProtocol)?.priority,
                      let p2 = (v2 as? SJPresentViewProtocol)?.priority else {
                    return .orderedSame
                }
                if p1.rawValue > p2.rawValue { return .orderedAscending }
                if p1.rawValue < p2.rawValue { return .orderedDescending }
                return .orderedSame
            }
        }
    }

    private func _present(_ presentView: (UIView & SJPresentViewProtocol)?, showInSourceView sourceView: UIView?) {
        guard let presentView else { return }
        guard let sourceView else { return }
        sourceView.sjpq_currentPresentView = presentView
        presentView.show(inSourceView: sourceView) { [weak sourceView] in
            guard let sourceView else { return }
            sourceView.sjpq_currentPresentView = nil
            self._present(self._nextViewToPresent(ofSourceView: sourceView), showInSourceView: sourceView)
        }
    }

    private func _nextViewToPresent(ofSourceView sourceView: UIView) -> (UIView & SJPresentViewProtocol)? {
        let last = sourceView.sjpq_waitingViews.lastObject as? (UIView & SJPresentViewProtocol)
        if sourceView.sjpq_waitingViews.count > 0 {
            sourceView.sjpq_waitingViews.removeLastObject()
        }
        return last
    }
}

// MARK: - UIView 关联对象扩展 (等价原 UIView (SJPresentationQueueExtended))

// 仅用作关联对象的唯一 key (取地址用), 不会被写入。
// nonisolated(unsafe): 地址稳定且唯一, 无实际数据竞争。
private nonisolated(unsafe) var kWaitingViewsKey: UInt8 = 0
private nonisolated(unsafe) var kCurrentPresentViewKey: UInt8 = 0

@MainActor
extension UIView {
    /// 等待呈现的视图列表 (按优先级排序)。
    fileprivate var sjpq_waitingViews: NSMutableArray {
        if let m = objc_getAssociatedObject(self, &kWaitingViewsKey) as? NSMutableArray {
            return m
        }
        let m = NSMutableArray()
        objc_setAssociatedObject(self, &kWaitingViewsKey, m, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        return m
    }

    /// 当前正在呈现的视图。
    fileprivate var sjpq_currentPresentView: (UIView & SJPresentViewProtocol)? {
        get {
            return objc_getAssociatedObject(self, &kCurrentPresentViewKey) as? (UIView & SJPresentViewProtocol)
        }
        set {
            objc_setAssociatedObject(self, &kCurrentPresentViewKey, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }
}

