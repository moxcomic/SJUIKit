//
//  SJRefreshConfig.swift
//  SJUIKit
//
//  Created by 畅三江 on 2016/5/28.
//  Copyright © 2018年 changsanjiang@gmail.com. All rights reserved.
//

import UIKit

/// 刷新控件的外观配置。
///
/// 对应原 ObjC `SJRefreshConfig`。原版基于 MJRefresh 的 gif 头/尾控件做样式配置,
/// 这里改为原生控件, 但保留全部公共属性, 由原生 header / footer 在更新时读取应用。
@objc(SJRefreshConfig)
@MainActor
public final class SJRefreshConfig: NSObject {
    /// 文案颜色(状态文字)。
    @objc public var textColor: UIColor?
    /// 文案字体。
    @objc public var font: UIFont?
    /// 下拉头使用的图片(原版为 gif; 原生实现作为指示图展示, 为空则使用系统菊花)。
    @objc public var gifImage_header: UIImage?
    /// 上拉尾使用的图片(同上)。
    @objc public var gifImage_footer: UIImage?
    /// 头部需要忽略的顶部 contentInset(等价 MJRefresh 的 ignoredScrollViewContentInsetTop)。
    @objc public var ignoredTopEdgeInset: CGFloat = 0
    /// 尾部需要忽略的底部 contentInset(等价 MJRefresh 的 ignoredScrollViewContentInsetBottom)。
    @objc public var ignoredBottomEdgeInset: CGFloat = 0

    // MARK: - 内部分页状态
    //
    // 原 ObjC 把分页状态(sj_beginPageNum / sj_pageSize / sj_pageNum)挂在 config 的
    // class extension 里, 与每个 scrollView 关联的 config 一一对应。这里同样内联保存。

    /// 起始页码。
    var sj_beginPageNum: Int = 0
    /// 每页大小。
    var sj_pageSize: Int = 0
    /// 当前页码。
    var sj_pageNum: Int = 0

    @objc public override init() {
        super.init()
    }

    /// 配置下拉头。
    func configHeader(_ header: SJRefreshHeader) {
        header.indicatorImage = gifImage_header
        if let textColor = textColor {
            header.textColor = textColor
        }
        if let font = font {
            header.font = font
        }
        header.ignoredScrollViewContentInsetTop = ignoredTopEdgeInset
    }

    /// 配置上拉尾。
    func configFooter(_ footer: SJRefreshFooter) {
        footer.indicatorImage = gifImage_footer
        if let textColor = textColor {
            footer.textColor = textColor
        }
        if let font = font {
            footer.font = font
        }
        footer.ignoredScrollViewContentInsetBottom = ignoredBottomEdgeInset
    }
}

