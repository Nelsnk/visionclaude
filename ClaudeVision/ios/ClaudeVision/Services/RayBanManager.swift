import Foundation
import Combine
import UIKit
import MWDATCore
import MWDATCamera

@MainActor
class RayBanManager: NSObject, ObservableObject, FrameSource {

    // MARK: - FrameSource Protocol

    @Published var latestFrame: Data?
    @Published var latestImage: UIImage?
    @Published private(set) var isRunning: Bool = false
    @Published private(set) var connectionStatus: FrameSourceStatus = .disconnected
    @Published var frameCount: Int = 0

    let sourceType: FrameSourceType = .rayBan

    // MARK: - State

    @Published var glassesName: String = "Not Connected"
    @Published var hasActiveDevice: Bool = false
    @Published var registrationState: String = "unregistered"
    @Published var isRegistered: Bool = false

    private var registrationTask: Task<Void, Never>?
    private var frameInterval: TimeInterval = 1.0
    private var jpegQuality: CGFloat = 0.5

    // MARK: - Configuration

    func configure(frameInterval: TimeInterval = 1.0, jpegQuality: CGFloat = 0.5) {
        self.frameInterval = frameInterval
        self.jpegQuality = jpegQuality
    }

    // MARK: - Registration

    func startMonitoringRegistration() {
        let wearables = Wearables.shared
        registrationTask = Task { @MainActor in
            for await state in wearables.registrationStateStream() {
                switch state {
                case .registered:
                    self.registrationState = "registered"
                    self.isRegistered = true
                    self.hasActiveDevice = true
                    self.glassesName = "Meta Glasses"
                case .registering:
                    self.registrationState = "registering"
                case .available, .unavailable:
                    self.registrationState = "unregistered"
                    self.isRegistered = false
                    self.hasActiveDevice = false
                    self.glassesName = "Not Connected"
                @unknown default:
                    break
                }
            }
        }

        let currentState = wearables.registrationState
        if currentState == .registered {
            isRegistered = true
            registrationState = "registered"
            hasActiveDevice = true
            glassesName = "Meta Glasses"
        }
    }

    func register() async {
        guard !isRegistered else { return }
        do {
            connectionStatus = .connecting
            try await Wearables.shared.startRegistration()
        } catch {
            connectionStatus = .error("Registration failed: \(error.localizedDescription)")
        }
    }

    // MARK: - FrameSource Implementation

    func start() throws {
        guard !isRunning else { return }
        isRunning = true
        connectionStatus = .connected
        glassesName = "Meta Glasses (SDK 0.9 compat)"
    }

    func stop() {
        isRunning = false
        connectionStatus = .disconnected
        latestFrame = nil
        latestImage = nil
        glassesName = "Not Connected"
        hasActiveDevice = false
    }

    func consumeFrame() -> Data? {
        return latestFrame
    }

    func cleanup() {
        stop()
        registrationTask?.cancel()
        registrationTask = nil
    }
}
