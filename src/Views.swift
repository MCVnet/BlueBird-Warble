import SwiftUI
import UniformTypeIdentifiers

import SuiteCore
import SuiteDesign

private let warble = ModuleIdentity(
    suiteName: Bundle.main.object(forInfoDictionaryKey: "SuiteName") as? String ?? "BlueBird - Tool Suite",
    moduleName: Bundle.main.object(forInfoDictionaryKey: "SuiteModuleName") as? String ?? "BlueBird - Warble",
    appName: appName,
    symbol: Bundle.main.object(forInfoDictionaryKey: "SuiteSymbol") as? String ?? "waveform",
    accent: UInt32(Bundle.main.object(forInfoDictionaryKey: "SuiteAccent") as? String ?? "", radix: 16) ?? 0x2871C7
)
private func suiteTheme(_ id: String?) -> BluebirdTheme {
    BluebirdTheme.presets.first { $0.id == id } ?? .system
}
var brand: Color {
    let theme = suiteTheme(UserDefaults.standard.string(forKey: "suiteTheme"))
    return theme.customSurfaces ? theme.accent.color : warble.tint
}

// MARK: - Recording pill

struct Waveform: View {
    var levels: [CGFloat]
    var color: Color = .white
    var body: some View {
        HStack(spacing: 2.5) {
            ForEach(levels.indices, id: \.self) { i in
                Capsule().fill(color).frame(width: 2.5, height: 3 + levels[i] * 19)
            }
        }
        .frame(height: 24)
        .animation(.linear(duration: 0.05), value: levels)
    }
}

/// Dark capsule with cancel, live waveform and stop, like a system recording indicator.
struct RecordingPill: View {
    @ObservedObject var s: Studio
    var cancel: () -> Void
    var stop: () -> Void
    var body: some View {
        HStack(spacing: 10) {
            Button(action: cancel) {
                Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).foregroundStyle(.white.opacity(0.75))
                    .frame(width: 22, height: 22).background(.white.opacity(0.14), in: Circle())
            }.buttonStyle(.plain).help("Verwerfen")
            Waveform(levels: s.levels)
            Button(action: stop) {
                RoundedRectangle(cornerRadius: 2.5).fill(.white).frame(width: 9, height: 9)
                    .frame(width: 24, height: 24).background(.red, in: Circle())
            }.buttonStyle(.plain).help("Beenden")
        }
        .padding(.horizontal, 9).frame(height: 40)
        .background(Color(white: 0.09).opacity(0.94), in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.08)))
        .shadow(color: .black.opacity(0.25), radius: 8, y: 3)
    }
}

struct TranscribingPill: View {
    var label = "Transkribiere …"
    var body: some View {
        HStack(spacing: 8) {
            ProgressView().controlSize(.small).tint(.white)
            Text(label).font(.system(size: 13, weight: .medium)).foregroundStyle(.white)
        }
        .padding(.horizontal, 16).frame(height: 36)
        .background(Color(white: 0.09).opacity(0.94), in: Capsule())
        .shadow(color: .black.opacity(0.25), radius: 8, y: 3)
    }
}

struct PillHost: View {
    @ObservedObject var s: Studio
    var body: some View {
        ZStack {
            if s.phase == .dictating {
                RecordingPill(s: s, cancel: { s.finishDictation(cancel: true) }, stop: { s.finishDictation(cancel: false) })
            } else if s.busy {
                TranscribingPill(label: s.pillLabel)
            } else if let notice = s.notice {
                Text(notice).font(.system(size: 13, weight: .medium)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.8)
                    .padding(.horizontal, 16).frame(height: 36)
                    .background(Color(white: 0.09).opacity(0.94), in: Capsule())
                    .shadow(color: .black.opacity(0.25), radius: 8, y: 3)
            }
        }
        .frame(width: 250, height: 52)
    }
}

// MARK: - Edit selection

