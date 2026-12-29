import AVKit
import AVFoundation
import MediaPlayer
import SwiftUI

/// O volume é o do próprio iPhone, o mesmo dos botões do lado.
@MainActor @Observable final class Volume {
    static let eu = Volume()
    private(set) var v: Double = Double(AVAudioSession.sharedInstance().outputVolume)
    @ObservationIgnored let vista = MPVolumeView(frame: CGRect(x: -2000, y: -2000, width: 80, height: 20))
    @ObservationIgnored private var olho: NSKeyValueObservation?
    @ObservationIgnored private var mexi = Date.distantPast
    init() { olho = AVAudioSession.sharedInstance().observe(\.outputVolume, options: [.new]) { _, m in let n = Double(m.newValue ?? 0); Task { @MainActor in if Date.now.timeIntervalSince(Volume.eu.mexi) > 0.4 { Volume.eu.v = n }; Ligados.eu.conta() } } }
    func poe(_ n: Double) { v = min(1, max(0, n)); mexi = .now; (vista.subviews.first { $0 is UISlider } as? UISlider)?.value = Float(v) }
}
/// A peça do iOS que muda o volume precisa estar na tela, mesmo sem aparecer.
struct VolumeEscondido: UIViewRepresentable { func makeUIView(context: Context) -> UIView { let v = Volume.eu.vista; v.alpha = 0.01; return v }; func updateUIView(_ v: UIView, context: Context) {} }

/// O botão de AirPlay do iOS, transparente, por cima do nosso desenho.
struct AirPlay: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView { let v = AVRoutePickerView(); v.tintColor = .clear; v.activeTintColor = .clear; v.prioritizesVideoDevices = false; return v }
    func updateUIView(_ v: AVRoutePickerView, context: Context) {}
}
