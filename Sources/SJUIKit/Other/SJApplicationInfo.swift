//
//  SJApplicationInfo.swift
//  SJUIKit
//
//  Created by 畅三江 on 2018/12/23.
//  Copyright © 2018 changsanjiang@gmail.com. All rights reserved.
//
//  说明: 由原 Objective-C 文件 SJApplicationInfo.h / .m 转换而来, 行为与 ObjC 版严格等价。
//

import UIKit
import Darwin  // 提供 uname / utsname (等价于 ObjC 的 <sys/utsname.h>)

/// 应用信息协议 (对应原 ObjC 的 @protocol SJApplicationInfo)
///
/// 注意: 原 ObjC 中协议与类同名 (`SJApplicationInfo`)。Swift 不允许协议和类同名,
/// 故协议改名为 `SJApplicationInfoProtocol`; 类仍保留原名 `SJApplicationInfo` 并以
/// `@objc(SJApplicationInfo)` 暴露给 ObjC 消费方, 保证选择器/类名与原版一致。
@objc(SJApplicationInfoProtocol)
@MainActor
public protocol SJApplicationInfoProtocol: NSObjectProtocol {
    /// 当前最顶部的视图控制器
    @objc var topViewController: UIViewController? { get }

    /// 是否是今天首次启动
    @objc var isFirstLaunchedAtToday: Bool { get }

    @objc var machineModel: String { get }
    @objc var version: String { get }
    @objc var systemVersion: String { get }
}

/// 应用信息 (单例)
///
/// 因涉及 UIApplication / UIViewController 等 UIKit 主线程类型, 整体标注 @MainActor。
@objc(SJApplicationInfo)
@MainActor
public final class SJApplicationInfo: NSObject, SJApplicationInfoProtocol {

    // MARK: 单例

    private static let _shared = SJApplicationInfo()

    @objc public static func shared() -> SJApplicationInfo {
        return _shared
    }

    // MARK: 通知 token

    private nonisolated(unsafe) var _applicationWillTerminateToken: (any NSObjectProtocol)?

    // MARK: 缓存 (对应原 ObjC 的 dispatch_once 静态缓存)

    private var _machineModel: String?
    private var _version: String?
    private var _systemVersion: String?

    // MARK: 生命周期

    private override init() {
        super.init()
        // 监听 App 即将终止, 在终止前刷新"今日首次启动"的记录。
        _applicationWillTerminateToken = NotificationCenter.default.addObserver(
            forName: UIApplication.willTerminateNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            // addObserver 的回调在发布通知的线程触发; UIApplicationWillTerminate 由主线程发布,
            // 这里访问 @MainActor 隔离的方法, 用 MainActor.assumeIsolated 保证编译期并发安全。
            MainActor.assumeIsolated {
                self?._update_isFirstLaunchedAtTodayState()
            }
        }
    }

    deinit {
        if let token = _applicationWillTerminateToken {
            NotificationCenter.default.removeObserver(token)
        }
    }

    // MARK: SJApplicationInfoProtocol

    /// 用于 NSUserDefaults 存储的 key。原 ObjC 使用 `NSStringFromSelector(_cmd)` 即
    /// 方法名 "isFirstLaunchedAtToday" 作为 key, 这里硬编码相同字符串保持兼容。
    private static let isFirstLaunchedAtTodayKey = "isFirstLaunchedAtToday"

    @objc public var isFirstLaunchedAtToday: Bool {
        let key = SJApplicationInfo.isFirstLaunchedAtTodayKey
        let recordStr = UserDefaults.standard.string(forKey: key)
        let currentStr = SJApplicationInfo._currentDayString()
        return recordStr == nil || (recordStr != currentStr)
    }

    private func _update_isFirstLaunchedAtTodayState() {
        let key = SJApplicationInfo.isFirstLaunchedAtTodayKey
        let currentStr = SJApplicationInfo._currentDayString()
        UserDefaults.standard.setValue(currentStr, forKey: key)
    }

