import SwiftUI
import CoreMotion
import WatchConnectivity

@main struct StillWatch: App {
    @Environment(\.scenePhase) var phase
    @StateObject var wrist = Reader()
    var body: some Scene {
        WindowGroup {
            VStack(spacing: 8) {
                Image(systemName: wrist.typing ? "keyboard" : "waveform.path.ecg")
                    .font(.title).foregroundStyle(.mint)
                Text(wrist.status).font(.headline)
                Text(wrist.phone).font(.footnote).foregroundStyle(.secondary)
                Text("Wrist sensing while open").font(.caption2).foregroundStyle(.mint)
            }.multilineTextAlignment(.center)
            .onChange(of: phase, initial: true) { _, value in wrist.run(value == .active) }
        }
    }
}

final class Reader: NSObject, ObservableObject, WCSessionDelegate {
    private let manager = CMMotionManager()
    private var samples = [Double]()
    @Published var status = "Listening for motion"
    @Published var typing = false
    @Published var phone = "Waiting for iPhone"
    override init() {
        super.init()
        WCSession.default.delegate = self
        WCSession.default.activate()
    }
    func run(_ enabled: Bool) {
        manager.stopDeviceMotionUpdates()
        samples.removeAll()
        typing = false
        status = "Checking wrist"
        guard enabled else { return }
        guard manager.isDeviceMotionAvailable else { status = "Motion unavailable"; return }
        manager.deviceMotionUpdateInterval = 0.04
        manager.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
            guard let self else { return }
            guard let a = data?.userAcceleration else { self.status = "Check motion access"; return }
            self.samples.append(sqrt(a.x*a.x + a.y*a.y + a.z*a.z))
            if self.samples.count == 100 {
                self.typing = Wrist.resemblesTyping(self.samples)
                self.samples.removeAll(keepingCapacity: true)
                self.status = self.typing ? "Possible typing" : "No typing pattern"
                guard WCSession.default.isReachable else { self.phone = "Open Still on iPhone"; return }
                WCSession.default.sendMessage(["typing":self.typing, "time":Date().timeIntervalSince1970], replyHandler: { reply in
                    DispatchQueue.main.async { self.phone = reply["status"] as? String ?? "Waiting" }
                }, errorHandler: { _ in DispatchQueue.main.async { self.phone = "Phone unavailable" } })
            }
        }
    }
    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}
}
