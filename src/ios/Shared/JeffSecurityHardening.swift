//
//  JeffSecurityHardening.swift
//  JeffLab - Runtime Release Anti-Debug, Anti-Injection & Data-Protection Hardening
//

import Darwin
import Foundation
import MachO

enum JeffSecurityHardening {
    private static let suspiciousImageMarkers: [String] = [
        "frida",
        "cydiasubstrate",
        "mobilesubstrate",
        "substitute",
        "ellekit",
        "libhooker",
        "cycript",
        "crackerxi",
        "fouldecrypt",
        "bfinject",
        "flexdecrypt",
        "revealserver",
        "ssl-kill-switch",
    ]

    static func installOnLaunch() {
        hardenDataProtection()
        #if !DEBUG
        denyDebuggerAttach()
        if isDebuggerAttached() || hasSuspiciousDylibOrInjection() {
            exit(0)
        }
        #endif
    }

    private static func denyDebuggerAttach() {
        #if !targetEnvironment(simulator)
        typealias PtraceFn = @convention(c) (CInt, pid_t, UnsafeMutableRawPointer?, CInt) -> CInt
        guard let handle = dlopen(nil, RTLD_NOW),
              let sym = dlsym(handle, "ptrace") else { return }
        let ptracePtr = unsafeBitCast(sym, to: PtraceFn.self)
        _ = ptracePtr(31, 0, nil, 0) // PT_DENY_ATTACH
        #endif
    }

    private static func isDebuggerAttached() -> Bool {
        var info = kinfo_proc()
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        var size = MemoryLayout<kinfo_proc>.stride
        let rc = sysctl(&mib, UInt32(mib.count), &info, &size, nil, 0)
        guard rc == 0 else { return false }
        return (info.kp_proc.p_flag & P_TRACED) != 0
    }

    private static func hasSuspiciousDylibOrInjection() -> Bool {
        if let injected = ProcessInfo.processInfo.environment["DYLD_INSERT_LIBRARIES"],
           !injected.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return true
        }
        let count = _dyld_image_count()
        for idx in 0..<count {
            guard let cName = _dyld_get_image_name(idx) else { continue }
            let lower = String(cString: cName).lowercased()
            for marker in suspiciousImageMarkers {
                if lower.contains(marker) {
                    return true
                }
            }
        }
        return false
    }

    private static func hardenDataProtection() {
        let fm = FileManager.default
        let dirs: [FileManager.SearchPathDirectory] = [.applicationSupportDirectory, .documentDirectory, .cachesDirectory]
        for dir in dirs {
            guard var url = fm.urls(for: dir, in: .userDomainMask).first else { continue }
            try? fm.setAttributes(
                [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                ofItemAtPath: url.path
            )
            if dir == .cachesDirectory {
                var vals = URLResourceValues()
                vals.isExcludedFromBackup = true
                try? url.setResourceValues(vals)
            }
        }
    }
}
