import AlarmKit
import AVFoundation
import Contacts
import EventKit
import Photos
import SwiftUI

// Os Extras do iPod: relógios, cronômetro, calendário, trava, alarmes, fotos e vídeos.
// A árvore de menus segue a do DankPod (MIT, em Licenças); o desenho e o código são do Overtone.

// MARK: cronômetro
@MainActor @Observable final class CronoIpod: PecaIpod {
    static let eu = CronoIpod()
    private(set) var desde: Date?; private(set) var soma = 0.0; private(set) var voltas: [Double] = []; private(set) var topo = 0
    var total: Double { soma + (desde.map { Date.now.timeIntervalSince($0) } ?? 0) }
    var acesa: Bool { desde != nil }
    func centro() { if desde == nil { desde = .now } else { voltas.insert(total, at: 0); topo = 0 } }
    func toca() -> Bool { if let d = desde { soma += Date.now.timeIntervalSince(d); desde = nil } else { desde = .now }; return true }
    func seguraCentro() { if desde == nil { soma = 0; voltas = []; topo = 0 } }
    func gira(_ n: Int, _ v: Double) { topo = min(max(0, voltas.count - 3), max(0, topo + n)) }
    static func diz(_ s: Double) -> String { let c = Int(s * 100); return String(format: "%02d:%02d:%02d.%02d", c / 360_000, c / 6000 % 60, c / 100 % 60, c % 100) }
    func vista(_ u: CGFloat, _ tam: CGSize) -> AnyView { AnyView(VistaCrono(p: self, u: u, tam: tam)) }
}
private struct VistaCrono: View {
    let p: CronoIpod, u: CGFloat, tam: CGSize
    var body: some View {
        VStack(spacing: 0) {
            TimelineView(.animation(minimumInterval: 0.04, paused: p.desde == nil)) { _ in Text(CronoIpod.diz(p.total)).font(fi(37 * u, "Medium")).monospacedDigit().foregroundStyle(.white) }
                .frame(maxWidth: .infinity).frame(height: 78 * u).background(LinearGradient(colors: [Color(hex: "#4b515a"), Color(hex: "#16181b")], startPoint: .top, endPoint: .bottom))
            HStack { Label(p.desde == nil ? tr("Start", "Começar") : tr("Lap", "Volta"), systemImage: "smallcircle.filled.circle"); Spacer(); Label(p.desde == nil ? (p.soma > 0 ? tr("Hold center to clear", "Segure o meio: zera") : "") : tr("Stop", "Parar"), systemImage: p.desde == nil ? "" : "playpause.fill") }.font(fi(12 * u)).foregroundStyle(Color(hex: "#55585d")).padding(.horizontal, 12 * u).frame(height: 28 * u).background(Color(hex: "#e6e8eb"))
            VStack(spacing: 0) {
                ForEach(Array(p.voltas.enumerated().dropFirst(p.topo).prefix(5)), id: \.offset) { i, t in
                    let n = p.voltas.count - i, antes = i + 1 < p.voltas.count ? p.voltas[i + 1] : 0
                    HStack { Text(tr("Lap \(n)", "Volta \(n)")); Spacer(); Text(CronoIpod.diz(t - antes)).monospacedDigit() }.font(fi(15 * u)).padding(.horizontal, 12 * u).frame(height: 31 * u).overlay(alignment: .bottom) { Rectangle().fill(Color(hex: "#dcdee1")).frame(height: 0.7) }
                }
                Spacer(minLength: 0)
            }
        }.frame(width: tam.width, height: tam.height).background(.white).clipped()
    }
}

