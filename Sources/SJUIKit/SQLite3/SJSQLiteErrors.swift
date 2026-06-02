//
//  SJSQLiteErrors.swift
//  SJUIKit (Swift 重写)
//
//  Created by 畅三江 on 2019/7/30.
//

import Foundation

/// 生成自定义错误. 与原 `sqlite3_error_make_error` 行为一致(domain/code/userInfo).
func sqlite3_error_make_error(_ error_msg: String?) -> NSError {
    NSError(domain: NSCocoaErrorDomain, code: -1, userInfo: ["error_msg": error_msg ?? ""])
}

func sqlite3_error_get_table_failed(_ cls: AnyClass) -> NSError {
    sqlite3_error_make_error("<\(NSStringFromClass(cls))>获取表信息失败, 请检查相关配置")
}

func sqlite3_error_get_column_failed(_ cls: AnyClass) -> NSError {
    sqlite3_error_make_error("<\(NSStringFromClass(cls))>获取行信息失败, 请检查相关配置")
}

func sqlite3_error_invalid_parameter() -> NSError {
    sqlite3_error_make_error("无效的参数!")
}

