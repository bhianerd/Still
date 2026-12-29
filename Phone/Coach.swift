import simd
import SwiftUI
import WatchConnectivity
import UserNotifications

@MainActor final class Coach: NSObject, ObservableObject, WCSessionDelegate, UNUserNotificationCenterDelegate {
    let link = Link()
    private let prefs = UserDefaults.standard
    private var reference: Reference?
    private var level: V?
    private var smooth: V?
    private var lastTime: Double?
    private var wristUntil = Date.distantPast
    private var desk = Desk()
    private var capture = [V]()
    private var capturing = false
    private var stale: Task<Void,Never>?
    @Published var message = "Ready to connect"
    @Published var cue = ""
    @Published var angle: Double?
    @Published var typing = false
    @Published var live = false
    @Published var calibrated = false
    @Published var downStep = false
    @Published var count = 0
    @Published var monitoring = false
    @Published var progress = 0.0
    @Published var notificationsOff = false
    @Published var snoozeUntil = Date.distantPast
    var snoozed: Bool { snoozeUntil > Date() }

    override init() {
        super.init()
        if let data = prefs.data(forKey: "ref") { reference = try? JSONDecoder().decode(Reference.self,from:data) }
        calibrated = reference != nil
        count = prefs.integer(forKey: day)
        countDay = day
        NotificationCenter.default.addObserver(forName: .NSCalendarDayChanged, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refreshCount() }
        }
        UNUserNotificationCenter.current().delegate = self
        if WCSession.isSupported() { WCSession.default.delegate = self; WCSession.default.activate() }
        link.onStatus = { [weak self] text in
            self?.resetLive(); self?.message = text
        }
        link.onSample = { [weak self] in self?.receive($0,$1,$2) }
        if prefs.bool(forKey:"auto") { start(false) }
    }
    private var day: String { "nudges-\(Calendar.current.startOfDay(for:Date()).timeIntervalSince1970)" }
    private var countDay = ""
    func refreshCount() {
        guard day != countDay else { return }
        countDay = day
        count = prefs.integer(forKey: day)
    }
    func becameActive() {
        refreshCount()
        Task {
            let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
            notificationsOff = status == .denied
        }
    }
    func start(_ interactive: Bool = true) {
        if monitoring { link.stop(); resetLive() }
        monitoring = true
        prefs.set(true,forKey:"auto")
        link.run(interactive:interactive)
        Task {
            let allowed = try? await UNUserNotificationCenter.current().requestAuthorization(options:[.alert,.sound])
            notificationsOff = allowed != true
        }
    }
    func stop() {
        prefs.set(false,forKey:"auto")
        monitoring = false
        link.stop(); resetLive()
        message = "Monitoring off"
    }
    func resetLive() {
        stale?.cancel()
        live = false; angle = nil; smooth = nil; lastTime = nil
        desk = Desk(); progress = 0; capturing = false; cue = ""
        downStep = false; level = nil
    }
    func toggleQuiet() {
        snoozeUntil = snoozed ? .distantPast : Date().addingTimeInterval(1800)
        desk = Desk()
    }
    func calibrate() {
        if calibrated { calibrated = false; reference = nil; angle = nil; desk = Desk() }
        capture = []; capturing = true; cue = "Hold still for two seconds"
    }
    func receive(_ t: Double, _ g: V, _ moving: Bool) {
        if let lastTime, t - lastTime > 1 || t <= lastTime { resetLive() }
        lastTime = t
        if !live {
            live = true
            stale = Task {
                // Restarted by the next sample after a stream timeout.
                while !Task.isCancelled {
                    let seen = lastTime
                    do { try await Task.sleep(for:.seconds(3)) } catch { return }
                    if seen == lastTime { resetLive(); message = "Motion stopped · Retry"; return }
                }
            }
        }
        typing = wristUntil > Date()
        let v = (smooth ?? g)*0.8 + g*0.2
        smooth = v
        if capturing {
            if moving { capture.removeAll(); return }
            capture.append(g)
            guard capture.count >= 20 else { return }
            capturing = false
            let avg = capture.reduce(V.zero,+)/Double(capture.count)
            guard capture.allSatisfy({ length($0-avg) < 0.9 }) else { cue = "Movement detected. Try again."; return }
            if let level {
                guard let ref = Reference(level,avg) else { cue = "Try again with a gentle 25° nod."; return }
                reference = ref; prefs.set(try? JSONEncoder().encode(ref),forKey:"ref")
                downStep = false; self.level = nil; calibrated = true
            } else { level = avg; downStep = true }
            cue = ""
        }
        guard let reference else { message = "Set your baseline"; return }
        let pitch = reference.tilt(v)
        angle = pitch
        let send = desk.read(t,tilt:pitch,moving:moving || snoozed,typing:typing)
        progress = min(1,desk.low/30)
        message = snoozed ? "Quiet for now" : !desk.active ? (moving ? "Movement · paused" : "Settling in") : desk.alerted ? "Look up gently" : desk.low > 0 ? "Head tilted down" : "In range"
        if send { notify() }
    }
    func notify() {
        countDay = day
        count = prefs.integer(forKey:day)+1
        prefs.set(count,forKey:day)
        let content = UNMutableNotificationContent()
        content.title = "Take a moment"
        content.body = "Look back toward eye level and relax your shoulders."
        content.sound = .default
        UNUserNotificationCenter.current().add(.init(identifier:"still.nudge",content:content,trigger:nil))
    }
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions { [.banner,.sound] }
    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String:Any], replyHandler: @escaping ([String:Any])->Void) {
        let time = message["time"] as? Double ?? 0
        let hint = message["typing"] as? Bool == true
        Task { @MainActor in
            if hint && abs(Date().timeIntervalSince1970-time) < 8 { wristUntil = Date().addingTimeInterval(12) }
            replyHandler(["status":self.message])
        }
    }
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    nonisolated func sessionDidDeactivate(_ session: WCSession) { session.activate() }
}