struct EditAction: Identifiable {
    let title: String, symbol: String, prompt: String
    var id: String { title }
    static let all = [
        EditAction(title: "Besser formulieren", symbol: "wand.and.stars", prompt: "Verbessere Stil und Lesbarkeit. Behalte Bedeutung, Ton und Sprache bei."),
        EditAction(title: "Rechtschreibung", symbol: "textformat.abc", prompt: "Korrigiere nur Rechtschreibung, Grammatik und Zeichensetzung."),
        EditAction(title: "Kürzen", symbol: "arrow.down.right.and.arrow.up.left", prompt: "Kürze den Text deutlich und behalte die Kernaussagen."),
        EditAction(title: "Erweitern", symbol: "arrow.up.left.and.arrow.down.right", prompt: "Formuliere den Text ausführlicher und konkreter, ohne neue Fakten zu erfinden."),
        EditAction(title: "Professionell", symbol: "briefcase", prompt: "Formuliere den Text professionell und sachlich."),
        EditAction(title: "Locker", symbol: "face.smiling", prompt: "Formuliere den Text locker und freundlich."),
        EditAction(title: "Stichpunkte", symbol: "list.bullet", prompt: "Fasse den Text als Stichpunktliste zusammen. Beginne jede Zeile mit „- “."),
        EditAction(title: "To-do-Liste", symbol: "checklist", prompt: "Wandle den Text in eine To-do-Liste um. Beginne jede Zeile mit „- [ ] “."),
    ]
    static let languages = ["Deutsch", "Englisch", "Französisch", "Spanisch", "Italienisch", "Niederländisch", "Polnisch", "Türkisch", "Ukrainisch"]
}

final class Flag: ObservableObject { @Published var on = false }

struct HoverRow: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { Row(configuration: configuration) }
    struct Row: View {
        let configuration: Configuration
        @StateObject private var hover = Flag()
        @Environment(\.isEnabled) private var enabled
        var body: some View {
            configuration.label
                .padding(.vertical, 6).padding(.horizontal, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 7).fill(brand.opacity(configuration.isPressed ? 0.22 : hover.on && enabled ? 0.12 : 0)))
                .contentShape(Rectangle())
                .opacity(enabled ? 1 : 0.4)
                .onHover { hover.on = $0 }
        }
    }
}

struct EditSelection: View {
    @ObservedObject var s: Studio
    @FocusState private var focused: Bool
    var listening: Bool { s.phase == .dictating && s.goal == .instruction }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "character.cursor.ibeam").foregroundStyle(brand)
                Text("Auswahl bearbeiten").font(.system(size: 14, weight: .semibold))
                Spacer()
                Button { s.editPanel.orderOut(nil) } label: { Image(systemName: "xmark").font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary) }
                    .buttonStyle(.plain).keyboardShortcut(.cancelAction)
            }
            if !s.editSource.isEmpty {
                Text(s.editSource).font(.callout).foregroundStyle(.secondary).lineLimit(2)
                    .padding(.leading, 8).overlay(alignment: .leading) { Capsule().fill(brand.opacity(0.5)).frame(width: 2) }
            }
            HStack(spacing: 6) {
                TextField("Was möchtest du ändern?", text: $s.editInstruction)
                    .textFieldStyle(.plain).focused($focused).onSubmit { s.runEdit(s.editInstruction) }
                Button { s.toggleDictation(goal: .instruction) } label: {
                    Image(systemName: listening ? "stop.circle.fill" : "mic").foregroundStyle(listening ? .red : .secondary)
                }.buttonStyle(.plain).help("Anweisung diktieren")
            }
            .padding(.horizontal, 10).frame(height: 34)
            .background(RoundedRectangle(cornerRadius: 9).fill(Color(nsColor: .textBackgroundColor)))
            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(focused ? brand.opacity(0.6) : Color.primary.opacity(0.12)))
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 4), GridItem(.flexible(), spacing: 4)], spacing: 2) {
                ForEach(EditAction.all) { action in
                    Button { s.runEdit(action.prompt) } label: {
                        Label { Text(action.title) } icon: { Image(systemName: action.symbol).foregroundStyle(.secondary).frame(width: 16) }
                            .font(.system(size: 13))
                    }.buttonStyle(HoverRow())
                }
            }
            Divider()
            Menu {
                ForEach(EditAction.languages, id: \.self) { language in
                    Button(language) { s.runEdit("Übersetze den Text in folgende Sprache: \(language). Gib nur die Übersetzung zurück.") }
                }
            } label: {
                Label { Text("Übersetzen") } icon: { Image(systemName: "translate").foregroundStyle(.secondary) }.font(.system(size: 13))
            }
            .menuStyle(.button).buttonStyle(HoverRow())
            if s.editBusy || !s.editMessage.isEmpty {
                HStack(spacing: 6) {
                    if s.editBusy { ProgressView().controlSize(.small) }
                    Text(s.editMessage).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    if !AXIsProcessTrusted() && !s.editBusy { Button("Freigeben") { s.requestAccessibility() }.controlSize(.small) }
                }
            }
        }
        .disabled(s.editBusy)
        .padding(16)
        .frame(width: 380)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.primary.opacity(0.08)))
        .onAppear { focused = true }
    }
}

