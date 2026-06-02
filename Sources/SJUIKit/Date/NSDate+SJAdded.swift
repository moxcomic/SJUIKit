//
//  NSDate+SJAdded.swift
//  SJUIKit
//
//  Created by 畅三江 on 2018/12/23.
//  Copyright © 2018 changsanjiang@gmail.com. All rights reserved.
//
//  说明: 由原 NSDate+SJAdded.h/.m 转写而来, 行为与 ObjC 版严格等价。
//  - 仍以 `NSDate` 分类(extension)形式存在, 并用 @objc 暴露同名只读属性,
//    保证仍是 ObjC 的消费方(如 SJApplicationInfo)继续以 `date.sj_dd` 等选择器调用。
//  - 各派生属性沿用原实现: 先由共享 DateFormatter 生成基础串
//    "yyyy-MM-dd HH:mm:ss"(默认 locale/时区), 再做与原版完全一致的子串截取,
//    而非各自单独格式化, 以保证字符位置与边界行为一致。

import Foundation

/// 共享日期格式化器的线程安全封装。
///
/// 对应 ObjC 版里 `dispatch_once` + 静态 `NSDateFormatter` 的单例语义:
/// 全局仅创建一个格式化器, 使用默认 locale 与默认时区, 格式固定为
/// "yyyy-MM-dd HH:mm:ss"。`DateFormatter` 非 Sendable 且非线程安全,
/// 因此用 `NSLock` 串行化访问, 满足 Swift6 严格并发零数据竞争。
private final class SJDateAddedFormatter: @unchecked Sendable {
    static let shared = SJDateAddedFormatter()

    private let lock = NSLock()
    private let formatter: DateFormatter

    private init() {
        let f = DateFormatter()
        // 与原 ObjC 实现一致: 不显式设置 locale / timeZone, 使用系统默认值。
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        formatter = f
    }

    /// 在持锁状态下格式化, 返回基础时间串。
    func string(from date: Date) -> String {
        lock.lock()
        defer { lock.unlock() }
        return formatter.string(from: date)
    }
}

extension NSDate {
    /// "yyyy-MM-dd HH:mm:ss", 例如 "2024-06-03 14:30:45"。
    @objc public var sj_yyyy_MM_dd_HH_mm_ss: String {
        SJDateAddedFormatter.shared.string(from: self as Date)
    }

    /// "yyyy-MM-dd HH:mm", 取基础串前 16 个字符。
    @objc public var sj_yyyy_MM_dd_HH_mm: String {
        // 等价于 ObjC 的 [base substringToIndex:16]。
        (sj_yyyy_MM_dd_HH_mm_ss as NSString).substring(to: 16)
    }

    /// "yyyy-MM-dd", 取基础串前 10 个字符。
    @objc public var sj_yyyy_MM_dd: String {
        // 等价于 ObjC 的 [base substringToIndex:10]。
        (sj_yyyy_MM_dd_HH_mm_ss as NSString).substring(to: 10)
    }

    /// "HH:mm:ss", 取基础串第 11 个字符起到末尾。
    @objc public var sj_HH_mm_ss: String {
        // 等价于 ObjC 的 [base substringFromIndex:11]。
        (sj_yyyy_MM_dd_HH_mm_ss as NSString).substring(from: 11)
    }

    /// "yyyy", 年份四位。
    @objc public var sj_yyyy: String {
        // 等价于 ObjC 的 [yyyy_MM_dd substringToIndex:4]。
        (sj_yyyy_MM_dd as NSString).substring(to: 4)
    }

    /// "MM", 月份两位。
    @objc public var sj_MM: String {
        // 等价于 ObjC 的 [yyyy_MM_dd substringWithRange:NSMakeRange(5, 2)]。
        (sj_yyyy_MM_dd as NSString).substring(with: NSRange(location: 5, length: 2))
    }

    /// "dd", 日两位。
    @objc public var sj_dd: String {
        // 等价于 ObjC 的 [yyyy_MM_dd substringWithRange:NSMakeRange(8, 2)]。
        (sj_yyyy_MM_dd as NSString).substring(with: NSRange(location: 8, length: 2))
    }

    /// "HH", 时两位。
    @objc public var sj_HH: String {
        // 等价于 ObjC 的 [HH_mm_ss substringWithRange:NSMakeRange(0, 2)]。
        (sj_HH_mm_ss as NSString).substring(with: NSRange(location: 0, length: 2))
    }

    /// "mm", 分两位。
    @objc public var sj_mm: String {
        // 等价于 ObjC 的 [HH_mm_ss substringWithRange:NSMakeRange(3, 2)]。
        (sj_HH_mm_ss as NSString).substring(with: NSRange(location: 3, length: 2))
    }

    /// "ss", 秒两位。
    @objc public var sj_ss: String {
        // 等价于 ObjC 的 [HH_mm_ss substringWithRange:NSMakeRange(6, 2)]。
        (sj_HH_mm_ss as NSString).substring(with: NSRange(location: 6, length: 2))
    }
}

