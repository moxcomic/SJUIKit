//
//  SJSQLite3TableClassCache.swift
//  SJUIKit (Swift 重写)
//
//  Created by 畅三江 on 2019/7/26.
//  Copyright © 2019 SanJiang. All rights reserved.
//

import Foundation

/// 存储 已创建了表的类.
///
/// 实例由单个 SJSQLite3 实例持有, 且所有访问都在 SJSQLite3 的锁保护下进行(与原实现一致),
/// 因此自身不再额外加锁.
final class SJSQLite3TableClassCache {

    private var set: Set<SJSQLiteClassBox> = []

    init() {}

    func contains(_ cls: AnyClass?) -> Bool {
        guard let cls = cls else { return false }
        return set.contains(SJSQLiteClassBox(cls))
    }

    func add(_ cls: AnyClass?) {
        guard let cls = cls else { return }
        set.insert(SJSQLiteClassBox(cls))
    }

    func add(classes: [AnyClass]) {
        for cls in classes {
            set.insert(SJSQLiteClassBox(cls))
        }
    }

    func remove(_ cls: AnyClass?) {
        guard let cls = cls else { return }
        set.remove(SJSQLiteClassBox(cls))
    }

    func remove(classes: [AnyClass]) {
        for cls in classes {
            set.remove(SJSQLiteClassBox(cls))
        }
    }
}