// MARK: - Meeting panel

struct TranscriptLines: View {
    var lines: [Line]
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                ForEach(lines) { line in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(line.speaker).font(.caption.weight(.semibold)).foregroundStyle(speakerColor(line.speaker))
                            Text(formatTime(line.start)).font(.caption2.monospacedDigit()).foregroundStyle(.tertiary)
                        }
                        Text(line.text).font(.system(size: 14, weight: .medium)).textSelection(.enabled)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .id(line.id)
                }
            }
            .padding(.vertical, 4)
        }
        .defaultScrollAnchor(.top, for: .alignment)
        .defaultScrollAnchor(.bottom, for: .sizeChanges)
    }
    func speakerColor(_ name: String) -> Color {
        let palette: [Color] = [brand, .green, .orange, .purple, .pink, .teal, .indigo, .brown]
        if name == "Ich" { return .secondary }
        return palette[abs(name.unicodeScalars.reduce(0) { $0 &* 31 &+ Int($1.value) }) % palette.count]
    }
}

struct MeetingPanel: View {
    @ObservedObject var s: Studio
    var live: Bool { s.phase == .meeting }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Besprechung").font(.system(size: 20, weight: .semibold))
                HStack(spacing: 6) {
                    Circle().fill(live ? brand : .secondary.opacity(0.5)).frame(width: 7, height: 7)
                    Text(live ? "Live-Transkription · \(formatTime(s.elapsed))" : s.meetingStatus)
                        .font(.caption.weight(.medium)).foregroundStyle(live ? brand : .secondary)
                    if s.busy && !live { ProgressView().controlSize(.mini) }
                }
            }
            if s.meetingLines.isEmpty {
                Text(live ? "Sprich einfach los. Der Text erscheint hier nach wenigen Sekunden. Für Anrufe empfiehlt sich ein Kopfhörer." : s.busy ? "Die Aufnahme wird ausgewertet." : (s.combo(for: .meeting).map { "Starte eine Aufnahme mit \($0.label)." } ?? "Starte eine Aufnahme mit „Neu“."))
                    .font(.callout).foregroundStyle(.secondary)
                Spacer()
            } else {
                TranscriptLines(lines: s.meetingLines)
            }
            HStack {
                Spacer()
                if live {
                    RecordingPill(s: s, cancel: { s.confirmDiscardMeeting() }, stop: { s.finishMeeting() })
                } else if !s.busy {
                    Button("Kopieren") { copyText(transcriptText(s.meetingLines)) }.disabled(s.meetingLines.isEmpty)
                    Button("Sichern …") { saveText(transcriptText(s.meetingLines), name: "Besprechung") }.disabled(s.meetingLines.isEmpty)
                    Button { s.toggleMeeting() } label: { Label("Neu", systemImage: "record.circle") }.buttonStyle(.borderedProminent).tint(brand)
                }
                Spacer()
            }
        }
        .padding(20).padding(.top, 14)
        .frame(minWidth: 320, minHeight: 420)
    }
}

// MARK: - Main window

