//
//  SJAttributeWorker.swift
//  SJAttributeWorker
//
//  Created by 畅三江 on 2017/11/12.
//  Copyright © 2017年 畅三江. All rights reserved.
//
//  Project Address: https://github.com/changsanjiang/SJAttributesFactory
//  Email:  changsanjiang@gmail.com
//
//  从 Deprecated/SJAttributeWorker.h/.m 转换为 Swift, 行为与 ObjC 版严格等价。
//
//  - deprecated (use `NSAttributedString+SJMake.swift`).
//  - 已弃用, 未来可能会删除
//

import UIKit
import CoreText

/// 已弃用的全局入口: 使用链式 worker 构建富文本。
/// 推荐改用 `NSAttributedString.sj_UIKitText { ... }`。
@MainActor
public func sj_makeAttributesString(_ block: (SJAttributeWorker) -> Void) -> NSMutableAttributedString {
    let worker = SJAttributeWorker()
    block(worker)
    return worker.endTask()
}

/// 范围内插入位置(正则插入用)。ObjC 名保持为 `SJAttributeRegexpInsertPosition`。
@objc(SJAttributeRegexpInsertPosition)
public enum SJAttributeRegexpInsertPosition: UInt, Sendable {
    case left
    case right
}

@inline(__always)
private func _rangeContains(_ range: NSRange, _ subRange: NSRange) -> Bool {
    return (range.location <= subRange.location) && (range.location + range.length >= subRange.location + subRange.length)
}

#if DEBUG
@inline(__always)
private func _errorLog(_ msg: String, _ target: Any?) {
    NSLog("\n__Error__: %@\nTarget: %@", msg, String(describing: target ?? ""))
}
#else
@inline(__always)
private func _errorLog(_ msg: String, _ target: Any?) {}
#endif

// MARK: - SJAttributesRangeOperator
@objc(SJAttributesRangeOperator)
@MainActor
public class SJAttributesRangeOperator: NSObject {
    private(set) var recorder: SJAttributesRecorder!
    var needToAdd: Bool = true // default is YES

    // ObjC 中 _target 为强引用的可变富文本(由 worker 持有)。
    fileprivate weak var _targetWeak: NSMutableAttributedString?
    fileprivate var _targetStrong: NSMutableAttributedString?
    var target: NSMutableAttributedString {
        return _targetStrong ?? _targetWeak!
    }

    @objc public init(range: NSRange, target attrStr: NSMutableAttributedString) {
        super.init()
        let obj = SJAttributesRecorder()
        obj.range = range
        self._targetStrong = attrStr
        self.reset(obj)
    }

    @objc public init(recorder: SJAttributesRecorder, target attrStr: NSMutableAttributedString) {
        super.init()
        self._targetStrong = attrStr
        self.reset(recorder)
    }

    /// 子类(SJAttributeWorker)专用初始化: target 由 worker 自身强持有, operator 弱引用。
    fileprivate init(range: NSRange, weakTarget attrStr: NSMutableAttributedString) {
        super.init()
        let obj = SJAttributesRecorder()
        obj.range = range
        self._targetWeak = attrStr
        self.reset(obj)
    }

    func reset(_ recorder: SJAttributesRecorder) {
        self.recorder = recorder
        self.needToAdd = true
        recorder.propertyDidChangeExeBlock = { [weak self] _ in
            guard let self = self else { return }
            self.needToAdd = true
        }
    }

