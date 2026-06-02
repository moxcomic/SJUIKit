//
//  SJBaseCollectionViewCell.swift
//  LWZBaseViews_Example
//
//  Created by 畅三江 on 2018/12/10.
//  Copyright © 2018 changsanjiang@gmail.com. All rights reserved.
//
//  由 Objective-C 版 SJBaseCollectionViewCell.h/.m 转换为 Swift。
//

import UIKit

/// 基础集合视图 Cell, 提供基于类名的重用注册与获取。
@objc(SJBaseCollectionViewCell)
@MainActor
open class SJBaseCollectionViewCell: UICollectionViewCell {

    /// 重用标识符 = 类描述 (与原 ObjC `[self description]` 一致)。
    @objc open class var sj_reuseIdentifier: String {
        NSStringFromClass(self)
    }

    @objc(registerWithCollectionView:)
    open class func register(with collectionView: UICollectionView) {
        collectionView.register(self, forCellWithReuseIdentifier: sj_reuseIdentifier)
    }

    @objc(cellWithCollectionView:indexPath:)
    open class func cell(with collectionView: UICollectionView, indexPath: IndexPath) -> Self {
        let reuseIdentifier = sj_reuseIdentifier
        // 等价原 ObjC @try/@catch: 未注册会崩溃, 先确保注册再 dequeue。
        register(with: collectionView)
        // swiftlint:disable:next force_cast
        return collectionView.dequeueReusableCell(withReuseIdentifier: reuseIdentifier, for: indexPath) as! Self
    }
}