struct Dashboard: View {
    @AppStorage("suiteTheme") private var themeID = "system"
    private var theme: BluebirdTheme { suiteTheme(themeID) }
    @ObservedObject var s: Studio
    var body: some View {
        NavigationSplitView {
            List(selection: Binding(get: { s.page }, set: { if let p = $0 { s.page = p } })) {
                ForEach(Page.allCases) { page in
                    Label(page.title, systemImage: page.symbol).tag(page)
                }
            }
            .scrollContentBackground(theme.customSurfaces ? .hidden : .automatic)
            .background { if theme.customSurfaces { theme.sidebar.color.ignoresSafeArea() } }
            .navigationSplitViewColumnWidth(min: 190, ideal: 210)
            .safeAreaInset(edge: .bottom) {
                VStack(alignment: .leading, spacing: 4) {
                    Label(s.model.title, systemImage: "lock.shield").font(.caption).foregroundStyle(.secondary)
                    Divider().padding(.vertical, 7)
                    HStack(spacing: 8) {
                        ModuleMark(warble, size: 32)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(warble.appName).font(.subheadline.weight(.semibold))
                            Text(warble.suiteName).font(.caption2).foregroundStyle(.secondary)
                        }
                    }.help(warble.moduleName)
                }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
            }
        } detail: {
            VStack(alignment: .leading, spacing: 0) {
                if !s.accessibilityOK {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Automatisches Einfügen ist blockiert").fontWeight(.semibold)
                            Text("Erlaube \(appName) unter Bedienungshilfen. Bis dahin landet der Text nur in der Zwischenablage.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Freigeben …") {
                            s.requestAccessibility()
                            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                        }.buttonStyle(.borderedProminent).tint(.orange)
                    }
                    .padding(.horizontal, 20).padding(.vertical, 10)
                    .background(Color.orange.opacity(0.12))
                }
                Group {
                    switch s.page {
                    case .dictation: DictationPage(s: s)
                    case .meetings: MeetingsPage(s: s)
                    case .files: FilesPage(s: s)
                    case .history: HistoryPage(s: s)
                    case .models: ModelsPage(s: s)
                    case .shortcuts: ShortcutsPage(s: s)
                    case .settings: SettingsPage(s: s)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                Divider()
                HStack(spacing: 6) {
                    if s.busy { ProgressView().controlSize(.mini) }
                    Text(s.status).font(.caption).foregroundStyle(.secondary).lineLimit(1).textSelection(.enabled)
                    Spacer()
                }.padding(.horizontal, 20).frame(height: 30)
            }
            .background { if theme.customSurfaces { theme.canvas.color.ignoresSafeArea() } }
        }
        .environment(\.bluebirdTheme, theme)
        .preferredColorScheme(theme.appearance.colorScheme)
        .toolbar(removing: .title)
        .tint(brand)
        .frame(minWidth: 760, minHeight: 520)
    }
}

struct PageHeader: View {
    var title: String
    var subtitle: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 26, weight: .bold))
            Text(subtitle).foregroundStyle(.secondary)
        }
    }
}

struct Shortcut: View {
    var keys: String, label: String
    var body: some View {
        HStack(spacing: 6) {
            Text(keys).font(.system(size: 11, weight: .semibold, design: .rounded))
                .padding(.horizontal, 6).padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 5).fill(Color.primary.opacity(0.07)))
            Text(label).font(.callout).foregroundStyle(.secondary)
        }
    }
}

struct ModelPicker: View {
    @ObservedObject var s: Studio
    var title: String
    @Binding var selection: String
    var body: some View {
        Picker(title, selection: Binding(get: { s.usable(selection).rawValue }, set: { selection = $0 })) {
            ForEach(s.installedModels) { Text($0.title).tag($0.rawValue) }
        }.fixedSize()
    }
}

struct TextResult: View {
    @Binding var text: String
    var name: String
    var placeholder: String
    var body: some View {
        VStack(spacing: 10) {
            ZStack(alignment: .topLeading) {
                TextEditor(text: $text).font(.system(size: 14)).scrollContentBackground(.hidden).padding(10)
                if text.isEmpty { Text(placeholder).foregroundStyle(.tertiary).padding(15).allowsHitTesting(false) }
            }
            .background(RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .textBackgroundColor)))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.primary.opacity(0.1)))
            HStack {
                Button("Kopieren") { copyText(text); Studio.shared.status = "Kopiert" }
                Button("Sichern …") { saveText(text, name: name) }
                Spacer()
                Button("Leeren") { text = "" }
            }.disabled(text.isEmpty)
        }
    }
}

