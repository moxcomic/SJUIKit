//
//  SJImagePickerController.h
//  Pods
//
//  Created by 畅三江 on 2019/7/3.
//
//  Swift 6.3 迁移: 由 SJImagePickerController.h/.m 转换而来。
//  与 SJUIKit 同属一个 module(SJUIKit)。
//

import UIKit
import AVFoundation
import ObjectiveC.runtime

/// 图片选择器便捷封装。
///
/// 对外保持原 ObjC 类名 `SJImagePickerController` 与选择器, 供仍是 ObjC 的消费方
/// 通过 `<SJUIKit/SJImagePickerController.h>` 继续调用。
///
/// 所有方法都涉及 UIKit, 故整类标注 `@MainActor`。
@MainActor
@objc(SJImagePickerController)
public final class SJImagePickerController: NSObject {
    
    /// none
    ///
    /// 对应原 ObjC:
    /// `+ alertPickerViewControllerWithTitle:message:presentingViewController:callback:`
    @objc(alertPickerViewControllerWithTitle:message:presentingViewController:callback:)
    public static func alertPickerViewController(withTitle title: String?,
                                                message msg: String?,
                                                presentingViewController controller: UIViewController,
                                                callback: @escaping SJUIKitDidFinishPickingImageHandler) {
        alertPickerViewController(withTitle: title,
                                  message: msg,
                                  presentingViewController: controller,
                                  additionalActions: nil,
                                  callback: callback)
    }
    