// MARK: relógios
@MainActor @Observable final class RelogiosIpod: PecaIpod {
    static let eu = RelogiosIpod()
    private(set) var l = UserDefaults.standard.stringArray(forKey: "ipodRelogios") ?? [TimeZone.current.identifier] { didSet { UserDefaults.standard.set(l, forKey: "ipodRelogios") } }
    private(set) var i = 0
    func gira(_ n: Int, _ v: Double) { i = min(l.count - 1, max(0, i + n)) }
    func centro() { Ipod.eu.opcoesRelogio(l[i], podeTirar: l.count > 1) }
    func poe(_ z: String) { if !l.contains(z) { l.append(z) }; i = l.firstIndex(of: z) ?? 0 }
    func tira(_ z: String) { if l.count > 1 { l.removeAll { $0 == z } }; i = min(i, l.count - 1) }
    static func nome(_ z: String) -> String { (z.split(separator: "/").last.map(String.init) ?? z).replacingOccurrences(of: "_", with: " ") }
    func vista(_ u: CGFloat, _ tam: CGSize) -> AnyView { AnyView(VistaRelogios(p: self, u: u, tam: tam)) }
}
private struct VistaRelogios: View {
    let p: RelogiosIpod, u: CGFloat, tam: CGSize
    var body: some View {
        let topo = max(0, min(p.i, p.l.count - 3)), h = tam.height / 3
        TimelineView(.periodic(from: .now, by: 1)) { x in
            VStack(spacing: 0) {
                ForEach(Array(p.l.enumerated().dropFirst(topo).prefix(3)), id: \.element) { i, z in
                    let f = TimeZone(identifier: z) ?? .current, on = i == p.i
                    HStack(spacing: 14 * u) {
                        Mostrador(q: x.date, z: f).frame(width: h * 0.82, height: h * 0.82)
                        VStack(alignment: .leading, spacing: 2 * u) { Text(RelogiosIpod.nome(z)).font(fi(17 * u)); Text(dia(x.date, f)).font(fi(12.5 * u, "")).opacity(0.75) }; Spacer(minLength: 0)
                        Text(hora(x.date, f)).font(fi(20 * u, "Medium")).monospacedDigit()
                    }.lineLimit(1).padding(.horizontal, 12 * u).frame(height: h).foregroundStyle(on ? .white : .black).background { if on { Azul() } }
                }
                Spacer(minLength: 0)
            }
        }.frame(width: tam.width, height: tam.height).background(.white)
    }
    private func hora(_ d: Date, _ z: TimeZone) -> String { var f = Date.FormatStyle(timeZone: z).hour().minute(); f.locale = Ipod.eu.local; return d.formatted(f) }
    private func dia(_ d: Date, _ z: TimeZone) -> String {
        var c = Calendar.current; let a = c.startOfDay(for: d); c.timeZone = z; let k = c.dateComponents([.year, .month, .day], from: d), h = Calendar.current.date(from: k).map { Calendar.current.dateComponents([.day], from: a, to: $0).day ?? 0 } ?? 0
        return h == 0 ? tr("Today", "Hoje") : h > 0 ? tr("Tomorrow", "Amanhã") : tr("Yesterday", "Ontem")
    }
}
/// O mostrador: branco de dia, preto de noite.
private struct Mostrador: View {
    let q: Date, z: TimeZone
    var body: some View {
        let k = Calendar.current.dateComponents(in: z, from: q), h = Double(k.hour ?? 0), m = Double(k.minute ?? 0), s = Double(k.second ?? 0), dia = h >= 6 && h < 18
        Canvas { c, t in
            let r = min(t.width, t.height) / 2, o = CGPoint(x: t.width / 2, y: t.height / 2), tinta: Color = dia ? .black : .white
            let cara = Path(ellipseIn: CGRect(x: o.x - r + 1, y: o.y - r + 1, width: 2 * r - 2, height: 2 * r - 2))
            c.fill(cara, with: .linearGradient(Gradient(colors: dia ? [.white, Color(hex: "#d5d8dc")] : [Color(hex: "#4a4e55"), Color(hex: "#0c0d0f")]), startPoint: CGPoint(x: o.x, y: 0), endPoint: CGPoint(x: o.x, y: t.height)))
            c.stroke(cara, with: .color(Color(hex: "#7d828a")), lineWidth: 1.6)
            func risco(_ g: Double, _ a: CGFloat, _ b: CGFloat, _ w: CGFloat, _ cor: Color) { let x = g * .pi / 180; var p = Path(); p.move(to: CGPoint(x: o.x + sin(x) * r * a, y: o.y - cos(x) * r * a)); p.addLine(to: CGPoint(x: o.x + sin(x) * r * b, y: o.y - cos(x) * r * b)); c.stroke(p, with: .color(cor), style: StrokeStyle(lineWidth: w, lineCap: .round)) }
            for i in 0..<12 { risco(Double(i) * 30, i % 3 == 0 ? 0.7 : 0.78, 0.86, i % 3 == 0 ? 2 : 1, tinta.opacity(0.8)) }
            risco((h.truncatingRemainder(dividingBy: 12) + m / 60) * 30, -0.08, 0.46, 3, tinta); risco((m + s / 60) * 6, -0.08, 0.7, 2, tinta); risco(s * 6, -0.14, 0.74, 1, Color(hex: "#e0342b"))
            c.fill(Path(ellipseIn: CGRect(x: o.x - 2.5, y: o.y - 2.5, width: 5, height: 5)), with: .color(Color(hex: "#e0342b")))
        }.accessibilityHidden(true)
    }
}

