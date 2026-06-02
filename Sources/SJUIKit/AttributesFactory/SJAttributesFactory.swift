//
//  SJAttributesFactory.swift
//  SJAttributesFactory
//
//  Created by 畅三江 on 2018/12/10.
//  Copyright © 2018 畅三江. All rights reserved.
//
//  对应 ObjC 的伞形头文件 SJAttributesFactory.h。
//  原文件仅做 #import 聚合并重新声明已弃用的全局函数 sj_makeAttributesString。
//  在 Swift 单一 module 下无需 #import; 已弃用入口 sj_makeAttributesString 见
//  Deprecated/SJAttributeWorker.swift。此文件仅保留版权与说明, 不再重复声明。
//

import Foundation

// 说明: 推荐使用 `NSAttributedString.sj_UIKitText { make in ... }`(见 NSAttributedString+SJMake.swift)。
// `sj_makeAttributesString` 已弃用, 仅为源码兼容保留。