struct DictationPage: View {
    @ObservedObject var s: Studio
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            PageHeader(title: "Sprache zu Text", subtitle: "Diktiere in jede App. Offline, mit deinem gewählten Modell.")
            HStack(spacing: 16) {
                Button { s.toggleDictation() } label: {
                    Image(systemName: s.phase == .dictating ? "stop.fill" : "mic.fill")
                        .font(.system(size: 22, weight: .semibold)).foregroundStyle(.white)
                        .frame(width: 58, height: 58)
                        .background(s.phase == .dictating ? Color.red : brand, in: Circle())
                        .shadow(color: (s.phase == .dictating ? Color.red : brand).opacity(0.35), radius: 8, y: 3)
                }
                .buttonStyle(.plain).disabled(s.busy || s.phase == .meeting)
                VStack(alignment: .leading, spacing: 8) {
                    if s.phase == .dictating { Waveform(levels: s.levels, color: brand) } else {
                        ModelPicker(s: s, title: "Modell", selection: $s.modelID)
                    }
                    HStack(spacing: 16) {
                        if let c = s.combo(for: .dictation) { Shortcut(keys: c.label.replacingOccurrences(of: "Leertaste", with: "␣"), label: "Diktat") }
                        if let c = s.combo(for: .edit) { Shortcut(keys: c.label.replacingOccurrences(of: "Leertaste", with: "␣"), label: "Auswahl bearbeiten") }
                        if let c = s.combo(for: .meeting) { Shortcut(keys: c.label.replacingOccurrences(of: "Leertaste", with: "␣"), label: "Besprechung") }
                    }
                }
            }
            TextResult(text: $s.text, name: "Diktat", placeholder: "Dein letztes Diktat erscheint hier. Starte es in einer anderen App, wird der Text dort eingefügt.")
        }.padding(24)
    }
}

struct MeetingsPage: View {
    @ObservedObject var s: Studio
    var meetings: [Entry] { s.history.filter { $0.kind == .meeting } }
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            PageHeader(title: "Besprechungen", subtitle: "Mikrofon und Systemaudio werden getrennt aufgenommen und nach Sprechern sortiert.")
            HStack(spacing: 14) {
                Button { s.toggleMeeting() } label: {
                    Label(s.phase == .meeting ? "Aufnahme beenden" : "Besprechung aufnehmen", systemImage: s.phase == .meeting ? "stop.fill" : "record.circle")
                }
                .buttonStyle(.borderedProminent).tint(s.phase == .meeting ? .red : brand).controlSize(.large)
                .disabled(s.phase == .dictating || (s.busy && s.phase != .meeting))
                Toggle("Systemaudio", isOn: $s.systemAudio).help("Ton aus Zoom, Teams, Meet und anderen Apps mitschneiden")
                ModelPicker(s: s, title: "Modell", selection: $s.meetingModelID)
            }
            if meetings.isEmpty {
                ContentUnavailableView("Noch keine Besprechungen", systemImage: "person.2.wave.2", description: Text("Aufnahmen und Transkripte bleiben lokal gespeichert."))
            } else {
                HSplitView {
                    List(meetings, selection: $s.meetingEntry) { entry in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.title).font(.body.weight(.medium))
                            Text("\(Set(entry.lines?.map(\.speaker) ?? []).count) Stimmen · \(entry.lines?.count ?? 0) Beiträge").font(.caption).foregroundStyle(.secondary)
                        }.tag(entry.id)
                    }.frame(minWidth: 200, idealWidth: 230, maxWidth: 280)
                    if let entry = meetings.first(where: { $0.id == s.meetingEntry }) {
                        VStack(alignment: .leading, spacing: 10) {
                            TranscriptLines(lines: entry.lines ?? []).padding(.horizontal, 12).padding(.top, 10)
                            HStack {
                                Button("Kopieren") { copyText(entry.text) }
                                Button("Sichern …") { saveText(entry.text, name: entry.title) }
                                if let folder = entry.folder {
                                    Button("Im Finder zeigen") { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: folder)]) }
                                }
                                Spacer()
                                Button("Löschen", role: .destructive) { s.delete(entry.id) }
                            }.padding(12)
                        }.frame(minWidth: 320)
                    } else {
                        Text("Wähle eine Besprechung aus.").foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .background(RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .textBackgroundColor)))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.primary.opacity(0.1)))
            }
        }.padding(24)
    }
}

