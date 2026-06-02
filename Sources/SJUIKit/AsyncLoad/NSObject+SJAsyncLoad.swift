//
//  NSObject+SJAsyncLoad.swift
//  SJUIKit
//
//  Created by 畅三江 on 2018/12/24.
//  Copyright © 2018 changsanjiang@gmail.com. All rights reserved.
//
//  说明:
//  - 通用 KVC 异步加载: 后台计算结果后, 通过 setValue:forKey: 设置到对象上。
//  - 弱引用 self, 对象已释放则不回调, 与 ObjC 版一致。
//  - 选择器保持: `sj_asyncLoad:forKey:` / `sj_asyncLoad:forKey:completionHandler:`。

import Foundation

extension NSObject {

    /// 异步加载并通过 KVC 设置到 key 上(无完成回调)。
    @objc(sj_asyncLoad:forKey:)
    public func sj_asyncLoad(_ loadBlock: (() -> Any?)?, forKey key: String) {
        sj_asyncLoad(loadBlock, forKey: key, completionHandler: nil)
    }

    /// 异步加载并通过 KVC 设置到 key 上, 完成后回调。
    /// - Parameters:
    ///   - loadBlock: 在后台线程执行, 返回要设置的值; 为 nil 时直接返回。
    ///   - key: KVC 键路径。
    ///   - completionHandler: 设置完成后在主线程回调。
    @objc(sj_asyncLoad:forKey:completionHandler:)
    public func sj_asyncLoad(
        _ loadBlock: (() -> Any?)?,
        forKey key: String,
        completionHandler: (() -> Void)?
    ) {
        guard let loadBlock = loadBlock else { return }
        weak var weakSelf = self
        SJAsyncLoader.asyncLoad(with: loadBlock) { result in
            guard let self = weakSelf else { return }
            self.setValue(result, forKey: key)
            completionHandler?()
        }
    }
}

