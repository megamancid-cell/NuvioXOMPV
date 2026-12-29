import AVFoundation
import CallKit

/// Keeps normal playback eligible for Now Playing without taking audio away from calls.
final class PlayerAudioSessionController: NSObject, CXCallObserverDelegate {
    private let callObserver = CXCallObserver()
    private var isActive = false
    private var sessionActivated = false
    private var loggedBgModes = false
    private var interruptionObserver: NSObjectProtocol?
    var onConfigurationChanged: (() -> Void)?
    var onRouteChanged: ((_ lostHeadphones: Bool) -> Void)?
    private var routeObserver: NSObjectProtocol?

    func activate() {
        if !isActive {
            isActive = true
            callObserver.setDelegate(self, queue: .main)
            interruptionObserver = NotificationCenter.default.addObserver(
                forName: AVAudioSession.interruptionNotification,
                object: AVAudioSession.sharedInstance(), queue: .main
            ) { [weak self] notification in
                guard let self, self.isActive,
                      let value = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt else { return }
                let type = AVAudioSession.InterruptionType(rawValue: value)
                if type == .began {
                    self.sessionActivated = false
                    InAppLogBridge.shared.warn(tag: "Audio/iOS", message: "Audio session interrupted (began)")
                } else if type == .ended {
                    self.sessionActivated = false
                    InAppLogBridge.shared.info(tag: "Audio/iOS", message: "Audio session interruption ended; reactivating")
                    // Restore the session, but leave the player's play/pause decision unchanged.
                    self.configure(force: true)
                }
            }
        }
        observeRoute()
        configure()
    }

    private func observeRoute() {
        guard routeObserver == nil else { return }
        routeObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: AVAudioSession.sharedInstance(), queue: .main
        ) { [weak self] notification in
            guard let self, self.isActive,
                  let value = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
                  let reason = AVAudioSession.RouteChangeReason(rawValue: value),
                  reason == .newDeviceAvailable || reason == .oldDeviceUnavailable || reason == .override else { return }
            let previous = notification.userInfo?[AVAudioSessionRouteChangePreviousRouteKey] as? AVAudioSessionRouteDescription
            let personal: Set<AVAudioSession.Port> = [.headphones, .bluetoothA2DP, .bluetoothLE, .bluetoothHFP, .usbAudio]
            let lost = reason == .oldDeviceUnavailable &&
                (previous?.outputs.contains { personal.contains($0.portType) } ?? false)
            self.onRouteChanged?(lost)
        }
    }

    func deactivate() {
        isActive = false
        sessionActivated = false
        if let routeObserver {
            NotificationCenter.default.removeObserver(routeObserver)
            self.routeObserver = nil
        }
        callObserver.setDelegate(nil, queue: nil)
        if let interruptionObserver {
            NotificationCenter.default.removeObserver(interruptionObserver)
            self.interruptionObserver = nil
        }
        do {
            try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        } catch {
            print("[NowPlaying] Failed to deactivate audio session: \(error)")
        }
    }

    func callObserver(_ callObserver: CXCallObserver, callChanged call: CXCall) {
        guard isActive else { return }
        // Include ringing, outgoing and held calls, and keep mixing until the last call ends.
        // Use the event for this call even if the observer's snapshot hasn't caught up yet.
        let hasCall = !call.hasEnded || callObserver.calls.contains {
            $0.uuid != call.uuid && !$0.hasEnded
        }
        configure(hasCall: hasCall)
    }

    private func configure(hasCall: Bool? = nil, force: Bool = false) {
        let session = AVAudioSession.sharedInstance()
        let mixing = hasCall ?? callObserver.calls.contains { !$0.hasEnded }
        let options: AVAudioSession.CategoryOptions = mixing ? [.mixWithOthers] : []
        // Declare video so iOS does not present playback as music; long-form policies cannot mix.
        let policy: AVAudioSession.RouteSharingPolicy = mixing ? .default : .longFormVideo
        let needsCategory = session.category != .playback || session.mode != .moviePlayback ||
            session.categoryOptions != options || session.routeSharingPolicy != policy
        guard force || needsCategory || !sessionActivated else { return }

        if !loggedBgModes {
            loggedBgModes = true
            let modes = (Bundle.main.infoDictionary?["UIBackgroundModes"] as? [String]) ?? []
            InAppLogBridge.shared.info(tag: "Audio/iOS", message: "Runtime UIBackgroundModes=\(modes) bundleID=\(Bundle.main.bundleIdentifier ?? "nil")")
        }

        do {
            if needsCategory {
                try session.setCategory(.playback, mode: .moviePlayback, policy: policy, options: options)
            }
            try session.setActive(true)
            sessionActivated = true
            InAppLogBridge.shared.info(tag: "Audio/iOS", message: "Session active policy=\(policy == .longFormVideo ? "longFormVideo" : "default") mixing=\(mixing)")
            onConfigurationChanged?()
        } catch {
            let nsErr = error as NSError
            sessionActivated = false
            InAppLogBridge.shared.error(tag: "Audio/iOS", message: "Failed to activate audio session (code=\(nsErr.code), mixing=\(mixing)): \(error.localizedDescription)")
            print("[NowPlaying] Failed to activate audio session (call mixing: \(mixing)): \(error)")
        }
    }

    deinit {
        if let routeObserver { NotificationCenter.default.removeObserver(routeObserver) }
        if let interruptionObserver {
            NotificationCenter.default.removeObserver(interruptionObserver)
        }
    }
}
