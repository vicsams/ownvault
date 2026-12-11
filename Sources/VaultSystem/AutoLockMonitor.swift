import AppKit
import CoreGraphics
import Foundation

public enum AutoLockReason: String, Sendable {
    case systemSleep = "El Mac entró en reposo"
    case screenLocked = "Se bloqueó la pantalla"
    case sessionResigned = "Cambio de sesión de usuario"
    case inactivity = "Tiempo de inactividad excedido"
}

/// Supervisa eventos de reposo, bloqueo de pantalla e inactividad del sistema
/// con consumo prácticamente nulo de CPU.
@MainActor
public final class AutoLockMonitor {
    private var idleTimeoutSeconds: TimeInterval
    private let onLock: @MainActor (AutoLockReason) -> Void
    private var workspaceObservers: [NSObjectProtocol] = []
    private var screenLockObserver: NSObjectProtocol?
    private var idleTimer: Timer?

    public init(
        idleTimeoutMinutes: Int = 5,
        onLock: @escaping @MainActor (AutoLockReason) -> Void
    ) {
        self.idleTimeoutSeconds = TimeInterval(max(idleTimeoutMinutes, 0) * 60)
        self.onLock = onLock
    }

    public func updateIdleTimeout(minutes: Int) {
        self.idleTimeoutSeconds = TimeInterval(max(minutes, 0) * 60)
    }

    public func start() {
        stop()

        let wsCenter = NSWorkspace.shared.notificationCenter
        workspaceObservers.append(
            wsCenter.addObserver(
                forName: NSWorkspace.willSleepNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in self?.onLock(.systemSleep) }
            }
        )
        workspaceObservers.append(
            wsCenter.addObserver(
                forName: NSWorkspace.screensDidSleepNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in self?.onLock(.screenLocked) }
            }
        )
        workspaceObservers.append(
            wsCenter.addObserver(
                forName: NSWorkspace.sessionDidResignActiveNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in self?.onLock(.sessionResigned) }
            }
        )

        screenLockObserver = DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.apple.screenIsLocked"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.onLock(.screenLocked) }
        }

        // Comprobación ligera cada 15 segundos (prácticamente 0.0% CPU)
        idleTimer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.checkSystemInactivity()
            }
        }
        idleTimer?.tolerance = 3
    }

    public func stop() {
        let wsCenter = NSWorkspace.shared.notificationCenter
        for observer in workspaceObservers {
            wsCenter.removeObserver(observer)
        }
        workspaceObservers.removeAll()

        if let screenLockObserver {
            DistributedNotificationCenter.default().removeObserver(screenLockObserver)
            self.screenLockObserver = nil
        }

        idleTimer?.invalidate()
        idleTimer = nil
    }

    private func checkSystemInactivity() {
        guard idleTimeoutSeconds > 0 else { return }
        let anyEvent = CGEventType(rawValue: ~0)!
        let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyEvent)
        if idle >= idleTimeoutSeconds {
            onLock(.inactivity)
        }
    }
}
