import SwiftUI
import UIKit
import Combine
import AVFoundation
import MediaPlayer

struct Show:View {
    @ObservedObject var store:Store; var preview:Bool; @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var grid=true; @State private var now=Date(); @State private var offset=0; @State private var busy=false; @State private var finished=false; @State private var task:Task<Void,Never>?
    @StateObject private var volume=VolumeTrigger()
    let timer=Timer.publish(every:0.20,on:.main,in:.common).autoconnect()
    var blackGrid:Bool { grid && !preview && store.config.gridMode != "Невидимая" }
    var body:some View { GeometryReader { g in ZStack {
        LockFace(store:store,date:now.addingTimeInterval(Double(offset)*60),canvas:g.size)
        if !grid && !preview { Color.clear.contentShape(Rectangle()).onTapGesture { if store.config.triggerMode != "Кнопки громкости" { start() } } }
        if grid && !preview { gridView(g.size) }
        if store.config.alert && !grid && !preview && Calendar.current.component(.second,from:now)>=55 { VStack { Spacer(); Capsule().fill(.cyan.opacity(0.35)).frame(width:80,height:3).blur(radius:3).padding(.bottom,8) }.allowsHitTesting(false) }
        if preview { VStack { HStack { Spacer(); Button("Закрыть") { dismiss() }.buttonStyle(.glass).padding(.top,65).padding(.trailing,15) }; Spacer() } }
        if !preview && store.config.triggerMode == "Кнопки громкости" { VolumeHost(controller:volume).frame(width:1,height:1).opacity(0.02).position(x:2,y:g.size.height-5).allowsHitTesting(false) }
    }.overlay { TwoFingerExit { dismiss() }.allowsHitTesting(false) }.simultaneousGesture(DragGesture(minimumDistance:90).onEnded { v in if v.translation.height>120 && v.startLocation.y<65 { dismiss() } }) }.ignoresSafeArea().toolbarVisibility(blackGrid ? .visible : .hidden, for: .statusBar).preferredColorScheme(blackGrid || store.topDark ? .dark : .light).onAppear { now=Date(); grid = !preview && !store.config.exact; UIApplication.shared.isIdleTimerDisabled=true; if !grid && !preview { prepare(0); armVolume() } }.onDisappear { task?.cancel(); volume.stop(); UIApplication.shared.isIdleTimerDisabled=false }.onReceive(timer) { now=$0 }.onChange(of:phase) { _,p in if p != .active { volume.stop() } else if !grid && !busy && !finished { armVolume() } }
    }
    func gridView(_ size:CGSize)->some View { ZStack(alignment:.topLeading) {
        if blackGrid { Color.black }
        let rows=store.config.zero ? 4 : 3
        let cellW=size.width/3; let cellH=size.height/CGFloat(rows)
        ForEach(0..<rows*3,id:\.self) { i in
            if i<9 || (store.config.zero && i==10) {
                let n=i==10 ? 0 : i+1
                Button { choose(n) } label: { ZStack { Color.clear; Text(String(n)).font(.system(size:36*size.width/440,weight:.light)).foregroundStyle(.white).opacity(store.config.gridMode == "Видимая" ? 1 : store.config.gridMode == "Полускрытая" ? (store.config.faint ?? 0.08) : 0) }.frame(width:cellW,height:cellH).contentShape(Rectangle()) }.buttonStyle(.plain).position(x:(CGFloat(i%3)+0.5)*cellW,y:(CGFloat(i/3)+0.5)*cellH)
            }
        }
    }.frame(width:size.width,height:size.height) }
    func choose(_ n:Int) { guard grid else{return}; now=Date(); prepare(n); grid=false; if store.config.haptics { UISelectionFeedbackGenerator().selectionChanged() }; armVolume() }
    func prepare(_ n:Int) { let c=store.config; let sign=c.direction == "Назад" ? 1 : -1; offset=sign*(n+c.extra); if c.exact { let cal=Calendar.current; let current=cal.component(.hour,from:now)*60+cal.component(.minute,from:now); let desired=c.targetHour*60+c.targetMinute; offset=sign==1 ? (desired-current+1440)%1440 : -((current-desired+1440)%1440) } }
    func armVolume() { if !preview && store.config.triggerMode == "Кнопки громкости" { volume.start { start() } } }
    func start() { guard !grid && !preview && !busy && !finished else{return}; busy=true; if store.config.triggerMode != "Касание" { UIImpactFeedbackGenerator(style:.light).impactOccurred() }; let c=store.config; task=Task { do { try await Task.sleep(for:.seconds(c.delay)); if c.animate { while offset != 0 { try Task.checkCancellation(); now=Date(); offset += offset>0 ? -1 : 1; if offset != 0 { try await Task.sleep(for:.seconds(1/max(1,c.speed))) } } } else { offset=0 }; now=Date(); finished=true; busy=false } catch { busy=false } } }
}
// Experimental: observe media-volume changes, not raw hardware events. No private API.
@MainActor final class VolumeTrigger:ObservableObject {
    let view=MPVolumeView(frame:CGRect(x:0,y:0,width:1,height:1)); private var observer:NSKeyValueObservation?; private var action:(()->Void)?; private var initial:Float=0; private var fired=false; private var active=false
    func start(_ callback:@escaping ()->Void) {
        stop(); let session=AVAudioSession.sharedInstance(); do { try session.setCategory(.ambient,options:[.mixWithOthers]); try session.setActive(true) } catch { return }
        initial=session.outputVolume; fired=false; active=true; action=callback
        observer=session.observe(\.outputVolume,options:[.new]) { [weak self] _,change in guard let value=change.newValue else{return}; DispatchQueue.main.async { self?.changed(value) } }
    }
    private func changed(_ value:Float) { guard active,!fired,abs(value-initial)>0.001 else{return}; fired=true; restore(); action?() }
    private func restore() { if let slider=view.subviews.compactMap({$0 as? UISlider}).first { slider.setValue(initial,animated:false); slider.sendActions(for:.valueChanged) } }
    func stop() { observer?.invalidate(); observer=nil; action=nil; if active { try? AVAudioSession.sharedInstance().setActive(false,options:.notifyOthersOnDeactivation) }; active=false; fired=false }
}
struct VolumeHost:UIViewRepresentable { let controller:VolumeTrigger; func makeUIView(context:Context)->MPVolumeView { controller.view }; func updateUIView(_ uiView:MPVolumeView,context:Context) {} }
