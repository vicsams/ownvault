import AppKit
import Darwin
import Foundation

/// Endurecimiento nativo del proceso macOS:
/// - Desactiva core dumps (`RLIMIT_CORE = 0`) para no volcar RAM a disco en caso de crash.
/// - En compilaciones Release, impide la adjunción de depuradores externos (`PT_DENY_ATTACH`).
/// - Permite ocultar las ventanas de la app ante capturas o compartición de pantalla.
public enum ProcessHardening {
    public static func applyStartupHardening() {
        // 1. Evitar volcados de memoria a disco (core dumps)
        var coreLimit = rlimit(rlim_cur: 0, rlim_max: 0)
        setrlimit(RLIMIT_CORE, &coreLimit)

        // 2. En Release, impedir ptrace / depuración externa
        #if !DEBUG
        denyDebuggerAttach()
        #endif
    }

    @MainActor
    public static func setScreenCaptureProtection(enabled: Bool) {
        let sharingType: NSWindow.SharingType = enabled ? .none : .readOnly
        for window in NSApplication.shared.windows {
            window.sharingType = sharingType
        }
    }

    private static func denyDebuggerAttach() {
        typealias PtraceFn = @convention(c) (CInt, pid_t, CInt, CInt) -> CInt
        let rtldDefault = UnsafeMutableRawPointer(bitPattern: -2)
        guard let sym = dlsym(rtldDefault, "ptrace") else { return }
        let ptraceFn = unsafeBitCast(sym, to: PtraceFn.self)
        let ptDenyAttach: CInt = 31
        _ = ptraceFn(ptDenyAttach, 0, 0, 0)
    }
}
