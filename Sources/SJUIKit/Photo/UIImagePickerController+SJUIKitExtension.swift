//
//  UIImagePickerController+Extension.h
//  dancebaby
//
//  Created by 畅三江 on 2017/7/31.
//  Copyright © 2017年 hunter. All rights reserved.
//
//  Swift 6.3 迁移: 由 UIImagePickerController+SJUIKitExtension.h/.m 转换而来。
//  与 SJUIKit 同属一个 module(SJUIKit)。
//

import UIKit
import ObjectiveC.runtime

/// 选择图片完成后的回调类型。
///
/// 对应原 ObjC: `typedef void(^SJUIKitDidFinishPickingImageHandler)(UIImage *selectedImage);`
///
/// 注意: 该回调一定在主线程被调用(由 UIImagePicker 的代理回调触发),
/// 因此标注 `@MainActor`。Swift 闭包无法用 `@objc` 表达, 故以 Swift 原生别名暴露。
public typealias SJUIKitDidFinishPickingImageHandler = @MainActor (UIImage) -> Void

// MARK: - UIImagePickerController (SJUIKitExtension)

@MainActor
extension UIImagePickerController {
    
    /// 选择图片完成后的回调。
    ///
    /// 行为与原 ObjC 分类一致: 通过关联对象(`OBJC_ASSOCIATION_COPY_NONATOMIC`)存储于
    /// picker 实例上, 生命周期跟随 picker。
    ///
    /// 由于持有的是 Swift 闭包, 无法用 `@objc` 暴露(原 ObjC 分类属性 `sj_didFinishPickingImageHandler`
    /// 仅被本模块内部使用, 没有外部 ObjC 消费方依赖它), 因此这里保留为 Swift 原生属性, 名字保持不变。
    public var sj_didFinishPickingImageHandler: SJUIKitDidFinishPickingImageHandler? {
        get {
            // 用 box 封装闭包以便作为关联对象存取。
            (objc_getAssociatedObject(self, &AssociatedKeys.didFinishPickingImageHandler) as? HandlerBox)?.handler
        }
        set {
            let box = newValue.map { HandlerBox($0) }
            // COPY 语义在 Swift 闭包场景等价于直接强引用(闭包本身即引用类型上下文)。
            objc_setAssociatedObject(self,
                                     &AssociatedKeys.didFinishPickingImageHandler,
                                     box,
                                     .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }
}

// MARK: - Private

private extension UIImagePickerController {
    /// 关联对象 key 容器。
    enum AssociatedKeys {
        // 仅用作关联对象的唯一 key (取地址用), 不会被写入。
        // nonisolated(unsafe): 地址稳定且唯一, 无实际数据竞争。
        static nonisolated(unsafe) var didFinishPickingImageHandler: UInt8 = 0
    }
}

/// 用于把 Swift 闭包包装成可作为关联对象存储的引用类型对象。
///
/// 仅在主线程(`@MainActor`)上构造与读取。
@MainActor
private final class HandlerBox {
    let handler: SJUIKitDidFinishPickingImageHandler
    init(_ handler: @escaping SJUIKitDidFinishPickingImageHandler) {
        self.handler = handler
    }
}

