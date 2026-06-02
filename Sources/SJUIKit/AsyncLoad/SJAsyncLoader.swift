//
//  SJAsyncLoader.swift
//  SJUIKit
//
//  Created by 畅三江 on 2018/12/21.
//  Copyright © 2018 changsanjiang@gmail.com. All rights reserved.
//
//  说明:
//  - 本类是 AsyncLoad 模块的核心异步加载器, 行为与 ObjC 版严格等价:
//    在一个全局共享的串行队列 "com.SJUIKit.AsyncLoad" 上执行 loadBlock,
//    然后把结果切回主队列回调 completionHandler。
//  - 为兼容仍是 ObjC 的消费方, 通过 @objc 暴露, 选择器与原始一致:
//    `+[SJAsyncLoader asyncLoadWithBlock:completionHandler:]`。
//  - loadBlock / completionHandler 桥接为 ObjC block, ObjC block 入参在
//    Swift 6 下被视为可跨线程传递(隐式 sending), 因此可直接用 GCD 在
//    后台串行队列执行并切回主线程, 保持与原始 dispatch 语义完全一致。

import Foundation

@objc(SJAsyncLoader)
public final class SJAsyncLoader: NSObject {

    /// 全局共享串行队列, 与 ObjC 版的 dispatch_once 单例语义等价。
    private static let queue = DispatchQueue(label: "com.SJUIKit.AsyncLoad")

    /// 在后台串行队列执行 loadBlock, 在主队列回调 completionHandler。
    /// - Parameters:
    ///   - loadBlock: 在后台线程执行, 返回任意结果(可为 nil)。
    ///   - completionHandler: 在主线程回调, 携带 loadBlock 的返回值。
    @objc(asyncLoadWithBlock:completionHandler:)
    public static func asyncLoad(
        with loadBlock: @escaping () -> Any?,
        completionHandler: @escaping (Any?) -> Void
    ) {
        // 不改变签名(避免把 @Sendable 传染给全部调用方); 用 nonisolated(unsafe) 局部捕获
        // 这两个 ObjC block, 复刻 ObjC 版 dispatch 语义(后台执行 loadBlock, 主线程回调)。
        nonisolated(unsafe) let lb = loadBlock
        nonisolated(unsafe) let ch = completionHandler
        queue.async {
            let result = lb()
            nonisolated(unsafe) let unsafeResult = result
            DispatchQueue.main.async {
                ch(unsafeResult)
            }
        }
    }
}

