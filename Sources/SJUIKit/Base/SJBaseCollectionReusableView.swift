//
//  SJBaseCollectionReusableView.swift
//  LWZBaseViews_Example
//
//  Created by 畅三江 on 2018/12/13.
//  Copyright © 2018 changsanjiang@gmail.com. All rights reserved.
//
//  由 Objective-C 版 SJBaseCollectionReusableView.h/.m 转换为 Swift。
//

import UIKit

/// 基础集合视图可重用补充视图 (默认 SectionHeader)。
///
/// 行为等价说明: 原 ObjC 固定使用 `UICollectionElementKindSectionHeader` 作为
/// supplementary kind 进行注册与 dequeue, 这里保持一致 (即默认只支持 Header)。
@objc(SJBaseCollectionReusableView)
@MainActor
open class SJBaseCollectionReusableView: UICollectionReusableView {

    /// 重用标识符 = 类描述 (与原 ObjC `[self description]` 一致)。
    @objc open class var sj_reuseIdentifier: String {
        NSStringFromClass(self)
    }

    @objc(registerWithCollectionView:)
    open class func register(with collectionView: UICollectionView) {
        collectionView.register(
            self,
            forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader,
            withReuseIdentifier: sj_reuseIdentifier
        )
    }

    @objc(reusableViewWithCollectionView:indexPath:)
    open class func reusableView(with collectionView: UICollectionView, indexPath: IndexPath) -> UICollectionReusableView {
        let reuseIdentifier = sj_reuseIdentifier
        // 等价原 ObjC @try/@catch: 未注册会崩溃, 先确保注册再 dequeue。
        register(with: collectionView)
        return collectionView.dequeueReusableSupplementaryView(
            ofKind: UICollectionView.elementKindSectionHeader,
            withReuseIdentifier: reuseIdentifier,
            for: indexPath
        )
    }
}