    /// actions
    ///
    /// 对应原 ObjC:
    /// `+ alertPickerViewControllerWithTitle:message:presentingViewController:additionalActions:callback:`
    @objc(alertPickerViewControllerWithTitle:message:presentingViewController:additionalActions:callback:)
    public static func alertPickerViewController(withTitle title: String?,
                                                message: String?,
                                                presentingViewController: UIViewController,
                                                additionalActions: [UIAlertAction]?,
                                                callback completionHandler: @escaping SJUIKitDidFinishPickingImageHandler) {
        var actions: [UIAlertAction] = []
        if let additionalActions, !additionalActions.isEmpty {
            actions.append(contentsOf: additionalActions)
        }
        
        // 拍照
        if UIImagePickerController.isSourceTypeAvailable(.camera) {
            actions.append(UIAlertAction(title: "拍照", style: .default, handler: { _ in
                AVCaptureDevice.requestAccess(for: .video) { granted in
                    // 回到主线程处理 UI。
                    DispatchQueue.main.async {
                        MainActor.assumeIsolated {
                            if !granted {
                                let alertController = UIAlertController(title: "提示",
                                                                       message: "拍摄照片需要您开启相机权限! 您可以通过设置-隐私-蓝舞者中开启相机权限。",
                                                                       preferredStyle: .alert)
                                alertController.addAction(UIAlertAction(title: "取消", style: .cancel, handler: nil))
                                alertController.addAction(UIAlertAction(title: "去设置", style: .default, handler: { _ in
                                    if let openUrl = URL(string: UIApplication.openSettingsURLString) {
                                        UIApplication.shared.open(openUrl, options: [:], completionHandler: nil)
                                    }
                                }))
                                presentingViewController.present(alertController, animated: true, completion: nil)
                                return
                            }
                            
                            let pickerController = UIImagePickerController()
                            pickerController.edgesForExtendedLayout = []
                            pickerController.sourceType = .camera
                            pickerController.sj_didFinishPickingImageHandler = completionHandler
                            // 绑定代理(代理实例随 picker 一起持有, 等价于原 ObjC 的 `delegate = (id)self`)。
                            installSharedDelegate(on: pickerController)
                            DispatchQueue.main.async {
                                MainActor.assumeIsolated {
                                    presentingViewController.present(pickerController, animated: true, completion: nil)
                                }
                            }
                        }
                    }
                }
            }))
        }
        
        // 相册
        if UIImagePickerController.isSourceTypeAvailable(.photoLibrary) {
            actions.append(UIAlertAction(title: "相册", style: .default, handler: { _ in
                MainActor.assumeIsolated {
                    let pickerController = UIImagePickerController()
                    pickerController.edgesForExtendedLayout = []
                    pickerController.sourceType = .photoLibrary
                    pickerController.sj_didFinishPickingImageHandler = completionHandler
                    installSharedDelegate(on: pickerController)
                    DispatchQueue.main.async {
                        MainActor.assumeIsolated {
                            presentingViewController.present(pickerController, animated: true, completion: nil)
                        }
                    }
                }
            }))
        }
        
        if actions.isEmpty { return }
        
        let alertController = UIAlertController(title: title, message: message, preferredStyle: .actionSheet)
        
        // actions
        for a in actions {
            alertController.addAction(a)
        }
        
        // cancel
        let cancelAction = UIAlertAction(title: "取消", style: .cancel, handler: nil)
        alertController.addAction(cancelAction)
        
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                // if iPhone
                if UIDevice.current.userInterfaceIdiom == .phone {
                    presentingViewController.present(alertController, animated: true, completion: nil)
                }
                // if iPad
                else {
                    // Change Rect to position Popover
                    let popPresenter = alertController.popoverPresentationController
                    let keyWindow = SJImagePickerController.activeKeyWindow
                    popPresenter?.sourceView = keyWindow
                    if let bounds = keyWindow?.bounds {
                        popPresenter?.sourceRect = CGRect(x: 0, y: bounds.size.height, width: bounds.size.width, height: 0)
                    }
                    popPresenter?.permittedArrowDirections = .down
                    presentingViewController.present(alertController, animated: true, completion: nil)
                }
            }
        }
    }
    
    // MARK: - Private
    
    /// 获取当前活跃的 keyWindow。
    ///
    /// 原 ObjC 使用已弃用的 `[UIApplication sharedApplication].keyWindow`;
    /// iOS 15 下改用 connectedScenes 遍历获取等价结果, 行为一致。
    private static var activeKeyWindow: UIWindow? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }
    }
    
    /// 为 picker 安装共享代理。
    ///
    /// 原 ObjC 将 `delegate` 设为类对象(元类), 元类常驻进程不会释放。
    /// Swift 中代理须为遵循协议的实例对象, 故创建一个代理实例并通过关联对象
    /// 挂在 picker 上, 使其生命周期与 picker 一致 —— 行为与原版严格等价。
    private static func installSharedDelegate(on picker: UIImagePickerController) {
        let delegate = SJImagePickerControllerDelegate()
        picker.delegate = delegate
        objc_setAssociatedObject(picker,
                                 &DelegateAssociatedKeys.delegate,
                                 delegate,
                                 .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    }
}

// MARK: - 关联对象 key

private enum DelegateAssociatedKeys {
    // 仅用作关联对象的唯一 key (取地址用), 不会被写入。
    // nonisolated(unsafe): 地址稳定且唯一, 无实际数据竞争。
    static nonisolated(unsafe) var delegate: UInt8 = 0
}

// MARK: - 内部代理实现

/// `UIImagePickerController` 的代理实现。
///
/// 对应原 ObjC 中作为类方法实现的两个代理回调:
/// `+imagePickerController:didFinishPickingMediaWithInfo:` 与 `+imagePickerControllerDidCancel:`。
@MainActor
private final class SJImagePickerControllerDelegate: NSObject,
                                                     UIImagePickerControllerDelegate,
                                                     UINavigationControllerDelegate {
    
    func imagePickerController(_ picker: UIImagePickerController,
                              didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        let handler = picker.sj_didFinishPickingImageHandler
        picker.dismiss(animated: true, completion: {
            MainActor.assumeIsolated {
                let imageOriginal = info[.originalImage] as? UIImage
                if let handler, let imageOriginal {
                    handler(imageOriginal)
                }
            }
        })
    }
    
    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true, completion: nil)
    }
}