// MARK: calendário
@MainActor @Observable final class CalendarioIpod: PecaIpod {
    private(set) var dia = Calendar.current.startOfDay(for: .now); private(set) var cheios: Set<Int> = []; private(set) var pode = false
    @ObservationIgnored private let loja = EKEventStore()
    @ObservationIgnored private var visto: Date?
    init() { Task { pode = (try? await loja.requestFullAccessToEvents()) ?? false; visto = nil; le() } }
    private var mes: DateInterval { Calendar.current.dateInterval(of: .month, for: dia) ?? DateInterval(start: dia, duration: 86_400) }
    private func le() {
        let m = mes; if !pode || visto == m.start { return }; visto = m.start; var s = Set<Int>(); let c = Calendar.current
        for e in loja.events(matching: loja.predicateForEvents(withStart: m.start, end: m.end, calendars: nil)) { var d = max(c.startOfDay(for: e.startDate), m.start); let f = min(e.endDate ?? e.startDate, m.end); repeat { s.insert(c.component(.day, from: d)); d = c.date(byAdding: .day, value: 1, to: d) ?? m.end } while d < f }
        cheios = s
    }
    func gira(_ n: Int, _ v: Double) { dia = Calendar.current.date(byAdding: .day, value: n, to: dia) ?? dia; le() }
    func lado(_ n: Int) -> Bool { dia = Calendar.current.date(byAdding: .month, value: n, to: dia) ?? dia; le(); return true }
    func centro() {
        let f = Calendar.current.date(byAdding: .day, value: 1, to: dia) ?? dia, l = pode ? loja.events(matching: loja.predicateForEvents(withStart: dia, end: f, calendars: nil)) : []
        Ipod.eu.abreDia(dia.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(Ipod.eu.local)), pode ? l.map { ($0.title ?? "", $0.isAllDay ? tr("All day", "Dia todo") : $0.startDate.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(Ipod.eu.local))) } : nil)
    }
    func vista(_ u: CGFloat, _ tam: CGSize) -> AnyView { AnyView(VistaCalendario(p: self, u: u, tam: tam)) }
}
private struct VistaCalendario: View {
    let p: CalendarioIpod, u: CGFloat, tam: CGSize
    var body: some View {
        var c = Calendar.current; c.locale = Ipod.eu.local
        let m = c.dateInterval(of: .month, for: p.dia)?.start ?? p.dia, n = c.range(of: .day, in: .month, for: p.dia)?.count ?? 30, vao = (c.component(.weekday, from: m) - c.firstWeekday + 7) % 7
        let hoje = c.isDate(p.dia, equalTo: .now, toGranularity: .month) ? c.component(.day, from: .now) : 0, sel = c.component(.day, from: p.dia), nomes = c.veryShortStandaloneWeekdaySymbols, linhas = (vao + n + 6) / 7
        let L = tam.width / 7, A = (tam.height - 50 * u) / CGFloat(linhas)
        return VStack(spacing: 0) {
            Text(p.dia.formatted(Date.FormatStyle().month(.wide).year().locale(Ipod.eu.local))).font(fi(15 * u)).frame(height: 28 * u)
            HStack(spacing: 0) { ForEach(0..<7, id: \.self) { i in Text(nomes[(i + c.firstWeekday - 1) % 7]).font(fi(11 * u)).foregroundStyle(.gray).frame(width: L) } }.frame(height: 22 * u)
            ForEach(0..<linhas, id: \.self) { y in
                HStack(spacing: 0) { ForEach(0..<7, id: \.self) { x in
                    let d = y * 7 + x - vao + 1, ha = d >= 1 && d <= n, on = d == sel
                    ZStack { if ha { if on { Azul() } else if d == hoje { Color(hex: "#cfe4f6") }; Text("\(d)").font(fi(15 * u)).foregroundStyle(on ? .white : .black); if p.cheios.contains(d) { Rectangle().fill(on ? .white : Color(hex: "#2f86d8")).frame(width: 5 * u, height: 5 * u).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing).padding(3 * u) } } else { Color(hex: "#eceef0") } }
                        .frame(width: L, height: A).overlay(alignment: .trailing) { Rectangle().fill(Color(hex: "#d3d5d9")).frame(width: 0.6) }.overlay(alignment: .top) { Rectangle().fill(Color(hex: "#d3d5d9")).frame(height: 0.6) }
                } }
            }
        }.frame(width: tam.width, height: tam.height, alignment: .top).background(.white)
    }
}

