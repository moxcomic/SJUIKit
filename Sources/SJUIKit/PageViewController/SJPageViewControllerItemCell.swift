//
//  SJPageViewControllerItemCell.swift
//  SJPageViewController_Example
//
//  Created by BlueDancer on 2020/1/10.
//  Copyright © 2020 changsanjiang@gmail.com. All rights reserved.
//
//  由 ObjC 版 SJPageViewControllerItemCell.h/.m 转换而来 (Swift 6.3, 同属 module SJUIKit)
//

import UIKit

@MainActor
@objc(SJPageViewControllerItemCell)
public final class SJPageViewControllerItemCell: UICollectionViewCell {
    @objc public weak var viewController: UIViewController?

    public override func layoutSubviews() {
        super.layoutSubviews()
        if let vc = viewController {
            vc.view.frame = bounds
        }
    }
}