    func addAttributesToTargetIfNeeded() {
        if !needToAdd { return }
        needToAdd = false

        var range = recorder.range
        if range.location == 0 && range.length == 0 {
            range = NSRange(location: 0, length: target.length)
        }
        if range.length == 0 { return }
        if let font = recorder.font {
            target.addAttribute(.font, value: font, range: range)
        }
        if let textColor = recorder.textColor {
            target.addAttribute(.foregroundColor, value: textColor, range: range)
        }
        if recorder.expansion != 0 {
            target.addAttribute(.expansion, value: NSNumber(value: recorder.expansion), range: range)
        }
        if let shadow = recorder.shadow {
            target.addAttribute(.shadow, value: shadow, range: range)
        }
        if let backgroundColor = recorder.backgroundColor {
            target.addAttribute(.backgroundColor, value: backgroundColor, range: range)
        }
        if let underLine = recorder.underLine {
            target.addAttribute(.underlineStyle, value: NSNumber(value: underLine.value.rawValue), range: range)
            target.addAttribute(.underlineColor, value: underLine.color, range: range)
        }
        if let strikethrough = recorder.strikethrough {
            target.addAttribute(.strikethroughStyle, value: NSNumber(value: strikethrough.value.rawValue), range: range)
            target.addAttribute(.strikethroughColor, value: strikethrough.color, range: range)
        }
        if let stroke = recorder.stroke {
            target.addAttribute(.strokeWidth, value: NSNumber(value: stroke.value), range: range)
            target.addAttribute(.strokeColor, value: stroke.color, range: range)
        }
        if recorder.obliqueness != 0 {
            target.addAttribute(.obliqueness, value: NSNumber(value: recorder.obliqueness), range: range)
        }
        if recorder.letterSpacing != 0 {
            target.addAttribute(.kern, value: NSNumber(value: recorder.letterSpacing), range: range)
        }
        if recorder.offset != 0 {
            target.addAttribute(.baselineOffset, value: NSNumber(value: recorder.offset), range: range)
        }
        if recorder.link {
            target.addAttribute(.link, value: NSNumber(value: 1), range: range)
        }
        // ObjC 中 paragraphStyleM 访问即非 nil, 故总是写入。
        target.addAttribute(.paragraphStyle, value: recorder.paragraphStyleM, range: range)
    }

    func removeAttribute(withKey attributedStringKey: NSAttributedString.Key) {
        switch attributedStringKey {
        case .font: recorder.font = nil
        case .foregroundColor: recorder.textColor = nil
        case .expansion: recorder.expansion = 0
        case .shadow: recorder.shadow = nil
        case .backgroundColor: recorder.backgroundColor = nil
        case .underlineStyle: recorder.underLine = nil
        case .strikethroughStyle: recorder.strikethrough = nil
        case .strokeWidth: recorder.stroke = nil
        case .obliqueness: recorder.obliqueness = 0
        case .kern: recorder.letterSpacing = 0
        case .baselineOffset: recorder.offset = 0
        case .link: recorder.link = false
        case .paragraphStyle: recorder.paragraphStyleM = NSParagraphStyle.default.mutableCopy() as! NSMutableParagraphStyle
        default: break
        }
    }
}

// MARK: - SJAttributeWorker
@objc(SJAttributeWorker)
@MainActor
public final class SJAttributeWorker: SJAttributesRangeOperator {
    private let attrStr: NSMutableAttributedString
    private let rangeOperatorsM: NSMutableArray = NSMutableArray()

    // 关联状态(对应 ObjC associated object)。
    private var _regexpOptions: NSRegularExpression.Options = []
    private var _lastInsertedRange: NSRange = NSRange(location: 0, length: 0)

    @objc public init() {
        let attrStr = NSMutableAttributedString()
        self.attrStr = attrStr
        super.init(range: NSRange(location: 0, length: 0), weakTarget: attrStr)
    }

    @objc public var range: NSRange {
        return NSRange(location: 0, length: attrStr.length)
    }

    @objc public var length: Int {
        return attrStr.length
    }

    private func pauseTask() {
        _ = endTask()
    }

    @objc public var workInProcess: NSMutableAttributedString {
        return attrStr
    }

    /// default font. default is UIFont.systemFont(ofSize: 14)
    @objc public var defaultFont: UIFont? {
        get { recorder.font ?? UIFont.systemFont(ofSize: 14) }
        set { recorder.font = newValue }
    }

    /// default textColor. default is UIColor.black
    @objc public var defaultTextColor: UIColor? {
        get { recorder.textColor ?? UIColor.black }
        set { recorder.textColor = newValue }
    }

    @objc public func endTask() -> NSMutableAttributedString {
        if attrStr.length == 0 { return attrStr }
        addAttributesToTargetIfNeeded()
        for case let obj as SJAttributesRangeOperator in rangeOperatorsM {
            _addCommonValuesToRecorderIfNeed(obj.recorder)
            obj.addAttributesToTargetIfNeeded()
        }
        return attrStr
    }