struct FilesPage: View {
    @ObservedObject var s: Studio
    @StateObject private var drop = Flag()
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            PageHeader(title: "Dateien zu Text", subtitle: "Audio und Video aus Sprachnachrichten, Interviews oder Vorlesungen.")
            VStack(spacing: 10) {
                Image(systemName: "arrow.down.doc").font(.system(size: 28)).foregroundStyle(brand)
                Text("Dateien hierher ziehen").font(.headline)
                Text("MP3, M4A, WAV, MP4, MOV und weitere").font(.caption).foregroundStyle(.secondary)
                Button("Dateien auswählen …") { s.pickFiles() }.disabled(s.busy || s.phase != .idle)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 22)
            .background(RoundedRectangle(cornerRadius: 14).fill(brand.opacity(drop.on ? 0.12 : 0.04)))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(brand.opacity(drop.on ? 0.8 : 0.35), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])))
            .onDrop(of: [.fileURL], isTargeted: $drop.on) { providers in
                Task {
                    var urls: [URL] = []
                    for provider in providers {
                        if let url = try? await provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier) as? Data,
                           let file = URL(dataRepresentation: url, relativeTo: nil) { urls.append(file) }
                    }
                    await MainActor.run { s.transcribeFiles(urls) }
                }
                return true
            }
            HStack(spacing: 16) {
                ModelPicker(s: s, title: "Modell", selection: $s.fileModelID)
                Toggle("Sprecher trennen", isOn: $s.fileSpeakers)
            }
            TextResult(text: $s.fileText, name: "Transkript", placeholder: "Das Transkript erscheint hier.")
        }.padding(24)
    }
}

struct HistoryPage: View {
    @ObservedObject var s: Studio
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            PageHeader(title: "Verlauf", subtitle: s.save ? "Deine letzten Diktate und Transkripte, nur auf diesem Mac." : "Der Verlauf ist in den Einstellungen ausgeschaltet.")
            if s.history.isEmpty {
                ContentUnavailableView("Keine Einträge", systemImage: "clock")
            } else {
                HSplitView {
                    List(s.history, selection: $s.selection) { entry in
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: entry.kind == .meeting ? "person.2.wave.2" : entry.kind == .file ? "doc.text" : "waveform").foregroundStyle(brand).frame(width: 18)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.title).lineLimit(1)
                                Text(entry.date, format: .dateTime.day().month().hour().minute()).font(.caption).foregroundStyle(.secondary)
                            }
                        }.tag(entry.id)
                    }.frame(minWidth: 220, idealWidth: 260, maxWidth: 320)
                    if let entry = s.history.first(where: { $0.id == s.selection }) {
                        VStack(alignment: .leading) {
                            ScrollView { Text(entry.text).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding(14) }
                            HStack {
                                Button("Kopieren") { copyText(entry.text) }
                                Button("Bearbeiten") { s.text = entry.text; s.page = .dictation }
                                Spacer()
                                Button("Löschen", role: .destructive) { s.delete(entry.id) }
                            }.padding(12)
                        }.frame(minWidth: 300)
                    } else {
                        Text("Wähle einen Eintrag aus.").foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .background(RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .textBackgroundColor)))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.primary.opacity(0.1)))
                HStack {
                    Spacer()
                    Button("Diktate löschen", role: .destructive) {
                        s.history.removeAll { $0.kind != .meeting }
                        s.persist()
                    }
                }
            }
        }.padding(24)
    }
}

struct ModelRow: View {
    @ObservedObject var s: Studio
    var model: ASRModel
    var body: some View {
        let installed = { _ = s.revision; return model.installed }()
        HStack(spacing: 14) {
            Image(systemName: model.symbol).font(.system(size: 18)).foregroundStyle(brand)
                .frame(width: 40, height: 40).background(brand.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(model.title).font(.headline)
                    if s.model == model { Text("Diktat").font(.caption2.weight(.semibold)).padding(.horizontal, 6).padding(.vertical, 2).background(brand.opacity(0.15), in: Capsule()).foregroundStyle(brand) }
                }
                Text(model.summary).font(.callout).foregroundStyle(.secondary)
                Text(model.size).font(.caption).foregroundStyle(.tertiary)
            }
            Spacer()
            if let progress = s.downloads[model.id] {
                if progress < 0 { ProgressView().controlSize(.small) } else {
                    ProgressView(value: progress).frame(width: 110)
                    Text("\(Int(progress * 100)) %").font(.caption.monospacedDigit()).frame(width: 38)
                }
            } else if installed {
                if s.model != model { Button("Verwenden") { s.modelID = model.rawValue } }
                if !model.builtIn { Button("Entfernen") { s.removeModel(model) }.disabled(s.busy) }
                if model.builtIn { Text("Mitgeliefert").font(.caption).foregroundStyle(.secondary) }
            } else {
                Button("Laden") { s.download(model) }.buttonStyle(.borderedProminent).tint(brand)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .controlBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.primary.opacity(0.08)))
    }
}