// MARK: contatos
struct ContatoIpod: Sendable { let n, org: String, l: [(String, String)] }
/// Lidos só pra mostrar na tela. Nada sai do iPhone.
func leContatos() async -> [ContatoIpod]? {
    await Task.detached {
        let s = CNContactStore(); guard (try? await s.requestAccess(for: .contacts)) == true else { return nil }
        let k: [any CNKeyDescriptor] = [CNContactFormatter.descriptorForRequiredKeys(for: .fullName), CNContactOrganizationNameKey as any CNKeyDescriptor, CNContactPhoneNumbersKey as any CNKeyDescriptor, CNContactEmailAddressesKey as any CNKeyDescriptor]
        let r = CNContactFetchRequest(keysToFetch: k); r.sortOrder = .userDefault; var l: [ContatoIpod] = []
        try? s.enumerateContacts(with: r) { c, _ in
            let n = CNContactFormatter.string(from: c, style: .fullName) ?? c.organizationName; if n.isEmpty { return }
            l.append(ContatoIpod(n: n, org: c.organizationName, l: c.phoneNumbers.map { (CNLabeledValue<NSString>.localizedString(forLabel: $0.label ?? ""), $0.value.stringValue) } + c.emailAddresses.map { (CNLabeledValue<NSString>.localizedString(forLabel: $0.label ?? ""), $0.value as String) }))
        }
        return l
    }.value
}

// MARK: a trava de quatro números
@MainActor @Observable final class SegredoIpod: PecaIpod {
    enum Fase { case nova, trancado }
    let fase: Fase; private(set) var d = [0, 0, 0, 0]; private(set) var i = 0; private(set) var errou = false
    @ObservationIgnored private let feito: () -> Void
    init(_ f: Fase, feito: @escaping () -> Void = {}) { fase = f; self.feito = feito }
    static var guardado: String { get { UserDefaults.standard.string(forKey: "ipodSegredo") ?? "" } set { UserDefaults.standard.set(newValue, forKey: "ipodSegredo") } }
    private(set) var aberto = false
    var prende: Bool { fase == .trancado && !aberto }
    func gira(_ n: Int, _ v: Double) { errou = false; d[i] = ((d[i] + n) % 10 + 10) % 10 }
    func lado(_ n: Int) -> Bool { i = min(3, max(0, i + n)); return true }
    func centro() {
        if i < 3 { i += 1; return }; let t = d.map(String.init).joined()
        if fase == .nova { Self.guardado = t; feito() } else if t == Self.guardado { aberto = true; Ipod.eu.menu() } else { errou = true; i = 0; d = [0, 0, 0, 0]; UINotificationFeedbackGenerator().notificationOccurred(.error) }
    }
    func vista(_ u: CGFloat, _ tam: CGSize) -> AnyView { AnyView(VistaSegredo(p: self, u: u, tam: tam)) }
}
private struct VistaSegredo: View {
    let p: SegredoIpod, u: CGFloat, tam: CGSize
    var body: some View {
        VStack(spacing: 14 * u) {
            Image(systemName: p.fase == .nova ? "lock.open.fill" : "lock.fill").font(.system(size: 36 * u)).foregroundStyle(LinearGradient(colors: [Color(hex: "#8a9099"), Color(hex: "#3b3f45")], startPoint: .top, endPoint: .bottom))
            Text(p.errou ? tr("Incorrect combination", "Combinação errada") : p.fase == .nova ? tr("Enter new combination", "Nova combinação") : tr("Enter combination", "Digite a combinação")).font(fi(14 * u)).foregroundStyle(p.errou ? Color(hex: "#c8281c") : .black)
            HStack(spacing: 10 * u) { ForEach(0..<4, id: \.self) { k in Text("\(p.d[k])").font(fi(30 * u)).foregroundStyle(k == p.i ? .white : .black).frame(width: 44 * u, height: 52 * u).background { if k == p.i { Azul() } else { Color(hex: "#e6e8eb") } }.clipShape(RoundedRectangle(cornerRadius: 5 * u)).overlay(RoundedRectangle(cornerRadius: 5 * u).strokeBorder(Color(hex: "#9a9ea5"), lineWidth: 1)) } }
            if p.fase == .trancado { Text(tr("Forgot it? Close the app and open it again.", "Esqueceu? Feche o app e abra de novo.")).font(fi(11 * u, "")).foregroundStyle(.gray) }
        }.frame(width: tam.width, height: tam.height).background(.white)
    }
}

