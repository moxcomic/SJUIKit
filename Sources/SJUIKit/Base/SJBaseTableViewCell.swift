//
//  SJBaseTableViewCell.swift
//  LWZBaseViews_Example
//
//  Created by 畅三江 on 2018/12/11.
//  Copyright © 2018 changsanjiang@gmail.com. All rights reserved.
//
//  由 Objective-C 版 SJBaseTableViewCell.h/.m 转换为 Swift。
//

import UIKit

/// 基础表格 Cell, 提供基于类名的重用注册与获取。
@objc(SJBaseTableViewCell)
@MainActor
open class SJBaseTableViewCell: UITableViewCell {

    /// 重用标识符 = 类描述 (与原 ObjC `[self description]` 一致)。
    @objc open class var sj_reuseIdentifier: String {
        NSStringFromClass(self)
    }

    @objc(registerWithTableView:)
    open class func register(with tableView: UITableView) {
        tableView.register(self, forCellReuseIdentifier: sj_reuseIdentifier)
    }

    @objc(cellWithTableView:indexPath:)
    open class func cell(with tableView: UITableView, indexPath: IndexPath) -> Self {
        let reuseIdentifier = sj_reuseIdentifier
        // dequeueReusableCell(withIdentifier:for:) 在未注册时会抛出异常;
        // 等价于原 ObjC 的 @try/@catch: 失败则注册后重试。这里先确保已注册。
        register(with: tableView)
        // swiftlint:disable:next force_cast
        return tableView.dequeueReusableCell(withIdentifier: reuseIdentifier, for: indexPath) as! Self
    }
}

