import Foundation
func g(_ degrees:Double) -> V {
    let x = degrees * .pi/180
    return V(sin(x),0,cos(x))*9.81
}
let ref = Reference(g(3),g(28))!
precondition(Reference(g(1),g(3)) == nil)
precondition(abs(ref.tilt(g(23))-20) < 0.001)
precondition(abs(ref.tilt(g(-7))+10) < 0.001)
var d = Desk()
func feed(_ range:ClosedRange<Int>, _ angle:Double, moving:Bool = false, typing:Bool = false) -> Int {
    range.reduce(0) { n,t in n + (d.read(Double(t),tilt:angle,moving:moving,typing:typing) ? 1 : 0) }
}
precondition(feed(0...19,20) == 0 && !d.active)
precondition(feed(20...32,20) == 0 && d.active)
precondition(feed(33...34,0) == 0 && d.low == 0)
precondition(feed(35...64,20) == 1)
precondition(feed(65...65,0) == 0)
precondition(feed(66...100,20) == 0)
precondition(feed(101...150,30,moving:true) == 0 && !d.active)
precondition(feed(151...155,0,typing:true) == 0 && d.active)
precondition(feed(160...160,25) == 0 && !d.active)
precondition(feed(161...500,22) == 1)
precondition(Wrist.resemblesTyping((0..<100).map{$0%8 == 0 ? 0.06 : 0.01}))
precondition(!Wrist.resemblesTyping(Array(repeating:0,count:100)))
precondition(!Wrist.resemblesTyping(Array(repeating:0.4,count:100)))
d = Desk()
precondition(feed(0...60,20) == 1)
precondition(feed(61...61,20,moving:true) == 0)
precondition(feed(62...71,0) == 0 && !d.active && !d.alerted)
precondition(feed(72...400,20) == 1)
print("Passed calibration, desk settling, glance, reminder, cooldown, movement, wrist hint, gap, sustained tilt and wrist pattern checks.")

precondition(Registration.accepts(URL(string:"https://stilldesk-link.vercel.app/meta?metaWearablesAction=register")!))
precondition(Registration.accepts(URL(string:"https://stilldesk-link.vercel.app/meta/callback")!))
for invalid in ["https://stilldesk-link.vercel.app.evil.example/meta", "http://stilldesk-link.vercel.app/meta", "https://stilldesk-link.vercel.app/metaphor", "stilldesk://unknown"] {
    precondition(!Registration.accepts(URL(string:invalid)!))
}
print("Passed registration URL checks.")
