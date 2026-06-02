//
//  SJResidentThread.swift
//  Pods
//
//  Created by 畅三江 on 2019/4/14.
//
//  说明: 由 ObjC 版 SJResidentThread.h/.m 转换而来, 行为与原实现严格等价。
//  作用: 提供一条带 RunLoop 的常驻后台线程, 外部通过 performBlock(_:) 把任务
//        投递到该线程上串行执行 (供 Queues 模块的 SJRunLoopTaskQueue 等使用)。
//

import Foundation

/// 闭包盒子。
///
/// 原 ObjC 实现通过 `performSelector:onThread:withObject:waitUntilDone:NO` 把 block
/// 直接投递到常驻线程执行 —— 闭包本身并不要求是 `Sendable`。为在 Swift 6 严格并发下
/// 精确保留这一行为 (把任意闭包搬运到目标线程执行), 用一个非 Sendable 的引用类型盒子
/// 承载闭包, 并以 `@unchecked Sendable` 标注: 这里的跨线程搬运是受控的 (盒子创建后只
/// 在常驻线程上被读取并执行一次, 不存在并发访问), 与 ObjC 版语义一致。
private final class SJResidentThreadBlockBox: NSObject, @unchecked Sendable {
    let block: () -> Void
    init(_ block: @escaping () -> Void) {
        self.block = block
    }
}

/// 常驻线程。
///
/// 每个实例持有一条独立的 NSThread, 线程上跑一个长期阻塞的 RunLoop, 因此线程不会退出,
/// 可反复接收并执行投递过来的任务。实例可在任意线程创建与调用 (内部依赖 NSThread 的
/// `perform(_:on:...)` 做线程间投递, 本身是线程安全的), 故标注为 `@unchecked Sendable`。
@objc(SJResidentThread)
public final class SJResidentThread: NSObject, @unchecked Sendable {

    /// 常驻的后台线程。
    private let thread: Thread

    @objc
    public override init() {
        // 对应 ObjC: [[NSThread alloc] initWithTarget:[self class] selector:@selector(_run) object:nil]
        // 使用类方法作为入口, 避免线程持有 self 造成的循环引用 (与原实现一致)。
        thread = Thread(target: SJResidentThread.self, selector: #selector(SJResidentThread._run), object: nil)
        thread.qualityOfService = .userInteractive
        super.init()
        thread.start()
    }

    /// 线程入口: 配置线程名并启动一个永不自然结束的 RunLoop。
    ///
    /// 通过添加一个空的 RunLoopSource 让 RunLoop 有输入源从而保持运行, 然后以极大的超时
    /// 时间运行, 使线程常驻。与 ObjC 版 `_run` 逐行等价。
    @objc
    private static func _run() {
        #if SJMAC
        print("--begin--")
        #endif
        autoreleasepool {
            let thread = Thread.current
            thread.name = "com.SJUIKit.SJResidentThread"
            let rl = CFRunLoopGetCurrent()
            var context = CFRunLoopSourceContext()
            let source = CFRunLoopSourceCreate(kCFAllocatorDefault, 0, &context)
            CFRunLoopAddSource(rl, source, CFRunLoopMode.defaultMode)
            // CFRunLoopSourceCreate 返回 +1 引用, 加入 RunLoop 后释放本地引用 (对应 CFRelease)。
            // Swift ARC 会在 source 离开作用域时释放, 但 RunLoop 仍持有它, 与原 CFRelease 行为一致。
            CFRunLoopRunInMode(CFRunLoopMode.defaultMode, 1.0e10, false)
        }
        #if SJMAC
        print("--end--")
        #endif
    }

    /// 在常驻线程上异步执行 (不等待完成)。
    ///
    /// 对应 ObjC: `- (void)performBlock:(void(^)(void))block`。
    /// 选择器名保持为 `performBlock:`, 供同 module 的 ObjC/Swift 消费方调用。
    @objc(performBlock:)
    public func performBlock(_ block: @escaping () -> Void) {
        let box = SJResidentThreadBlockBox(block)
        perform(#selector(_performBlockOnResidentThread(_:)), on: thread, with: box, waitUntilDone: false)
    }

    /// 在常驻线程上拆包并执行闭包。对应 ObjC 的 `_performBlockOnResidentThread:`。
    @objc
    private func _performBlockOnResidentThread(_ box: SJResidentThreadBlockBox) {
        box.block()
    }

    /// 停止常驻线程的 RunLoop, 使其退出。对应 ObjC 的 `_stop`。
    @objc
    private func _stop() {
        CFRunLoopStop(CFRunLoopGetCurrent())
    }

    deinit {
        // 对应 ObjC dealloc: 同步停止 RunLoop (waitUntilDone:YES), 确保线程在实例销毁后退出。
        perform(#selector(_stop), on: thread, with: nil, waitUntilDone: true)
    }
}

