import Foundation
import simd

typealias V = SIMD3<Double>

struct Reference: Codable {
    let upright: V
    let forward: V
    init?(_ level: V, _ down: V) {
        let u = normalize(level), d = normalize(down)
        let angle = acos(dot(u,d)) * 180 / .pi
        guard (12...65).contains(angle) else { return nil }
        upright = u
        forward = normalize(d - dot(d,u)*u)
    }
    func tilt(_ g: V) -> Double {
        atan2(dot(g,forward), dot(g,upright)) * 180 / .pi
    }
}

struct Desk {
    var last: Double?
    var settled = 0.0
    var low = 0.0
    var active = false
    var alerted = false
    var lastCue = -Double.infinity
    mutating func read(_ t: Double, tilt: Double, moving: Bool, typing: Bool, limit: Double = 15) -> Bool {
        let dt = t - (last ?? t)
        last = t
        if moving || dt > 1 || dt < 0 {
            settled = 0
            active = false
            low = 0
            return false
        }
        settled += dt
        active = active || settled >= (typing ? 4 : 20)
        // Returning upright re-arms the reminder even while still settling.
        if tilt < limit - 4 { alerted = false }
        guard active else { return false }
        if tilt < limit - 4 {
            low = 0
            alerted = false
        } else if tilt >= limit {
            low += dt
        }
        guard low >= 30, !alerted, t - lastCue >= 180 else { return false }
        lastCue = t
        alerted = true
        return true
    }
}

struct Wrist {
    // Four seconds of gravity-corrected acceleration magnitude at 25 Hz, in g.
    static func resemblesTyping(_ a: [Double]) -> Bool {
        guard a.count >= 100, a.max()! < 0.32 else { return false }
        var bursts = 0, high = false
        for x in a {
            if x > 0.035 && !high { bursts += 1; high = true }
            if x < 0.02 { high = false }
        }
        return (5...32).contains(bursts)
    }
}
