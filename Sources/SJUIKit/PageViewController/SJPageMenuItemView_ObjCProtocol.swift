//
//  SJPageMenuItemView_ObjCProtocol.swift
//  SJUIKit
//
//  说明文件: 解决 ObjC 同名类/协议在 Swift 中的命名冲突.
//
//  ObjC 原始头文件 SJPageMenuBarInterfaces.h 中, 协议名为 SJPageMenuItemView /
//  SJPageMenuBarScrollIndicator; 而 SJPageMenuItemView.h / SJPageMenuBarScrollIndicator.h
//  中又定义了同名的类. ObjC 允许类与协议同名, Swift 不允许. 为了:
//    1) 保留对 ObjC 暴露的协议名 (运行时仍为 SJPageMenuItemView / SJPageMenuBarScrollIndicator);
//    2) 保留对 ObjC 暴露的类名 (运行时仍为 SJPageMenuItemView / SJPageMenuBarScrollIndicator);
//  采用方案: 协议在 Swift 源码中以 _Proto 后缀声明 (Swift 名 _SJPageMenuItemViewProto /
//  _SJPageMenuBarScrollIndicatorProto), 通过 @objc(原名) 把运行时名固定为原名; 类则在各自文件中
//  直接用 @objc(原名) 声明. Swift 侧再用 typealias 把无遮蔽的别名指回协议, 方便同 module 内引用.
//
//  权威协议定义集中在本文件, 唯一一处, 避免并行翻译产生的重复声明.
//

import UIKit

// MARK: - 权威协议定义 (唯一一处)

/// 菜单项视图协议 (ObjC 运行时名 SJPageMenuItemView)
///
/// 保留原 ObjC 选择器名 (isFocusedMenuItem / setFocusedMenuItem: / tintColor / transitionProgress)。
@MainActor
@objc(SJPageMenuItemView)
public protocol _SJPageMenuItemViewProto: NSObjectProtocol {
    /// 是否为当前聚焦的菜单项
    @objc(isFocusedMenuItem) var isFocusedMenuItem: Bool { get set }
    /// 渲染色 (null_resettable: 置 nil 时回退到默认值, 由实现保证非空)
    @objc var tintColor: UIColor! { get set }
    /// 过渡进度 0..1, 1 表示完全聚焦
    @objc var transitionProgress: CGFloat { get set }
}

/// 滚动指示器协议 (标记协议, 与 ObjC 版一致, 不含成员; ObjC 运行时名 SJPageMenuBarScrollIndicator)
@MainActor
@objc(SJPageMenuBarScrollIndicator)
public protocol _SJPageMenuBarScrollIndicatorProto: NSObjectProtocol {
}

// MARK: - 无遮蔽别名

// 由于在 SJPageMenuItemView.swift / SJPageMenuBarScrollIndicator.swift 里类名遮蔽了协议名,
// 同 module 内需要一个不与类冲突的别名来引用协议. 这里把权威协议以无后缀 / Protocol 后缀别名重新导出.
// 注意: 这里用协议名本身 (而非 `any 协议`), 才能继续参与 `UIView & 协议` 这样的类型组合.

public typealias SJPageMenuItemView_ObjCProtocol = _SJPageMenuItemViewProto
public typealias SJPageMenuBarScrollIndicator_ObjCProtocol = _SJPageMenuBarScrollIndicatorProto