    private func _addCommonValuesToRecorderIfNeed(_ recorder: SJAttributesRecorder) {
        if recorder.font == nil { recorder.font = defaultFont }
        if recorder.textColor == nil { recorder.textColor = defaultTextColor }
        if recorder.lineSpacing == 0 { recorder.lineSpacing = self.recorder.lineSpacing }
        if recorder.alignment == nil { recorder.alignment = self.recorder.alignment }
    }

    @objc public func endTaskAndComplete(_ block: (SJAttributeWorker) -> Void) -> NSMutableAttributedString {
        _ = endTask()
        block(self)
        return attrStr
    }

    /// 范围编辑. 可以配合正则使用.
    @objc public var rangeEdit: (NSRange, (SJAttributesRangeOperator) -> Void) -> SJAttributeWorker {
        return { [self] range, task in
            if !_rangeContains(self.range, range) {
                _errorLog("Edit Failed! param 'range' is unlawfulness!", self.attrStr.string)
                return self
            }
            let rangeOperator = self._getOperator(withRange: range)
            task(rangeOperator)
            return self
        }
    }

    /// 按照范围获取文本.
    @objc public var subAttrStr: (NSRange) -> NSAttributedString? {
        return { [self] subRange in
            if !_rangeContains(self.range, subRange) {
                _errorLog("Get `subAttributedString` Failed! param 'range' is unlawfulness!", self.attrStr.string)
                return nil
            }
            self.pauseTask()
            return self.attrStr.attributedSubstring(from: subRange)
        }
    }

    private func _getOperator(withRange range: NSRange) -> SJAttributesRangeOperator {
        var found: SJAttributesRangeOperator?
        for case let obj as SJAttributesRangeOperator in rangeOperatorsM {
            let objRange = obj.recorder.range
            if objRange.location == range.location && objRange.length == range.length {
                found = obj
                break
            }
        }
        if let found = found { return found }

        for case let obj as SJAttributesRangeOperator in rangeOperatorsM {
            let objRange = obj.recorder.range
            if _rangeContains(objRange, range) {
                let recorder = obj.recorder.mutableCopy() as! SJAttributesRecorder
                let op = SJAttributesRangeOperator(recorder: recorder, target: attrStr)
                op.recorder.range = range
                rangeOperatorsM.add(op)
                found = op
                break
            }
        }
        if let found = found { return found }

        let op = SJAttributesRangeOperator(range: range, target: attrStr)
        rangeOperatorsM.add(op)
        return op
    }

    private func _adjustOperatorsWhenRemovingText(_ deletingRange: NSRange) {
        let deletingLinePoint = deletingRange.location + deletingRange.length
        for case let obj as SJAttributesRangeOperator in rangeOperatorsM.reversed() {
            var objRange = obj.recorder.range
            let objLinePoint = objRange.location + objRange.length
            if _rangeContains(deletingRange, objRange) {
                rangeOperatorsM.remove(obj)
            } else if objRange.location <= deletingRange.location && deletingRange.location < objLinePoint {
                objRange.length = objLinePoint - deletingRange.location
                obj.recorder.range = objRange
            } else if deletingRange.location <= objRange.location && objRange.location < deletingLinePoint {
                objRange.location = deletingRange.location
                objRange.length = objLinePoint - deletingLinePoint
                obj.recorder.range = objRange
            } else if deletingLinePoint < objRange.location {
                objRange.location -= deletingRange.length
                obj.recorder.range = objRange
            }
        }
    }

    private func _adjustOperatorsWhenRemovingAttributes(_ deletingRange: NSRange) {
        let deletingLinePoint = deletingRange.location + deletingRange.length
        for case let obj as SJAttributesRangeOperator in rangeOperatorsM.reversed() {
            var objRange = obj.recorder.range
            let objLinePoint = objRange.location + objRange.length
            if _rangeContains(deletingRange, objRange) {
                rangeOperatorsM.remove(obj)
            } else if objRange.location <= deletingRange.location && deletingRange.location < objLinePoint {
                objRange.length = deletingRange.location - objRange.location
                obj.recorder.range = objRange
            } else if deletingRange.location <= objRange.location && objRange.location < deletingLinePoint {
                objRange.location = deletingLinePoint
                objRange.length = objLinePoint - deletingLinePoint
                obj.recorder.range = objRange
            }
        }
    }

