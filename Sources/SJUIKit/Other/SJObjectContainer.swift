//
//  SJObjectContainer.swift
//  SJUIKit
//
//  Created by 畅三江 on 2018/12/14.
//  Copyright © 2018 changsanjiang@gmail.com. All rights reserved.
//
//  说明: 由原 Objective-C 文件 SJObjectContainer.h / .m 转换而来, 行为与 ObjC 版严格等价。
//

import UIKit

/// 以 flag 为标识的对象容器。
///
/// 含 UIImage 等 UIKit 类型 (经 SJFlagObject.image), 整体标注 @MainActor 以满足 Swift6 严格并发。
@objc(SJObjectContainer)
@MainActor
public final class SJObjectContainer: NSObject {

    private var _flags: [SJFlagObject] = []

    public override init() {
        super.init()
    }

    /// 当前所有 flag 对象。
    @objc public var flags: [SJFlagObject] {
        return _flags
    }

    @objc public var count: Int {
        return _flags.count
    }

    @objc public func addFlag(_ flagObject: SJFlagObject?) {
        guard let flagObject = flagObject else { return }
        _flags.append(flagObject)
    }

    @objc public func removeFlag(_ flag: Int) {
        let idx = indexForFlag(flag)
        if idx == NSNotFound { return }
        _flags.remove(at: idx)
    }

    @objc public func object(forFlag flag: Int) -> SJFlagObject? {
        for obj in _flags where obj.flag == flag {
            return obj
        }
        return nil
    }

    /// 注意: 此处保留原 ObjC 实现的越界判断 `idx > count` (而非 `>=`)。
    /// 原版当 idx == count 时未被该判断拦截, 会走到下标访问。Swift 下标越界会崩溃,
    /// 与原版下标越界同样抛异常 (NSRangeException) 的行为一致, 故行为严格等价。
    @objc public func object(at idx: Int) -> SJFlagObject? {
        if idx < 0 { return nil }
        if idx > _flags.count { return nil }
        return _flags[idx]
    }

    @objc public func flagOfObject(at idx: Int) -> Int {
        return object(at: idx)?.flag ?? 0
    }

    @objc public func indexForFlag(_ flag: Int) -> Int {
        for i in 0..<_flags.count where _flags[i].flag == flag {
            return i
        }
        return NSNotFound
    }

    @objc public func index(of object: SJFlagObject?) -> Int {
        guard let object = object else { return NSNotFound }
        if let idx = _flags.firstIndex(where: { $0 === object }) {
            return idx
        }
        return NSNotFound
    }

    @objc public func removeAllObjects() {
        _flags.removeAll()
    }
}

/// flag 包装对象。
///
/// 原 ObjC 中 `image` / `title` / `extra` 是分类 `SJFlagObject (Extra)` 中的可读写属性,
/// Swift 合并到同一个类里 (单 module 内无需分类), 选择器与原版一致。
/// 含 UIImage, 整体标注 @MainActor。
@objc(SJFlagObject)
@MainActor
public final class SJFlagObject: NSObject {

    @objc public let flag: Int

    @objc public init(flag: Int) {
        self.flag = flag
        super.init()
    }

    // 原 ObjC: `- (instancetype)init NS_UNAVAILABLE;` / `+ (instancetype)new NS_UNAVAILABLE;`
    // Swift 中 init(flag:) 为唯一指定初始化器, 默认 init 不可用, 与原版语义一致。

    // MARK: Extra (对应原 ObjC 分类 SJFlagObject (Extra))

    /// 原 ObjC 类型为 `id`, 这里用 `Any?`。
    /// 注意: `Any?` 无法直接 @objc 暴露; 改用 `@objc title: Any?` 在桥接时表现为 `id`。
    @objc public var title: Any?
    @objc public var image: UIImage?
    @objc public var extra: Any?
}