    /// 等价于原 ObjC 的 `NSDate.date.sj_dd` (取当天的 "dd" 字符串)。
    /// Date 模块单独转换, 为避免对其 Swift 签名的耦合, 此处自包含地用同样的格式计算。
    private static func _currentDayString() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "dd"
        return formatter.string(from: Date())
    }

    @objc public var topViewController: UIViewController? {
        var vc: UIViewController? = SJApplicationInfo._keyWindowRootViewController()
        while vc is UINavigationController ||
              vc is UITabBarController ||
              vc?.presentedViewController != nil {
            if let nav = vc as? UINavigationController {
                vc = nav.topViewController
            }
            if let tab = vc as? UITabBarController {
                vc = tab.selectedViewController
            }
            while let presented = vc?.presentedViewController {
                vc = presented
            }
        }
        return vc
    }

    /// 等价于原 ObjC 的 `UIApplication.sharedApplication.keyWindow.rootViewController`。
    /// iOS 15 下 `keyWindow` 已弃用, 改用前台活动场景中的 keyWindow 来获取 rootViewController,
    /// 语义与原版保持一致 (取当前 key window 的根控制器)。
    private static func _keyWindowRootViewController() -> UIViewController? {
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
        if let keyWindow = windows.first(where: { $0.isKeyWindow }) {
            return keyWindow.rootViewController
        }
        return windows.first?.rootViewController
    }

    @objc public var machineModel: String {
        if let cached = _machineModel { return cached }
        var systemInfo = utsname()
        uname(&systemInfo)
        let machine = SJApplicationInfo._machineString(from: &systemInfo)

        let model: String
        if machine.range(of: "iPhone") != nil {
            model = SJApplicationInfo._iPhonePlatform(machine)
        } else if machine.range(of: "iPad") != nil {
            model = SJApplicationInfo._iPadPlatform(machine)
        } else if machine.range(of: "iPod") != nil {
            model = SJApplicationInfo._iPodPlatform(machine)
        } else if machine == "i386" || machine == "x86_64" {
            model = "Simulator"
        } else {
            model = "Unknown iOS Device"
        }
        _machineModel = model
        return model
    }

    @objc public var version: String {
        if let cached = _version { return cached }
        // 原 ObjC 直接取值, 类型为 NSString*; 取不到时为 nil。这里保持非可选返回类型,
        // 取不到时回退为空串, 行为上等价于"无版本信息"。
        let v = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? ""
        _version = v
        return v
    }

    @objc public var systemVersion: String {
        if let cached = _systemVersion { return cached }
        let v = UIDevice.current.systemVersion
        _systemVersion = v
        return v
    }

    // MARK: 设备型号解析

    /// 把 utsname.machine (C 字符数组) 转为 String, 等价于 ObjC 的
    /// `[NSString stringWithCString:systemInfo.machine encoding:NSUTF8StringEncoding]`。
    private static func _machineString(from systemInfo: inout utsname) -> String {
        return withUnsafePointer(to: &systemInfo.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: 1) {
                String(cString: $0)
            }
        }
    }

    // iPhone 设备
    private static func _iPhonePlatform(_ platform: String) -> String {
        switch platform {
        case "iPhone1,1":   return "iPhone 2G"
        case "iPhone1,2":   return "iPhone 3G"
        case "iPhone2,1":   return "iPhone 3GS"
        case "iPhone3,1":   return "iPhone 4"
        case "iPhone3,2":   return "iPhone 4"
        case "iPhone3,3":   return "iPhone 4"
        case "iPhone4,1":   return "iPhone 4S"
        case "iPhone5,1":   return "iPhone 5"
        case "iPhone5,2":   return "iPhone 5"
        case "iPhone5,3":   return "iPhone 5c"
        case "iPhone5,4":   return "iPhone 5c"
        case "iPhone6,1":   return "iPhone 5s"
        case "iPhone6,2":   return "iPhone 5s"
        case "iPhone7,2":   return "iPhone 6"
        case "iPhone7,1":   return "iPhone 6 Plus"
        case "iPhone8,1":   return "iPhone 6s"
        case "iPhone8,2":   return "iPhone 6s Plus"
        case "iPhone8,4":   return "iPhone SE"
        case "iPhone9,1":   return "iPhone 7"
        case "iPhone9,3":   return "iPhone 7"
        case "iPhone9,2":   return "iPhone 7 Plus"
        case "iPhone9,4":   return "iPhone 7 Plus"
        case "iPhone10,1":  return "iPhone 8"
        case "iPhone10,4":  return "iPhone 8"
        case "iPhone10,2":  return "iPhone 8 Plus"
        case "iPhone10,5":  return "iPhone 8 Plus"
        case "iPhone10,3":  return "iPhone X"
        case "iPhone10,6":  return "iPhone X"
        // 2018年10月发布:
        case "iPhone11,8":  return "iPhone XR"
        case "iPhone11,2":  return "iPhone XS"
        case "iPhone11,4":  return "iPhone XS Max"
        case "iPhone11,6":  return "iPhone XS Max"
        default:            return "Unknown iPhone"
        }
    }

    // iPad 设备
    private static func _iPadPlatform(_ platform: String) -> String {
        switch platform {
        case "iPad1,1":   return "iPad"
        case "iPad1,2":   return "iPad 3G"
        case "iPad2,1":   return "iPad 2 (WiFi)"
        case "iPad2,2":   return "iPad 2"
        case "iPad2,3":   return "iPad 2 (CDMA)"
        case "iPad2,4":   return "iPad 2"
        case "iPad2,5":   return "iPad Mini (WiFi)"
        case "iPad2,6":   return "iPad Mini"
        case "iPad2,7":   return "iPad Mini (GSM+CDMA)"
        case "iPad3,1":   return "iPad 3 (WiFi)"
        case "iPad3,2":   return "iPad 3 (GSM+CDMA)"
        case "iPad3,3":   return "iPad 3"
        case "iPad3,4":   return "iPad 4 (WiFi)"
        case "iPad3,5":   return "iPad 4"
        case "iPad3,6":   return "iPad 4 (GSM+CDMA)"
        case "iPad4,1":   return "iPad Air (WiFi)"
        case "iPad4,2":   return "iPad Air (Cellular)"
        case "iPad4,4":   return "iPad Mini 2 (WiFi)"
        case "iPad4,5":   return "iPad Mini 2 (Cellular)"
        case "iPad4,6":   return "iPad Mini 2"
        case "iPad4,7":   return "iPad Mini 3"
        case "iPad4,8":   return "iPad Mini 3"
        case "iPad4,9":   return "iPad Mini 3"
        case "iPad5,1":   return "iPad Mini 4 (WiFi)"
        case "iPad5,2":   return "iPad Mini 4 (LTE)"
        case "iPad5,3":   return "iPad Air 2"
        case "iPad5,4":   return "iPad Air 2"
        case "iPad6,3":   return "iPad Pro 9.7"
        case "iPad6,4":   return "iPad Pro 9.7"
        case "iPad6,7":   return "iPad Pro 12.9"
        case "iPad6,8":   return "iPad Pro 12.9"
        case "iPad6,11":  return "iPad 5 (WiFi)"
        case "iPad6,12":  return "iPad 5 (Cellular)"
        case "iPad7,1":   return "iPad Pro 12.9 inch 2nd gen (WiFi)"
        case "iPad7,2":   return "iPad Pro 12.9 inch 2nd gen (Cellular)"
        case "iPad7,3":   return "iPad Pro 10.5 inch (WiFi)"
        case "iPad7,4":   return "iPad Pro 10.5 inch (Cellular)"
        // 2019年3月发布:
        case "iPad11,1":  return "iPad mini (5th generation)"
        case "iPad11,2":  return "iPad mini (5th generation)"
        case "iPad11,3":  return "iPad Air (3rd generation)"
        case "iPad11,4":  return "iPad Air (3rd generation)"
        default:          return "Unknown iPad"
        }
    }

    // iPod 设备
    private static func _iPodPlatform(_ platform: String) -> String {
        switch platform {
        case "iPod1,1":   return "iPod Touch 1G"
        case "iPod2,1":   return "iPod Touch 2G"
        case "iPod3,1":   return "iPod Touch 3G"
        case "iPod4,1":   return "iPod Touch 4G"
        case "iPod5,1":   return "iPod Touch (5 Gen)"
        case "iPod7,1":   return "iPod touch (6th generation)"
        // 2019年5月发布
        case "iPod9,1":   return "iPod touch (7th generation)"
        default:          return "Unknown iPod"
        }
    }
}

