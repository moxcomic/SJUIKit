//
//  UIImageView+AsyncLoadImage.swift
//  SJUIKit
//
//  Created by 畅三江 on 2016/5/28.
//  Copyright © 2018年 changsanjiang@gmail.com. All rights reserved.
//
//  说明:
//  - UIImageView 异步加载图片扩展, 行为与 ObjC 版严格等价。
//  - 选择器保持原样, 便于 ObjC 消费方继续调用。
//  - UIKit 相关 -> @MainActor。
//  - SDWebImage 圆角扩展用编译条件 SJUIKIT_SDWEBIMAGE 守卫,
//    对应原 ObjC 的 `#if __has_include(<SDWebImage/UIImageView+WebCache.h>)`。
//    构建时若集成了 SDWebImage, 在 SJUIKit target 的
//    SWIFT_ACTIVE_COMPILATION_CONDITIONS 中定义 SJUIKIT_SDWEBIMAGE 即可启用。

import UIKit

@MainActor
extension UIImageView {

    /// 创建一个异步加载图片的 UIImageView, contentMode 默认 .scaleAspectFit。
    @objc(imageViewWithAsyncLoadImage:)
    public static func imageView(asyncLoadImage imageBlock: @escaping () -> UIImage?) -> Self {
        return imageView(asyncLoadImage: imageBlock, viewMode: .scaleAspectFit)
    }

    /// 创建一个异步加载图片的 UIImageView, 指定 contentMode。
    @objc(imageViewWithAsyncLoadImage:viewMode:)
    public static func imageView(
        asyncLoadImage imageBlock: @escaping () -> UIImage?,
        viewMode: UIView.ContentMode
    ) -> Self {
        return imageView(asyncLoadImage: imageBlock, viewMode: viewMode, backgroundColor: nil)
    }

    /// 创建一个异步加载图片的 UIImageView, 指定 contentMode 与背景色。
    @objc(imageViewWithAsyncLoadImage:viewMode:backgroundColor:)
    public static func imageView(
        asyncLoadImage imageBlock: @escaping () -> UIImage?,
        viewMode: UIView.ContentMode,
        backgroundColor color: UIColor?
    ) -> Self {
        let imageView = self.imageView(asyncLoadImage: imageBlock, viewMode: viewMode, placeholderImage: nil)
        imageView.backgroundColor = color
        return imageView
    }

    /// 创建一个异步加载图片的 UIImageView, 指定 contentMode 与占位图。
    @objc(imageViewWithAsyncLoadImage:viewMode:placeholderImage:)
    public static func imageView(
        asyncLoadImage imageBlock: @escaping () -> UIImage?,
        viewMode: UIView.ContentMode,
        placeholderImage: UIImage?
    ) -> Self {
        let imageView = Self(frame: .zero)
        imageView.contentMode = viewMode
        imageView.clipsToBounds = true
        imageView.image = placeholderImage
        imageView.asyncLoadImage(imageBlock)
        return imageView
    }

    /// 异步加载图片(无占位图)。
    @objc(asyncLoadImage:)
    public func asyncLoadImage(_ imageBlock: @escaping () -> UIImage?) {
        asyncLoadImage(imageBlock, placeholderImage: nil)
    }

    /// 异步加载图片, 加载期间先展示占位图。
    /// - Parameters:
    ///   - imageBlock: 在后台线程执行, 返回图片。
    ///   - placeholderImage: 占位图, 非 nil 时立即设置。
    @objc(asyncLoadImage:placeholderImage:)
    public func asyncLoadImage(_ imageBlock: @escaping () -> UIImage?, placeholderImage: UIImage?) {
        if let placeholderImage = placeholderImage { self.image = placeholderImage }
        weak var weakSelf = self
        SJAsyncLoader.asyncLoad(with: imageBlock) { result in
            guard let self = weakSelf else { return }
            self.image = result as? UIImage
        }
    }
}

#if SJUIKIT_SDWEBIMAGE
import SDWebImage

@MainActor
extension UIImageView {

    /// 四边切圆角(基于 SDWebImage 加载网络图)。
    @objc(asyncLoadImageWithURL:cornerRadius:corners:borderWidth:borderColor:placeholderImage:)
    public func asyncLoadImage(
        withURL URL: URL,
        cornerRadius radius: CGFloat,
        corners: UIRectCorner,
        borderWidth: CGFloat,
        borderColor: UIColor?,
        placeholderImage: UIImage?
    ) {
        sd_setImage(with: URL, placeholderImage: placeholderImage)
        // 同 module 内直接引用 CornerMask 模块的全局函数。
        SJCornerMaskSetRectCorner(self, corners, radius, borderWidth, borderColor)
    }

    /// 切圆(基于 SDWebImage 加载网络图)。
    @objc(asyncLoadRoundedImageWithURL:borderWidth:borderColor:placeholderImage:)
    public func asyncLoadRoundedImage(
        withURL URL: URL,
        borderWidth: CGFloat,
        borderColor: UIColor?,
        placeholderImage: UIImage?
    ) {
        sd_setImage(with: URL, placeholderImage: placeholderImage, options: .forceTransition)
        // 同 module 内直接引用 CornerMask 模块的全局函数。
        SJCornerMaskSetRound(self, borderWidth, borderColor)
    }
}
#endif