    private func _adjustOperatorsWhenRemovingAttribute(_ key: NSAttributedString.Key, deletingRange: NSRange) {
        let deletingLinePoint = deletingRange.location + deletingRange.length
        for case let obj as SJAttributesRangeOperator in rangeOperatorsM.reversed() {
            let objRange = obj.recorder.range
            let objLinePoint = objRange.location + objRange.length
            if _rangeContains(deletingRange, objRange) {
                obj.removeAttribute(withKey: key)
            } else if objRange.location <= deletingRange.location && deletingRange.location < objLinePoint {
                obj.recorder.range = NSRange(location: objRange.location, length: deletingRange.location - objRange.location)
                let rangeNew = NSRange(location: deletingRange.location, length: objLinePoint - deletingRange.location)
                let opNew = _getOperator(withRange: rangeNew)
                opNew.removeAttribute(withKey: key)
            } else if deletingRange.location <= objRange.location && objRange.location < deletingLinePoint {
                obj.recorder.range = NSRange(location: deletingLinePoint, length: objLinePoint - deletingLinePoint)
                let rangeNew = NSRange(location: objRange.location, length: deletingLinePoint - objRange.location)
                let opNew = _getOperator(withRange: rangeNew)
                opNew.removeAttribute(withKey: key)
            }
        }
    }

    private func _adjustOperatorsWhenInsertingText(_ insertingRange: NSRange) {
        let insertingLinePoint = insertingRange.location + insertingRange.length
        for case let obj as SJAttributesRangeOperator in rangeOperatorsM.reversed() {
            let objRange = obj.recorder.range
            let objLinePoint = objRange.location + objRange.length
            if _rangeContains(insertingRange, objRange) {
                let leftRange = NSRange(location: objRange.location, length: insertingRange.location - objRange.location)
                let rightRange = NSRange(location: insertingLinePoint, length: objRange.length - leftRange.length)
                if leftRange.length != 0 { _ = _getOperator(withRange: leftRange) }
                if rightRange.length != 0 {
                    let op = _getOperator(withRange: rightRange)
                    let recorder = obj.recorder.mutableCopy() as! SJAttributesRecorder
                    recorder.range = rightRange
                    op.reset(recorder)
                }
                rangeOperatorsM.remove(obj)
            } else if objRange.location <= insertingRange.location && insertingRange.location < objLinePoint {
                let leftRange = NSRange(location: objRange.location, length: insertingRange.location - objRange.location)
                let rightRange = NSRange(location: insertingLinePoint, length: objRange.length - leftRange.length)
                if leftRange.length != 0 { _ = _getOperator(withRange: leftRange) }
                if rightRange.length != 0 {
                    let op = _getOperator(withRange: rightRange)
                    let recorder = obj.recorder.mutableCopy() as! SJAttributesRecorder
                    recorder.range = rightRange
                    op.reset(recorder)
                }
                rangeOperatorsM.remove(obj)
            } else if insertingRange.location <= objRange.location && objRange.location < insertingLinePoint {
                obj.recorder.range = NSRange(location: insertingLinePoint, length: objRange.length)
            } else if insertingLinePoint < objRange.location {
                obj.recorder.range = NSRange(location: objRange.location + insertingRange.length, length: objRange.length)
            }
        }
    }

    private func _adjustOperatorsWhenReplaceCharacters(inRange rangeOld: NSRange, textLength: Int) {
        let rangeNew = NSRange(location: rangeOld.location, length: textLength)
        if NSEqualRanges(rangeOld, rangeNew) { return }
        let rangeOldLinePoint = rangeOld.length + rangeOld.location
        let sub = rangeOld.length - rangeNew.length
        let rangeNewLinePoint = rangeNew.length + rangeNew.location

        for case let obj as SJAttributesRangeOperator in rangeOperatorsM {
            var objRange = obj.recorder.range
            let objLinePoint = objRange.location + objRange.length
            if _rangeContains(objRange, rangeOld) {
                objRange.length -= sub
                obj.recorder.range = objRange
            } else if objRange.location <= rangeOld.location && rangeOldLinePoint > objLinePoint {
                obj.recorder.range = NSRange(location: objRange.location, length: rangeOld.location - objRange.location)
            } else if rangeOld.location <= objRange.location && objRange.location < rangeOldLinePoint {
                obj.recorder.range = NSRange(location: rangeNewLinePoint, length: objLinePoint - rangeOldLinePoint)
            } else if rangeOldLinePoint <= objRange.location {
                obj.recorder.range = NSRange(location: objRange.location - sub, length: objRange.length)
            }
        }
    }