// MARK: alarmes
struct AlarmeIpod: Codable, Identifiable, Equatable { var id = UUID(); var h = 7, m = 0, liga = true, rep = 0; @MainActor var hora: String { Ipod.horaCurta(h, m) } }
private struct SemDados: AlarmMetadata {}
/// Os alarmes são do iOS: tocam mesmo com o app fechado e o iPhone no silencioso.
@MainActor @Observable final class AlarmesIpod {
    static let eu = AlarmesIpod()
    private(set) var l: [AlarmeIpod] = (UserDefaults.standard.data(forKey: "ipodAlarmes").flatMap { try? JSONDecoder().decode([AlarmeIpod].self, from: $0) }) ?? [] { didSet { UserDefaults.standard.set(try? JSONEncoder().encode(l), forKey: "ipodAlarmes") } }
    static var reps: [String] { [tr("Once", "Uma vez"), tr("Every day", "Todo dia"), tr("Weekdays", "Dias úteis"), tr("Weekends", "Fim de semana")] }
    func poe(_ a: AlarmeIpod) { if let i = l.firstIndex(where: { $0.id == a.id }) { l[i] = a } else { l.append(a) }; let antes = fila; fila = Task { await antes?.value; if l.contains(a) { await marca(a) } } }
    @ObservationIgnored private var fila: Task<Void, Never>?
    /// O de uma vez só que já tocou fica desligado.
    func arruma() { guard let v = try? AlarmManager.shared.alarms else { return }; for i in l.indices where l[i].liga && l[i].rep == 0 && !v.contains(where: { $0.id == l[i].id }) { l[i].liga = false } }
    func tira(_ a: AlarmeIpod) { l.removeAll { $0.id == a.id }; try? AlarmManager.shared.cancel(id: a.id) }
    private func marca(_ a: AlarmeIpod) async {
        try? AlarmManager.shared.cancel(id: a.id); if !a.liga { return }
        let dias: [[Locale.Weekday]] = [[], [.sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday], [.monday, .tuesday, .wednesday, .thursday, .friday], [.saturday, .sunday]]
        do {
            guard try await AlarmManager.shared.requestAuthorization() == .authorized else { desliga(a); Recado.eu.diz(tr("Allow alarms in iPhone Settings", "Permita alarmes nos Ajustes do iPhone")); return }
            let aviso = AlarmPresentation.Alert(title: "iPod", stopButton: AlarmButton(text: LocalizedStringResource(stringLiteral: tr("Stop", "Parar")), textColor: .white, systemImageName: "stop.fill"))
            let quando = Alarm.Schedule.relative(.init(time: .init(hour: a.h, minute: a.m), repeats: a.rep == 0 ? .never : .weekly(dias[a.rep])))
            _ = try await AlarmManager.shared.schedule(id: a.id, configuration: .alarm(schedule: quando, attributes: AlarmAttributes<SemDados>(presentation: AlarmPresentation(alert: aviso), metadata: SemDados(), tintColor: .blue)))
        } catch { desliga(a); Recado.eu.diz(tr("The alarm could not be set", "Não deu pra marcar o alarme")) }
    }
    private func desliga(_ a: AlarmeIpod) { if let i = l.firstIndex(where: { $0.id == a.id }) { l[i].liga = false }; Ipod.eu.atualiza() }
}
/// Acerta a hora com a roda: primeiro a hora, depois o minuto.
@MainActor @Observable final class HoraIpod: PecaIpod {
    private(set) var h: Int; private(set) var m: Int; private(set) var campo = 0
    @ObservationIgnored private let feito: (Int, Int) -> Void
    init(_ h: Int, _ m: Int, feito: @escaping (Int, Int) -> Void) { self.h = h; self.m = m; self.feito = feito }
    func gira(_ n: Int, _ v: Double) { if campo == 0 { h = ((h + n) % 24 + 24) % 24 } else { m = ((m + n) % 60 + 60) % 60 } }
    func lado(_ n: Int) -> Bool { campo = n > 0 ? 1 : 0; return true }
    func centro() { if campo == 0 { campo = 1 } else { feito(h, m); Ipod.eu.menu() } }
    func vista(_ u: CGFloat, _ tam: CGSize) -> AnyView {
        AnyView(VStack(spacing: 14 * u) {
            HStack(spacing: 8 * u) { casa(String(format: "%02d", h), campo == 0, u); Text(":").font(fi(34 * u)); casa(String(format: "%02d", m), campo == 1, u) }
            Text(Ipod.horaCurta(h, m)).font(fi(14 * u, "")).foregroundStyle(.gray)
        }.frame(width: tam.width, height: tam.height).background(.white))
    }
    private func casa(_ t: String, _ on: Bool, _ u: CGFloat) -> some View { Text(t).font(fi(38 * u)).monospacedDigit().foregroundStyle(on ? .white : .black).frame(width: 76 * u, height: 62 * u).background { if on { Azul() } else { Color(hex: "#e6e8eb") } }.clipShape(RoundedRectangle(cornerRadius: 6 * u)).overlay(RoundedRectangle(cornerRadius: 6 * u).strokeBorder(Color(hex: "#9a9ea5"), lineWidth: 1)) }
}

