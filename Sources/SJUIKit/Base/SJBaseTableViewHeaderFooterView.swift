//
//  SJBaseTableViewHeaderFooterView.swift
//  AFNetworking
//
//  Created by 畅三江 on 2018/12/21.
//
//  由 Objective-C 版 SJBaseTableViewHeaderFooterView.h/.m 转换为 Swift。
//

import UIKit

/// 基础表格 Header/Footer View, 提供基于类名的重用注册与获取。
@objc(SJBaseTableViewHeaderFooterView)
@MainActor
open class SJBaseTableViewHeaderFooterView: UITableViewHeaderFooterView {

    /// 重用标识符 = 类描述 (与原 ObjC `[self description]` 一致)。
    @objc open class var sj_reuseIdentifier: String {
        NSStringFromClass(self)
    }

    @objc(registerWithTableView:)
    open class func register(with tableView: UITableView) {
        tableView.register(self, forHeaderFooterViewReuseIdentifier: sj_reuseIdentifier)
    }

    @objc(reusableViewWithTableView:)
    open class func reusableView(with tableView: UITableView) -> SJBaseTableViewHeaderFooterView {
        let reuseIdentifier = sj_reuseIdentifier
        // dequeueReusableHeaderFooterView 在未注册时返回 nil; 等价原 ObjC:
        // 失败 (异常 / nil) 则注册后重试。这里先确保已注册。
        register(with: tableView)
        // swiftlint:disable:next force_cast
        return tableView.dequeueReusableHeaderFooterView(withIdentifier: reuseIdentifier) as! SJBaseTableViewHeaderFooterView
    }
}

