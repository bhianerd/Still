import SwiftUI

@main struct StillApp: App {
    @StateObject var coach = Coach()
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup {
            Dashboard(c:coach)
                .onOpenURL { url in Task { await coach.link.open(url) } }
        }
        .onChange(of: phase) { _, now in if now == .active { coach.becameActive() } }
    }
}

struct Dashboard: View {
    @ObservedObject var c: Coach
    let ink = Color(red:0.07,green:0.18,blue:0.17)
    let mint = Color(red:0.69,green:0.94,blue:0.77)
    var body: some View {
        ZStack {
            Color(red:0.96,green:0.96,blue:0.92).ignoresSafeArea()
            ScrollView {
                VStack(spacing:20) {
                    HStack {
                        Text("Still").font(.system(size:42,weight:.medium,design:.serif))
                        Spacer()
                        Label(c.live ? "Live" : "Offline",systemImage:"eyeglasses").font(.subheadline.bold())
                    }
                    VStack(spacing:12) {
                        ZStack {
                            Circle().stroke(.white.opacity(0.13),lineWidth:8)
                            Circle().trim(from:0,to:c.angle == nil ? 0 : max(0.012,c.progress))
                                .stroke(c.progress > 0 ? Color.orange : mint, style:.init(lineWidth:8,lineCap:.round)).rotationEffect(.degrees(-90))
                            VStack {
                                if let angle = c.angle {
                                    Text("\(Int(angle.rounded()))°").font(.system(size:56,weight:.medium,design:.rounded)).monospacedDigit()
                                    Text("Head tilt").font(.caption)
                                } else {
                                    Image(systemName:"person.crop.circle").font(.system(size:60)).foregroundStyle(mint)
                                }
                            }
                        }.frame(width:180,height:180).padding(10)
                        Text(c.message).font(.title3.bold())
                        Text(c.typing && c.live ? "Watch · Possible typing" : "Ray-Ban Meta · Gen 2").foregroundStyle(mint).font(.subheadline)
                    }.multilineTextAlignment(.center).padding(24).frame(maxWidth:.infinity).foregroundStyle(.white).background(ink,in:.rect(cornerRadius:32))
                    if !c.live {
                        Text("Accept the Still beta invitation and select Beta in Meta AI before connecting. Still uses motion only, without the camera or microphone.")
                        action(c.monitoring ? "Connect again" : "Connect glasses") { c.start() }
                    } else if !c.calibrated {
                        Text(c.downStep ? "2 of 2   ·   Nod down about 25° without turning your head." : "1 of 2   ·   Sit comfortably and look straight at your screen.")
                        if !c.cue.isEmpty { Text(c.cue).bold() }
                        action(c.downStep ? "Save downward angle" : "Save upright angle") { c.calibrate() }
                            .disabled(c.cue.hasPrefix("Hold"))
                    } else {
                        HStack {
                            Label("Nudges today",systemImage:"bell")
                            Spacer()
                            Text("\(c.count)").bold()
                        }
                        Text("After you settle, a 15° downward tilt for 30 seconds triggers one reminder. Moving pauses tracking.")
                        action(c.snoozed ? "Resume nudges" : "Quiet for 30 minutes") { c.toggleQuiet() }
                        Button("Recalibrate looking straight ahead") { c.calibrate() }
                    }
                    if c.notificationsOff { Text("Enable notifications for Still in Settings to receive reminders.").bold() }
                    if c.monitoring { Button("Stop monitoring") { c.stop() }.padding(.bottom) }
                }.padding(22).foregroundStyle(ink)
            }
        }.tint(ink).preferredColorScheme(.light)
    }
    func action(_ title:String,_ block:@escaping ()->Void) -> some View {
        Button(action:block) {
            Text(title).bold().padding().frame(maxWidth:.infinity).background(mint,in:Capsule())
        }
    }
}