// MARK: fotos e vídeos
@MainActor @Observable final class FotosIpod: PecaIpod {
    let video: Bool; private(set) var l: PHFetchResult<PHAsset>?; private(set) var negado = false
    private(set) var i = 0; private(set) var aberta = false; private(set) var passa = false; private(set) var tocador: AVPlayer?
    static let cols = 5
    @ObservationIgnored private var anda: Task<Void, Never>?
    @ObservationIgnored private var pede: Task<Void, Never>?
    init(video: Bool) {
        self.video = video
        Task {
            let s = await PHPhotoLibrary.requestAuthorization(for: .readWrite); if s != .authorized && s != .limited { negado = true; return }
            let o = PHFetchOptions(); o.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]; l = PHAsset.fetchAssets(with: video ? .video : .image, options: o)
        }
    }
    var quantas: Int { l?.count ?? 0 }
    var acesa: Bool { passa || tocador?.timeControlStatus == .playing }
    func gira(_ n: Int, _ v: Double) {
        if tocador != nil { Ipod.eu.volume(n); return }; if quantas == 0 { return }
        i = min(quantas - 1, max(0, i + n * (!aberta && v > 26 ? 5 : 1)))
    }
    func centro() { if quantas == 0 { return }; if video { if tocador == nil { abreVideo() } else { _ = toca() } } else if !aberta { aberta = true } else { passa ? para() : comeca() } }
    func lado(_ n: Int) -> Bool {
        if let t = tocador { t.seek(to: CMTime(seconds: max(0, t.currentTime().seconds + Double(n) * 10), preferredTimescale: 600)); return true }
        if aberta { i = min(quantas - 1, max(0, i + n)); return true }; return false
    }
    func toca() -> Bool { guard let t = tocador else { return false }; t.timeControlStatus == .paused ? t.play() : t.pause(); return true }
    func menu() -> Bool { if passa { para(); return true }; if tocador != nil { fecha(); return true }; if aberta { aberta = false; return true }; return false }
    func some() { para(); fecha() }
    private func comeca() { passa = true; anda = Task { while !Task.isCancelled { try? await Task.sleep(for: .seconds(4)); if Task.isCancelled { return }; withAnimation(.easeInOut(duration: 0.8)) { i = i + 1 < quantas ? i + 1 : 0 } } } }
    private func para() { passa = false; anda?.cancel(); anda = nil }
    private func fecha() { pede?.cancel(); pede = nil; tocador?.pause(); tocador = nil }
    private func abreVideo() {
        guard let a = l?.object(at: i), pede == nil else { return }
        pede = Task {
            let o = PHVideoRequestOptions(); o.isNetworkAccessAllowed = true
            let p: AVPlayerItem? = await withCheckedContinuation { c in PHImageManager.default().requestPlayerItem(forVideo: a, options: o) { @Sendable p, _ in nonisolated(unsafe) let q = p; c.resume(returning: q) } }
            pede = nil; guard let p, !Task.isCancelled else { return }; Tocador.eu.cede(); if Livros.eu.ligado { Livros.eu.pausa(true) }; Tocador.eu.ligaSessao(); let t = AVPlayer(playerItem: p); tocador = t; t.play()
        }
    }
    func vista(_ u: CGFloat, _ tam: CGSize) -> AnyView { AnyView(VistaFotos(p: self, u: u, tam: tam)) }
}
private struct VistaFotos: View {
    let p: FotosIpod, u: CGFloat, tam: CGSize
    var body: some View {
        let n = FotosIpod.cols, L = tam.width / CGFloat(n), linhas = Int(ceil(tam.height / L)), topo = max(0, min(p.i / n - 1, (p.quantas + n - 1) / n - Int(tam.height / L)))
        ZStack {
            Color.black
            if p.negado { aviso(tr("Allow Photos in iPhone Settings", "Permita as Fotos nos Ajustes do iPhone")) } else if p.l != nil, p.quantas == 0 { aviso(tr("Nothing here yet", "Nada aqui ainda")) } else if let l = p.l {
                if let t = p.tocador { TelaVideo(t: t) } else if p.aberta { UmaFoto(a: l.object(at: p.i), lado: tam.width * 3, cheia: false).id(p.i).transition(.opacity) } else {
                    VStack(spacing: 0) { ForEach(0..<linhas, id: \.self) { y in HStack(spacing: 0) { ForEach(0..<n, id: \.self) { x in
                        let k = (topo + y) * n + x
                        ZStack { if k < p.quantas { let a = l.object(at: k); UmaFoto(a: a, lado: L * 3, cheia: true).id(a.localIdentifier).overlay(alignment: .bottomTrailing) { if p.video { Text(relogio(a.duration)).font(fi(9 * u)).foregroundStyle(.white).shadow(radius: 1).padding(3 * u) } }.overlay { if k == p.i { Rectangle().strokeBorder(Color(hex: "#ffd23c"), lineWidth: 3 * u) } } } }.frame(width: L - 2, height: L - 2).clipped().padding(1)
                    } } } }.frame(height: tam.height, alignment: .top)
                }
            } else { aviso(tr("Loading", "Carregando")) }
        }.frame(width: tam.width, height: tam.height).clipped()
    }
    private func aviso(_ t: String) -> some View { Text(t).font(fi(14 * u, "")).foregroundStyle(.white.opacity(0.7)).multilineTextAlignment(.center).padding(20 * u) }
}
private struct UmaFoto: View {
    let a: PHAsset, lado: CGFloat, cheia: Bool
    @State private var i: UIImage?
    var body: some View {
        Color.clear.overlay { if let i { Image(uiImage: i).resizable().aspectRatio(contentMode: cheia ? .fill : .fit) } else { Color(white: 0.15) } }
            .task(id: a.localIdentifier) {
                let o = PHImageRequestOptions(); o.isNetworkAccessAllowed = true; o.deliveryMode = .opportunistic; o.resizeMode = .fast
                let fotos = AsyncStream(UIImage.self) { c in
                    let id = PHImageManager.default().requestImage(for: a, targetSize: CGSize(width: lado, height: lado), contentMode: cheia ? .aspectFill : .aspectFit, options: o) { @Sendable x, q in if let x { c.yield(x) }; if q?[PHImageResultIsDegradedKey] as? Bool != true { c.finish() } }
                    c.onTermination = { _ in PHImageManager.default().cancelImageRequest(id) }
                }
                for await x in fotos { i = x }
            }
    }
}
private struct TelaVideo: UIViewRepresentable {
    let t: AVPlayer
    final class V: UIView { override class var layerClass: AnyClass { AVPlayerLayer.self } }
    func makeUIView(context: Context) -> V { let v = V(); (v.layer as? AVPlayerLayer)?.player = t; return v }
    func updateUIView(_ v: V, context: Context) { (v.layer as? AVPlayerLayer)?.player = t }
}
