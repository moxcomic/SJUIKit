//
//  SJPageCollectionView.swift
//  Pods
//
//  Created by BlueDancer on 2020/2/5.
//
//  由 ObjC 版 SJPageCollectionView.h/.m 转换而来 (Swift 6.3, 同属 module SJUIKit)
//

import UIKit

/// 横向分页的 CollectionView, 支持把手势同时识别决策交给 delegate
@MainActor
@objc(SJPageCollectionViewDelegate)
public protocol SJPageCollectionViewDelegate: UICollectionViewDelegate {
    @objc(collectionView:gestureRecognizer:shouldRecognizeSimultaneouslyWithGestureRecognizer:)
    func collectionView(_ collectionView: UICollectionView,
                        gestureRecognizer: UIPanGestureRecognizer,
                        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool
}

@MainActor
@objc(SJPageCollectionView)
public final class SJPageCollectionView: UICollectionView, UIGestureRecognizerDelegate {
    // gestureRecognizerShouldBegin: 声明在 UIView 上, 此处为合法 override.
    public override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        super.gestureRecognizerShouldBegin(gestureRecognizer)
    }

    // gestureRecognizer:shouldRecognizeSimultaneouslyWithGestureRecognizer: 属于
    // UIGestureRecognizerDelegate (UIScrollView 私有遵循并实现). Swift 中无法 override 该私有实现,
    // 改为显式遵循 UIGestureRecognizerDelegate 并实现同名选择器, 运行时分发行为与 ObjC override 等价.
    public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                                  shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        if let pageDelegate = self.delegate as? SJPageCollectionViewDelegate,
           let pan = gestureRecognizer as? UIPanGestureRecognizer {
            return pageDelegate.collectionView(self, gestureRecognizer: pan, shouldRecognizeSimultaneouslyWith: otherGestureRecognizer)
        }
        return false
    }
}

