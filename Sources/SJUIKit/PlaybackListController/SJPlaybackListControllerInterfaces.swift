//
//  SJPlaybackListControllerInterfaces.swift
//  SJPlaybackListController
//
//  Created by 蓝舞者 on 2021/6/17.
//  Copyright © 2021 changsanjiang@gmail.com. All rights reserved.
//
//  Swift 6.3 迁移：保留原 ObjC 协议名与方法选择器，行为与 ObjC 版严格等价。
//

import Foundation

// MARK: - SJPlaybackItem

/// 播放项目
///
/// 对应 ObjC `@protocol SJPlaybackItem <NSObject>`。
/// 由 ObjC 消费方（如 Example 中的 `SJAssetItem : NSObject<SJPlaybackItem>`）适配，故标 `@objc` 保持选择器 `isEqualToPlaybackItem:` 一致。
@objc public protocol SJPlaybackItem: NSObjectProtocol {
    /// 判定两个播放项目是否相等（语义同 ObjC `- (BOOL)isEqualToPlaybackItem:`）。
    @objc func isEqual(toPlaybackItem item: any SJPlaybackItem) -> Bool
}

// MARK: - SJPlaybackController

/// 播放控制器（由播放器侧实现，供列表控制器驱动）
///
/// 对应 ObjC `@protocol SJPlaybackController <NSObject>`。
/// 由 ObjC 消费方（如 Example 中 `SJBaseVideoPlayer (ListPrivate)<SJPlaybackController>`）适配，故标 `@objc`。
@objc public protocol SJPlaybackController: NSObjectProtocol {
    @objc var isPaused: Bool { get }
    @objc var currentItem: (any SJPlaybackItem)? { get }
    @objc func play(with item: any SJPlaybackItem)
    @objc func replay()
    @objc func stop()

    @objc func registerObserver(_ observer: any SJPlaybackControllerObserver)
    @objc func removeObserver(_ observer: any SJPlaybackControllerObserver)
}

/// 播放控制器观察者
///
/// 对应 ObjC `@protocol SJPlaybackControllerObserver <NSObject>`（含 `@optional`）。
/// 标 `@objc` 以便 ObjC 侧适配，`optional` 对应 ObjC `@optional`。
@objc public protocol SJPlaybackControllerObserver: NSObjectProtocol {
    /// 当前项目播放结束（对应 ObjC `playbackControllerDidFinishPlaying:`）。
    @objc optional func playbackControllerDidFinishPlaying(_ controller: any SJPlaybackController)
}

// MARK: - SJPlaybackListController

/// 播放列表控制器接口
///
/// 对应 ObjC `@protocol SJPlaybackListController <NSObject>`。
///
/// - Note: ObjC 中类 `SJPlaybackListController<ItemType>` 与同名协议 `SJPlaybackListController`
///   分处类/协议两个命名空间，故可同名。Swift 类与协议共用同一命名空间，无法同名，
///   会触发 "invalid redeclaration / ambiguous"。因唯一实现即泛型类 `SJPlaybackListController`
///   （见 `SJPlaybackListController.swift`），此处保留该泛型类作为单一权威定义，删除同名协议；
///   协议原承载的接口契约由该泛型类的 `public` 成员直接提供，行为与 ObjC 版严格等价。

/// 播放列表控制器观察者
///
/// 对应 ObjC `@protocol SJPlaybackListControllerObserver <NSObject>`（含 `@optional`）。
/// 整个协议用 Swift 原生表达；`@optional` 语义用「协议默认空实现」等价提供
/// （调用方无需判断 respondsToSelector）。
///
/// - Note: 回调中的 `controller` 参数对应 ObjC `id<SJPlaybackListController>`。由于其唯一来源
///   是泛型类 `SJPlaybackListController<ItemType>`（无法在非泛型协议方法里命名带类型参数的具体类型），
///   此处以 `AnyObject` 承载该控制器引用，与 ObjC 传递对象引用的语义一致。
public protocol SJPlaybackListControllerObserver: AnyObject {
    /// 播放模式发生变化（对应 ObjC `playbackListController:modeDidChange:`）。
    func playbackListController(_ controller: AnyObject, modeDidChange mode: SJPlaybackMode)
    /// 列表内容发生更新（对应 ObjC `itemListDidUpdateForPlaybackListController:`）。
    func itemListDidUpdate(for controller: AnyObject)
}

/// `@optional` 等价：默认空实现，模拟 ObjC `respondsToSelector:` 为否时不调用的行为。
public extension SJPlaybackListControllerObserver {
    func playbackListController(_ controller: AnyObject, modeDidChange mode: SJPlaybackMode) {}
    func itemListDidUpdate(for controller: AnyObject) {}
}