    // MARK: Regexp

    /// default is [] (kNilOptions)
    @objc public var regexpOptions: NSRegularExpression.Options {
        get { _regexpOptions }
        set { _regexpOptions = newValue }
    }

    /// 正则匹配.
    @objc public var regexp: (String, @escaping (SJAttributesRangeOperator) -> Void) -> SJAttributeWorker {
        return { [self] regStr, task in
            return self.regexp_r(regStr, { matchedRanges in
                for obj in matchedRanges.reversed() {
                    let matchedRange = obj.rangeValue
                    _ = self.rangeEdit(matchedRange, task)
                }
            }, true)
        }
    }

    /// 正则匹配. value is [NSRange].
    @objc public var regexp_r: (String, @escaping ([NSValue]) -> Void, Bool) -> SJAttributeWorker {
        return { [self] regStr, task, reverse in
            var rangesM: [NSValue] = []
            if let regex = try? NSRegularExpression(pattern: regStr, options: self.regexpOptions) {
                regex.enumerateMatches(in: self.attrStr.string, options: .withoutAnchoringBounds, range: self.range) { result, _, _ in
                    if let result = result { rangesM.append(NSValue(range: result.range)) }
                }
            }
            if reverse {
                rangesM = rangesM.reversed()
            }
            task(rangesM)
            return self
        }
    }

    /// 正则替换(支持 String / NSAttributedString / UIImage)。
    /// ObjC 为可变参数 block; Swift 中以可选 offset/size 参数等价表达。
    @objc public func regexp_replace(_ regexp: String, _ replaceByStrOrAttrStrOrImg: Any, offset: CGPoint = .zero, size: CGSize = .zero) {
        _ = regexp_r(regexp, { matchedRanges in
            for obj in matchedRanges {
                let r = obj.rangeValue
                if replaceByStrOrAttrStrOrImg is String || replaceByStrOrAttrStrOrImg is NSAttributedString {
                    self.replace(r, replaceByStrOrAttrStrOrImg)
                } else if replaceByStrOrAttrStrOrImg is UIImage {
                    self.replace(r, replaceByStrOrAttrStrOrImg, offset: offset, size: size)
                } else {
                    _errorLog("inset `text` Failed! param `strOrAttrStrOrImg` is Unlawfulness!", self.attrStr.string)
                }
            }
        }, true)
    }

    /// 正则插入(支持 String / NSAttributedString / UIImage)。
    @objc public func regexp_insert(_ regexp: String, _ position: SJAttributeRegexpInsertPosition, _ insertingStrOrAttrStrOrImg: Any, offset: CGPoint = .zero, size: CGSize = .zero) {
        _ = regexp_r(regexp, { matchedRanges in
            for obj in matchedRanges {
                let objRange = obj.rangeValue
                var index = -1
                switch position {
                case .left: index = objRange.location
                case .right: index = objRange.location + objRange.length
                }
                if let s = insertingStrOrAttrStrOrImg as? String {
                    _ = self.insertText(s, index)
                } else if let a = insertingStrOrAttrStrOrImg as? NSAttributedString {
                    _ = self.insertAttrStr(a, index)
                } else if let img = insertingStrOrAttrStrOrImg as? UIImage {
                    _ = self.insertImage(img, index, offset, size)
                } else {
                    _errorLog("inset `text` Failed! param `strOrAttrStrOrImg` is Unlawfulness!", self.attrStr.string)
                }
            }
        }, true)
    }

    // MARK: Size

