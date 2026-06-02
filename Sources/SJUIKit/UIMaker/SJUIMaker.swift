//
//  SJUIMaker.swift
//  SJUIKit
//
//  Created by 畅三江 on 2019/2/27.
//  Copyright © 2019 畅三江. All rights reserved.
//
//  说明: 由 ObjC 版 SJUIMaker.h/.m 转写而来。
//  提供链式构建视图的全局工厂函数。
//  注: 原 SJUIMaker.m 仅实现了 sj_makeView / sj_makeTableView / sj_makeImageView,
//  头文件还声明了 sj_makeScrollView 但未实现(ObjC 下若调用会缺符号)。这里按头文件
//  契约补齐 sj_makeScrollView 的实现, 与其它工厂函数保持一致。
//

import UIKit

/// 构建并配置一个 UIView。
/// 对应 ObjC 的 `sj_makeView(block)`。
@MainActor
public func sj_makeView(_ block: (SJMakeView) -> Void) -> UIView {
    let make = SJMakeView()
    block(make)
    return make.install()
}

/// 构建并配置一个 UIScrollView。
/// 对应 ObjC 头文件声明的 `sj_makeScrollView(block)`(原 .m 缺实现, 此处补齐)。
@MainActor
public func sj_makeScrollView(_ block: (SJMakeScrollView) -> Void) -> UIScrollView {
    let make = SJMakeScrollView()
    block(make)
    // SJMakeScrollView.result() 返回 UIScrollView, install 套用后仍是 UIScrollView。
    return make.install() as! UIScrollView
}

/// 构建并配置一个 UITableView。
/// 对应 ObjC 的 `sj_makeTableView(block)`。
@MainActor
public func sj_makeTableView(_ block: (SJMakeTableView) -> Void) -> UITableView {
    let make = SJMakeTableView()
    block(make)
    return make.install() as! UITableView
}

/// 构建并配置一个 UIImageView。
/// 对应 ObjC 的 `sj_makeImageView(block)`。
@MainActor
public func sj_makeImageView(_ block: (SJMakeImageView) -> Void) -> UIImageView {
    let make = SJMakeImageView()
    block(make)
    return make.install() as! UIImageView
}

