import simd
import Foundation
import MWDATCore
import MWDATMotion

@MainActor final class Link {
    var onSample: (Double,V,Bool) -> Void = { _,_,_ in }
    var onStatus: (String) -> Void = { _ in }
    private var session: DeviceSession?
    private var motion: Motion?
    private var tokens = [any AnyListenerToken]()
    private var reading: Task<Void,Never>?
    private var registration: Task<Void,Never>?
    private var devices: Task<Void,Never>?
    private var selector: AutoDeviceSelector?
    private var configured = false
    private var pending = false

    private func configure() throws {
        if !configured { try Wearables.configure(); configured = true }
    }
    func run(interactive: Bool) {
        do {
            try configure()
            let api = Wearables.shared
            if registration == nil {
                registration = Task {
                    for await state in api.registrationStateStream() {
                        guard !Task.isCancelled else { return }
                        if state == .registered { watchDevices() }
                        else { onStatus("Connect in Meta AI") }
                    }
                }
            }
            if api.registrationState == .registered { watchDevices() }
            else if interactive && !pending {
                pending = true
                Task {
                    defer { pending = false }
                    do { try await api.startRegistration() }
                    catch { onStatus(error.localizedDescription) }
                }
            } else { onStatus("Connect in Meta AI") }
        } catch { onStatus(error.localizedDescription) }
    }
    func open(_ url: URL) async {
        guard Registration.accepts(url) else { return }
        // Only configure the SDK here; device watching starts through Coach.start().
        do { try configure() } catch { onStatus(error.localizedDescription); return }
        do { _ = try await Wearables.shared.handleUrl(url) }
        catch { onStatus(error.localizedDescription) }
    }
    private func watchDevices() {
        guard devices == nil else { return }
        let pick = AutoDeviceSelector(wearables: Wearables.shared)
        selector = pick
        onStatus("Waiting for glasses")
        devices = Task {
            for await id in pick.activeDeviceStream() {
                guard !Task.isCancelled else { return }
                disconnect()
                if id != nil { connect(pick) } else { onStatus("Waiting for glasses") }
            }
        }
    }
    private func connect(_ pick: AutoDeviceSelector) {
        do {
            let s = try Wearables.shared.createSession(deviceSelector: pick)
            session = s
            onStatus("Connecting")
            tokens.append(s.statePublisher.listen { [weak self, weak s] state in
                Task { @MainActor in
                    guard let self, let s, self.session === s else { return }
                    switch state {
                    case .started: self.attach(s)
                    case .paused: self.onStatus("Glasses paused")
                    case .stopped: self.disconnect(); self.onStatus("Session ended · Retry")
                    default: break
                    }
                }
            })
            tokens.append(s.errorPublisher.listen { [weak self, weak s] error in
                Task { @MainActor in
                    if let s, self?.session === s { self?.onStatus(error.localizedDescription) }
                }
            })
            try s.start()
            if s.state == .started { attach(s) }
        } catch { onStatus(error.localizedDescription) }
    }
    private func attach(_ s: DeviceSession) {
        guard motion == nil else { return }
        do {
            guard let m = try s.addMotion() else { onStatus("Motion unavailable on these glasses"); return }
            motion = m
            onStatus("Waiting for motion")
            tokens.append(m.errorPublisher.listen { [weak self, weak m] error in
                Task { @MainActor in
                    if let m, self?.motion === m { self?.onStatus("Motion · " + error.localizedDescription) }
                }
            })
            reading = Task {
                for await sample in m.samples {
                    guard !Task.isCancelled else { break }
                    guard sample.source == .glasses, let a = sample.accelerometer else { continue }
                    let v = V(a.simd)
                    let moving = abs(length(v)-9.81) > 1.1 || (sample.gyroscope.map { length($0.simd) > 0.65 } ?? false)
                    onSample(Double(sample.timestampNs)/1e9, v, moving)
                }
            }
            m.start()
        } catch { onStatus(error.localizedDescription) }
    }
    private func disconnect() {
        reading?.cancel(); reading = nil
        for token in tokens { Task { await token.cancel() } }
        tokens.removeAll()
        motion?.stop(); motion = nil
        session?.stop(); session = nil
    }
    func stop() {
        registration?.cancel(); registration = nil
        devices?.cancel(); devices = nil
        selector = nil
        disconnect()
    }
}