    @objc public var size: () -> CGSize {
        return { [self] in
            return self.size(withAttrString: self.attrStr, width: .greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        }
    }

    @objc public var sizeByRange: (NSRange) -> CGSize {
        return { [self] byRange in
            let sub = self.subAttrStr(byRange) ?? NSAttributedString()
            return self.size(withAttrString: sub, width: .greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        }
    }

    @objc public var sizeByHeight: (Double) -> CGSize {
        return { [self] height in
            return self.size(withAttrString: self.attrStr, width: .greatestFiniteMagnitude, height: height)
        }
    }

    @objc public var sizeByWidth: (Double) -> CGSize {
        return { [self] width in
            return self.size(withAttrString: self.attrStr, width: width, height: .greatestFiniteMagnitude)
        }
    }

    private func size(withAttrString attrStr: NSAttributedString, width: Double, height: Double) -> CGSize {
        pauseTask()
        var bounds = attrStr.boundingRect(
            with: CGSize(width: width, height: height),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            context: nil
        )
        bounds.size.width = ceil(bounds.size.width)
        bounds.size.height = ceil(bounds.size.height)
        return bounds.size
    }

    // MARK: Insert

    @objc public var lastInsertedRange: NSRange {
        get { _lastInsertedRange }
        set { _lastInsertedRange = newValue }
    }

    @objc public var lastInserted: (@escaping (SJAttributesRangeOperator) -> Void) -> SJAttributeWorker {
        return { [self] task in
            return self.rangeEdit(self.lastInsertedRange, task)
        }
    }

    @objc public var add: (NSAttributedString.Key, Any, NSRange) -> SJAttributeWorker {
        return { [self] key, value, range in
            if !_rangeContains(self.range, range) {
                _errorLog("Add Failed! param 'range' is unlawfulness!", self.attrStr.string)
                return self
            }
            self.attrStr.addAttribute(key, value: value, range: range)
            return self
        }
    }

    /// append text or image, 返回对应范围的 operator。
    /// ObjC 可变参数 block; image 情况下额外接收 offset/size。
    @objc public func append(_ strOrImg: Any, offset: CGPoint = .zero, size: CGSize = .zero) -> SJAttributesRangeOperator {
        if let s = strOrImg as? String {
            _ = insertText(s, -1)
        } else if let img = strOrImg as? UIImage {
            _ = insertImage(img, -1, offset, size)
        } else {
            _errorLog("append `text` Failed! param `strOrImg` is Unlawfulness!", attrStr.string)
        }
        return _getOperator(withRange: lastInsertedRange)
    }

    @objc public var insertText: (String, Int) -> SJAttributeWorker {
        return { [self] text, idx in
            if text.isEmpty {
                _errorLog("inset `text` Failed! param `text` is Empty!", self.attrStr.string)
                return self
            }
            return self.insertAttrStr(NSAttributedString(string: text), idx)
        }
    }

    @objc public var insertImage: (UIImage, Int, CGPoint, CGSize) -> SJAttributeWorker {
        return { [self] image, idx, offset, size in
            let attachment = NSTextAttachment()
            attachment.image = image
            var size = size
            if size == .zero { size = image.size }
            attachment.bounds = CGRect(origin: offset, size: size)
            return self.insertAttrStr(NSAttributedString(attachment: attachment), idx)
        }
    }

    @objc public var insertAttrStr: (NSAttributedString, Int) -> SJAttributeWorker {
        return { [self] text, idx in
            if text.length == 0 {
                _errorLog("inset `text` Failed! param `text` is Empty!", self.attrStr.string)
                return self
            }
            var idx = idx
            if idx == -1 || idx > self.attrStr.length {
                idx = self.attrStr.length
            }
            self.lastInsertedRange = NSRange(location: idx, length: text.length)
            self._adjustOperatorsWhenInsertingText(self.lastInsertedRange)
            self.attrStr.insert(text, at: idx)
            return self
        }
    }

    /// insert text/attrStr/image, `-1` 表示插入到最后。
    @objc public func insert(_ strOrAttrStrOrImg: Any, _ idx: Int, offset: CGPoint = .zero, size: CGSize = .zero) -> SJAttributeWorker {
        if let s = strOrAttrStrOrImg as? String {
            _ = insertText(s, idx)
        } else if let a = strOrAttrStrOrImg as? NSAttributedString {
            _ = insertAttrStr(a, idx)
        } else if let img = strOrAttrStrOrImg as? UIImage {
            _ = insertImage(img, idx, offset, size)
        } else {
            _errorLog("inset `text` Failed! param `strOrAttrStrOrImg` is Unlawfulness!", attrStr.string)
        }
        return self
    }

    // MARK: Replace

    /// replace range with text/attrStr/image。
    @objc public func replace(_ range: NSRange, _ strOrAttrStrOrImg: Any, offset: CGPoint = .zero, size: CGSize = .zero) {
        if !_rangeContains(self.range, range) {
            _errorLog("Replace Failed! param 'range' is unlawfulness!", attrStr.string)
            return
        }
        var text: NSAttributedString? = nil
        if let s = strOrAttrStrOrImg as? String {
            text = NSAttributedString(string: s)
        } else if let a = strOrAttrStrOrImg as? NSAttributedString {
            text = a
        } else if let img = strOrAttrStrOrImg as? UIImage {
            let attachment = NSTextAttachment()
            attachment.image = img
            var size = size
            if size == .zero { size = attachment.image?.size ?? .zero }
            attachment.bounds = CGRect(origin: offset, size: size)
            text = NSAttributedString(attachment: attachment)
        } else {
            _errorLog("inset `text` Failed! param `strOrAttrStrOrImg` is Unlawfulness!", attrStr.string)
        }
        guard let text = text else { return }
        attrStr.replaceCharacters(in: range, with: text)
        _adjustOperatorsWhenReplaceCharacters(inRange: range, textLength: text.length)
    }

    // MARK: Delete

    @objc public var removeText: (NSRange) -> Void {
        return { [self] range in
            if !_rangeContains(self.range, range) {
                _errorLog("Remove Failed! param 'range' is unlawfulness!", self.attrStr.string)
                return
            }
            self._adjustOperatorsWhenRemovingText(range)
            self.attrStr.deleteCharacters(in: range)
        }
    }

    @objc public var removeAttribute: (NSAttributedString.Key, NSRange) -> Void {
        return { [self] key, range in
            if !_rangeContains(self.range, range) {
                _errorLog("Remove Failed! param 'range' is unlawfulness!", self.attrStr.string)
                return
            }
            self._adjustOperatorsWhenRemovingAttribute(key, deletingRange: range)
            self.attrStr.removeAttribute(key, range: range)
        }
    }

    @objc public var removeAttributes: (NSRange) -> Void {
        return { [self] range in
            if !_rangeContains(self.range, range) {
                _errorLog("Remove Failed! param 'range' is unlawfulness!", self.attrStr.string)
                return
            }
            self._adjustOperatorsWhenRemovingAttributes(range)
            let subAttrStr = self.subAttrStr(range)?.string ?? ""
            self.replace(range, subAttrStr)
        }
    }
}

// MARK: - SJAttributesRangeOperator (Property) 链式属性
extension SJAttributesRangeOperator {
    /// 字体
    @objc public var font: (UIFont) -> SJAttributesRangeOperator {
        return { [self] font in self.recorder.font = font; return self }
    }
    /// 文本颜色
    @objc public var textColor: (UIColor) -> SJAttributesRangeOperator {
        return { [self] textColor in self.recorder.textColor = textColor; return self }
    }
    /// 放大, 扩大
    @objc public var expansion: (Double) -> SJAttributesRangeOperator {
        return { [self] expansion in self.recorder.expansion = expansion; return self }
    }
    /// 阴影
    @objc public var shadow: (CGSize, CGFloat, UIColor) -> SJAttributesRangeOperator {
        return { [self] shadowOffset, shadowBlurRadius, shadowColor in
            if self.recorder.backgroundColor != nil {
                _errorLog("`shadow`会与`backgroundColor`冲突, 设置了`backgroundColor`后, `shadow`将不会显示.", NSValue(range: self.recorder.range))
            }
            let shadow = NSShadow()
            shadow.shadowOffset = shadowOffset
            shadow.shadowBlurRadius = shadowBlurRadius
            shadow.shadowColor = shadowColor
            self.recorder.shadow = shadow
            return self
        }
    }
    /// 背景颜色
    @objc public var backgroundColor: (UIColor) -> SJAttributesRangeOperator {
        return { [self] color in
            if self.recorder.shadow != nil {
                _errorLog("`shadow`会与`backgroundColor`冲突, 设置了`backgroundColor`后, `shadow`将不会显示.", NSValue(range: self.recorder.range))
            }
            self.recorder.backgroundColor = color
            return self
        }
    }
    /// 下划线
    @objc public var underLine: (NSUnderlineStyle, UIColor) -> SJAttributesRangeOperator {
        return { [self] style, color in
            self.recorder.underLine = SJUnderlineAttribute.underLine(withStyle: style, color: color)
            return self
        }
    }
    /// 删除线
    @objc public var strikethrough: (NSUnderlineStyle, UIColor) -> SJAttributesRangeOperator {
        return { [self] style, color in
            self.recorder.strikethrough = SJUnderlineAttribute.underLine(withStyle: style, color: color)
            return self
        }
    }
    /// 边界 `border`
    @objc public var stroke: (UIColor, Double) -> SJAttributesRangeOperator {
        return { [self] color, stroke in
            self.recorder.stroke = SJStrokeAttribute.stroke(withValue: stroke, color: color)
            return self
        }
    }
    /// 倾斜(-1 ... 1)
    @objc public var obliqueness: (Double) -> SJAttributesRangeOperator {
        return { [self] obliqueness in self.recorder.obliqueness = obliqueness; return self }
    }
    /// 字间隔
    @objc public var letterSpacing: (Double) -> SJAttributesRangeOperator {
        return { [self] letterSpacing in self.recorder.letterSpacing = letterSpacing; return self }
    }
    /// 上下偏移
    @objc public var offset: (Double) -> SJAttributesRangeOperator {
        return { [self] offset in self.recorder.offset = offset; return self }
    }
    /// 链接
    @objc public var isLink: () -> SJAttributesRangeOperator {
        return { [self] in self.recorder.link = true; return self }
    }
    /// 段落 style
    @objc public var paragraphStyle: (NSParagraphStyle) -> SJAttributesRangeOperator {
        return { [self] style in
            self.recorder.paragraphStyleM = style.mutableCopy() as! NSMutableParagraphStyle
            return self
        }
    }
    /// 行间隔
    @objc public var lineSpacing: (Double) -> SJAttributesRangeOperator {
        return { [self] lineSpacing in self.recorder.lineSpacing = lineSpacing; return self }
    }
    /// 段后间隔(\n)
    @objc public var paragraphSpacing: (Double) -> SJAttributesRangeOperator {
        return { [self] paragraphSpacing in self.recorder.paragraphSpacing = paragraphSpacing; return self }
    }
    /// 段前间隔(\n)
    @objc public var paragraphSpacingBefore: (Double) -> SJAttributesRangeOperator {
        return { [self] paragraphSpacingBefore in self.recorder.paragraphSpacingBefore = paragraphSpacingBefore; return self }
    }
    /// 首行头缩进
    @objc public var firstLineHeadIndent: (Double) -> SJAttributesRangeOperator {
        return { [self] firstLineHeadIndent in self.recorder.firstLineHeadIndent = firstLineHeadIndent; return self }
    }
    /// 左缩进
    @objc public var headIndent: (Double) -> SJAttributesRangeOperator {
        return { [self] headIndent in self.recorder.headIndent = headIndent; return self }
    }
    /// 右缩进(正值从左算起, 负值从右算起)
    @objc public var tailIndent: (Double) -> SJAttributesRangeOperator {
        return { [self] tailIndent in self.recorder.tailIndent = tailIndent; return self }
    }
    /// 对齐方式
    @objc public var alignment: (NSTextAlignment) -> SJAttributesRangeOperator {
        return { [self] alignment in self.recorder.alignment = NSNumber(value: alignment.rawValue); return self }
    }
    /// 截断模式
    @objc public var lineBreakMode: (NSLineBreakMode) -> SJAttributesRangeOperator {
        return { [self] lineBreakMode in self.recorder.lineBreakMode = lineBreakMode; return self }
    }
}