struct ModelsPage: View {
    @ObservedObject var s: Studio
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                PageHeader(title: "Modelle", subtitle: "Alle Modelle laufen lokal auf dem Mac. Nach dem Laden ist kein Internet nötig.").padding(.bottom, 6)
                ForEach(ASRModel.allCases) { ModelRow(s: s, model: $0) }
                Text("Zusatzfunktionen").font(.headline).padding(.top, 10)
                HStack(spacing: 14) {
                    Image(systemName: "person.2.wave.2").font(.system(size: 18)).foregroundStyle(brand)
                        .frame(width: 40, height: 40).background(brand.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Sprechererkennung").font(.headline)
                        Text("Pyannote Community-1. Erkennt, wer in Besprechungen und Dateien spricht.").font(.callout).foregroundStyle(.secondary)
                        Text("21 MB").font(.caption).foregroundStyle(.tertiary)
                    }
                    Spacer()
                    if s.downloads["diarizer"] != nil { ProgressView().controlSize(.small) }
                    else if s.revision >= 0 && diarizerInstalled { Text("Bereit").font(.caption).foregroundStyle(.secondary) }
                    else { Button("Laden") { s.downloadDiarizer() }.buttonStyle(.borderedProminent).tint(brand) }
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .controlBackgroundColor)))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.primary.opacity(0.08)))
                HStack(spacing: 14) {
                    Image(systemName: "apple.intelligence").font(.system(size: 18)).foregroundStyle(brand)
                        .frame(width: 40, height: 40).background(brand.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Textbearbeitung").font(.headline)
                        Text("Apple Intelligence überarbeitet Auswahl und Diktate direkt auf dem Gerät.").font(.callout).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(aiAvailable ? "Bereit" : "Nicht verfügbar").font(.caption).foregroundStyle(.secondary)
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .controlBackgroundColor)))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.primary.opacity(0.08)))
            }.padding(24)
        }
    }
}

struct SettingsPage: View {
    @AppStorage("suiteTheme") private var themeID = "system"
    @ObservedObject var s: Studio
    let codes = ["de", "auto", "en", "fr", "es", "it", "nl", "pl", "pt", "tr", "uk", "ru", "sv", "da", "cs", "ja", "zh"]
    var body: some View {
        Form {
            Section(warble.suiteName) {
                Picker("Erscheinungsbild", selection: $themeID) {
                    ForEach(BluebirdTheme.presets) { preset in Text(preset.name).tag(preset.id) }
                }
            }
            Section("Erkennung") {
                Picker("Sprache", selection: $s.language) {
                    ForEach(codes, id: \.self) { code in
                        Text(code == "auto" ? "Automatisch erkennen" : Locale(identifier: "de").localizedString(forLanguageCode: code) ?? code).tag(code)
                    }
                }
                TextField("Fachbegriffe", text: $s.vocabulary, prompt: Text("Namen, Produkte, Abkürzungen …"))
                Text("Whisper und Qwen3-ASR nutzen die Begriffe als Kontext.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Diktat") {
                Toggle("Text automatisch in die aktive App einfügen", isOn: $s.paste)
                Toggle("Diktate mit Apple Intelligence glätten", isOn: $s.enhance)
                Toggle("Verlauf lokal speichern", isOn: $s.save)
            }
            Section("Besprechungen") {
                Toggle("Systemaudio mitschneiden", isOn: $s.systemAudio)
                Text("Aufnahmen liegen in ~/Library/Application Support/BlueBird Warble/Meetings.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Kurzbefehle") {
                LabeledContent("Tastenkürzel und eigene Kurzbefehle") {
                    Button("Bearbeiten …") { s.page = .shortcuts }
                }
            }
            Section("System") {
                Toggle("App-Symbol im Dock anzeigen", isOn: Binding(get: { s.showInDock }, set: { s.showInDock = $0; s.applyDockPolicy(); if $0 { s.show() } }))
                Toggle("Bei der Anmeldung starten", isOn: Binding(get: { s.launchAtLogin }, set: { s.launchAtLogin = $0 }))
                LabeledContent("Bedienungshilfen") {
                    HStack {
                        Text(AXIsProcessTrusted() ? "Erlaubt" : "Nicht erlaubt").foregroundStyle(.secondary)
                        Button("Öffnen") { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!) }
                    }
                }
                LabeledContent("Mikrofon und Systemaudio") {
                    Button("Öffnen") { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")!) }
                }
            }
        }
        .formStyle(.grouped)
    }
}
