import SwiftUI
import Carbon

// MARK: - Key combinations

/// A global key combination: Carbon key code, Carbon modifier mask and a readable label such as "⌥⌘1".
struct KeyCombo: Codable, Equatable, Hashable {
    var key: UInt32
    var modifiers: UInt32
    var label: String

    static let dictation = KeyCombo(key: UInt32(kVK_Space), modifiers: UInt32(cmdKey | shiftKey), label: "⇧⌘Leertaste")
    static let edit = KeyCombo(key: UInt32(kVK_ANSI_E), modifiers: UInt32(cmdKey | shiftKey), label: "⇧⌘E")
    static let meeting = KeyCombo(key: UInt32(kVK_ANSI_M), modifiers: UInt32(cmdKey | shiftKey), label: "⇧⌘M")

    /// Builds a combination from a key press, or nil when it is not usable as a global shortcut.
    init?(event: NSEvent) {
        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
        let code = Int(event.keyCode)
        let functionKeys: [Int: String] = [kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6", kVK_F7: "F7", kVK_F8: "F8",
                                           kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12", kVK_F13: "F13", kVK_F14: "F14", kVK_F15: "F15",
                                           kVK_F16: "F16", kVK_F17: "F17", kVK_F18: "F18", kVK_F19: "F19"]
        // Without ⌘, ⌥ or ⌃ a shortcut would swallow normal typing; function keys are the exception.
        guard functionKeys[code] != nil || !flags.intersection([.command, .option, .control]).isEmpty else { return nil }
        let named: [Int: String] = [kVK_Space: "Leertaste", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫", kVK_ForwardDelete: "⌦",
                                    kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
                                    kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟"]
        guard let name = functionKeys[code] ?? named[code] ?? event.charactersIgnoringModifiers?.uppercased(), !name.isEmpty,
              code != kVK_Escape else { return nil }
        var carbon = 0, symbols = ""
        if flags.contains(.control) { carbon |= controlKey; symbols += "⌃" }
        if flags.contains(.option) { carbon |= optionKey; symbols += "⌥" }
        if flags.contains(.shift) { carbon |= shiftKey; symbols += "⇧" }
        if flags.contains(.command) { carbon |= cmdKey; symbols += "⌘" }
        self.init(key: UInt32(code), modifiers: UInt32(carbon), label: symbols + name)
    }

    init(key: UInt32, modifiers: UInt32, label: String) {
        self.key = key
        self.modifiers = modifiers
        self.label = label
    }

    /// Key equivalent for NSMenuItem, so menus show the shortcut. Nil for keys menus cannot show.
    var menuEquivalent: (String, NSEvent.ModifierFlags)? {
        var mask: NSEvent.ModifierFlags = []
        if modifiers & UInt32(cmdKey) != 0 { mask.insert(.command) }
        if modifiers & UInt32(optionKey) != 0 { mask.insert(.option) }
        if modifiers & UInt32(controlKey) != 0 { mask.insert(.control) }
        if modifiers & UInt32(shiftKey) != 0 { mask.insert(.shift) }
        if key == UInt32(kVK_Space) { return (" ", mask) }
        guard let last = label.last, label.count - label.filter({ "⌃⌥⇧⌘".contains($0) }).count == 1, last.isLetter || last.isNumber else { return nil }
        return (String(last).lowercased(), mask)
    }

    static func == (a: KeyCombo, b: KeyCombo) -> Bool { a.key == b.key && a.modifiers == b.modifiers }
    func hash(into hasher: inout Hasher) { hasher.combine(key); hasher.combine(modifiers) }
}

/// The three built-in actions with their own, changeable shortcuts.
enum MainAction: String, CaseIterable, Identifiable {
    case dictation, edit, meeting
    var id: String { rawValue }
    var title: String {
        switch self {
        case .dictation: "Diktat starten und beenden"
        case .edit: "Auswahl bearbeiten"
        case .meeting: "Besprechung aufnehmen"
        }
    }
    var fallback: KeyCombo {
        switch self {
        case .dictation: .dictation
        case .edit: .edit
        case .meeting: .meeting
        }
    }
    var hotKeyID: UInt32 { UInt32(MainAction.allCases.firstIndex(of: self)! + 1) }
}

// MARK: - Custom shortcuts

/// A shortcut the user created: an instruction for selected text, a dictation with an instruction, or a text snippet.
struct CustomShortcut: Codable, Identifiable, Equatable {
    enum Kind: String, Codable, CaseIterable, Identifiable {
        case selection, dictation, snippet
        var id: String { rawValue }
        var title: String {
            switch self {
            case .selection: "Markierten Text bearbeiten"
            case .dictation: "Diktieren und umformulieren"
            case .snippet: "Textbaustein einfügen"
            }
        }
        var symbol: String {
            switch self {
            case .selection: "character.cursor.ibeam"
            case .dictation: "waveform.badge.mic"
            case .snippet: "text.badge.plus"
            }
        }
        var textLabel: String { self == .snippet ? "Text" : "Anweisung" }
        var placeholder: String {
            switch self {
            case .selection: "z. B. Formuliere als freundliche E-Mail."
            case .dictation: "z. B. Mach daraus eine Stichpunktliste."
            case .snippet: "z. B. Viele Grüße\nMarie Muster"
            }
        }
        var help: String {
            switch self {
            case .selection: "Markiere Text in einer beliebigen App und drücke das Kürzel. Apple Intelligence überarbeitet ihn und ersetzt die Markierung."
            case .dictation: "Drücke das Kürzel, sprich, und drücke es noch einmal. Das Diktat wird nach deiner Anweisung umformuliert und eingefügt."
            case .snippet: "Fügt den Text sofort in die aktive App ein."
            }
        }
    }

    var id = UUID()
    var name: String
    var kind: Kind
    var text: String
    var combo: KeyCombo?
}

// MARK: - Store and registration

extension Studio {
    static let customKey = "customShortcuts"

    func combo(for action: MainAction) -> KeyCombo? {
        guard let data = UserDefaults.standard.data(forKey: "hotkey." + action.rawValue) else { return action.fallback }
        return (try? JSONDecoder().decode(Optional<KeyCombo>.self, from: data)) ?? action.fallback
    }

    func setCombo(_ combo: KeyCombo?, for action: MainAction) {
        UserDefaults.standard.set(try? JSONEncoder().encode(combo), forKey: "hotkey." + action.rawValue)
        registerHotKeys()
    }

    func loadShortcuts() {
        guard let data = UserDefaults.standard.data(forKey: Studio.customKey),
              let list = try? JSONDecoder().decode([CustomShortcut].self, from: data) else { return }
        customShortcuts = list
    }

    func saveShortcuts() {
        UserDefaults.standard.set(try? JSONEncoder().encode(customShortcuts), forKey: Studio.customKey)
        registerHotKeys()
    }

    /// Which action already uses a combination, for the duplicate warning in the recorder.
    func owner(of combo: KeyCombo, except id: String) -> String? {
        for action in MainAction.allCases where action.rawValue != id && self.combo(for: action) == combo { return action.title }
        for shortcut in customShortcuts where shortcut.id.uuidString != id && shortcut.combo == combo { return shortcut.name }
        return nil
    }

    /// (Re)registers every global shortcut. Called at launch and after each change.
    func registerHotKeys() {
        if !hotKeyHandlerInstalled {
            hotKeyHandlerInstalled = true
            var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
                var id = EventHotKeyID()
                GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
                let number = id.id
                DispatchQueue.main.async { Studio.shared.hotKeyPressed(number) }
                return noErr
            }, 1, &type, nil, nil)
        }
        keys.forEach { UnregisterEventHotKey($0) }
        keys = []
        guard !recordingShortcut else { return }
        var taken: [String] = []
        func register(_ combo: KeyCombo?, id: UInt32) {
            guard let combo else { return }
            var ref: EventHotKeyRef?
            if RegisterEventHotKey(combo.key, combo.modifiers, EventHotKeyID(signature: 0x44494354, id: id), GetApplicationEventTarget(), 0, &ref) == noErr, let ref {
                keys.append(ref)
            } else { taken.append(combo.label) }
        }
        for action in MainAction.allCases { register(combo(for: action), id: action.hotKeyID) }
        for (index, shortcut) in customShortcuts.enumerated() { register(shortcut.combo, id: UInt32(100 + index)) }
        takenShortcuts = taken
        if !taken.isEmpty { status = "Von einer anderen App belegt: " + taken.joined(separator: ", ") }
    }

    func hotKeyPressed(_ number: UInt32) {
        switch number {
        case MainAction.dictation.hotKeyID: toggleDictation()
        case MainAction.edit.hotKeyID: editSelection()
        case MainAction.meeting.hotKeyID: toggleMeeting()
        default:
            let index = Int(number) - 100
            if customShortcuts.indices.contains(index) { run(customShortcuts[index]) }
        }
    }

    func run(_ shortcut: CustomShortcut) {
        let text = shortcut.text.trimmingCharacters(in: .whitespacesAndNewlines)
        switch shortcut.kind {
        case .snippet:
            guard !text.isEmpty else { return }
            let front = NSWorkspace.shared.frontmostApplication
            insert(shortcut.text, into: front?.processIdentifier == getpid() ? nil : front, force: true)
        case .dictation:
            if phase == .dictating { finishDictation(cancel: false); return }
            toggleDictation(instruction: text.isEmpty ? nil : text)
        case .selection:
            applyToSelection(text, name: shortcut.name)
        }
    }

    /// Reads the selection in the front app, lets Apple Intelligence apply the instruction and pastes the result back.
    func applyToSelection(_ instruction: String, name: String) {
        guard !instruction.isEmpty, !busy, phase == .idle else { return }
        let front = NSWorkspace.shared.frontmostApplication
        let target = front?.processIdentifier == getpid() ? nil : front
        exposeAccessibility(of: target)
        Task {
            var selected = accessibilitySelection()
            if selected == nil, target != nil, AXIsProcessTrusted() { selected = await copiedSelection() }
            if selected == nil, target == nil, !text.isEmpty { selected = text }
            guard let source = selected, !source.isEmpty else {
                status = AXIsProcessTrusted() ? "„\(name)“: Markiere zuerst Text." : "Erlaube die Bedienungshilfen, damit \(appName) markierten Text lesen kann."
                if !AXIsProcessTrusted() { requestAccessibility() }
                return
            }
            busy = true
            pillLabel = name + " …"
            showPill()
            defer { busy = false; if notice == nil { pill.orderOut(nil) }; pillLabel = "Transkribiere …" }
            do {
                let result = try await refine(source, instruction)
                text = result
                if let target { insert(result, into: target, force: true) } else { copyText(result) }
                status = "„\(name)“ angewendet"
            } catch { status = error.localizedDescription }
        }
    }
}

// MARK: - Recorder

/// Button that records a new key combination. Global shortcuts pause while it listens.
final class ShortcutListener: ObservableObject {
    @Published var active = false
    @Published var message = ""
    private var monitor: Any?

    @MainActor func start(owner: String, apply: @escaping (KeyCombo) -> Void) {
        stop()
        active = true
        message = ""
        Studio.shared.recordingShortcut = true
        Studio.shared.registerHotKeys()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            MainActor.assumeIsolated {
                if event.keyCode == UInt16(kVK_Escape) { self.stop(); return }
                guard let combo = KeyCombo(event: event) else {
                    self.message = "Bitte mit ⌘, ⌥ oder ⌃ kombinieren."
                    return
                }
                if let other = Studio.shared.owner(of: combo, except: owner) {
                    self.message = "\(combo.label) nutzt schon „\(other)“."
                    return
                }
                self.stop()
                apply(combo)
            }
            return nil
        }
    }

    @MainActor func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        if active {
            active = false
            Studio.shared.recordingShortcut = false
            Studio.shared.registerHotKeys()
        }
    }

    deinit { if let monitor { NSEvent.removeMonitor(monitor) } }
}

struct ShortcutRecorder: View {
    let owner: String
    let combo: KeyCombo?
    let set: (KeyCombo?) -> Void
    var fallback: KeyCombo? = nil
    @StateObject private var listener = ShortcutListener()
    @ObservedObject var s = Studio.shared

    var body: some View {
        HStack(spacing: 6) {
            if !listener.message.isEmpty { Text(listener.message).font(.caption).foregroundStyle(.orange) }
            Button {
                if listener.active { listener.stop() } else { listener.start(owner: owner) { set($0) } }
            } label: {
                Text(listener.active ? "Tasten drücken …" : combo?.label ?? "Kein Kürzel")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(listener.active ? brand : combo == nil ? .secondary : .primary)
                    .frame(minWidth: 110)
                    .padding(.vertical, 4).padding(.horizontal, 8)
                    .background(RoundedRectangle(cornerRadius: 6).fill(listener.active ? brand.opacity(0.12) : Color.primary.opacity(0.06)))
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(listener.active ? brand : combo.map { s.takenShortcuts.contains($0.label) } == true ? .orange : .clear))
            }
            .buttonStyle(.plain)
            .help(listener.active ? "Esc bricht ab" : combo.map { s.takenShortcuts.contains($0.label) } == true ? "Dieses Kürzel nutzt bereits eine andere App." : "Klicken und neue Tasten drücken")
            Menu {
                Button("Entfernen") { listener.stop(); set(nil) }.disabled(combo == nil)
                if let fallback { Button("Standard (\(fallback.label))") { listener.stop(); set(fallback) }.disabled(combo == fallback) }
            } label: { Image(systemName: "ellipsis.circle") }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        }
        .onDisappear { listener.stop() }
    }
}

// MARK: - Page

final class ShortcutDraft: ObservableObject {
    @Published var editing: CustomShortcut?
    @Published var isNew = false
}

struct ShortcutsPage: View {
    @ObservedObject var s: Studio
    @StateObject private var draft = ShortcutDraft()

    var body: some View {
        Form {
            Section {
                ForEach(MainAction.allCases) { action in
                    LabeledContent(action.title) {
                        ShortcutRecorder(owner: action.rawValue, combo: s.combo(for: action), set: { s.setCombo($0, for: action); s.revision += 1 }, fallback: action.fallback)
                    }
                }
            } header: {
                Text("Standard")
            } footer: {
                Text("Klicke auf ein Kürzel und drücke die neue Tastenkombination. Esc bricht ab.").font(.caption).foregroundStyle(.secondary)
            }

            Section {
                if s.customShortcuts.isEmpty {
                    Text("Noch keine eigenen Kurzbefehle. Lege zum Beispiel einen an, der markierten Text in eine höfliche E-Mail verwandelt.")
                        .foregroundStyle(.secondary)
                }
                ForEach(s.customShortcuts) { shortcut in
                    HStack(spacing: 10) {
                        Image(systemName: shortcut.kind.symbol).foregroundStyle(brand).frame(width: 30, height: 30)
                            .background(brand.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(shortcut.name).fontWeight(.medium)
                            Text(shortcut.kind.title + " · " + shortcut.text.replacingOccurrences(of: "\n", with: " "))
                                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer()
                        ShortcutRecorder(owner: shortcut.id.uuidString, combo: shortcut.combo) { combo in
                            if let i = s.customShortcuts.firstIndex(where: { $0.id == shortcut.id }) { s.customShortcuts[i].combo = combo; s.saveShortcuts() }
                        }
                        Button { draft.isNew = false; draft.editing = shortcut } label: { Image(systemName: "pencil") }
                            .buttonStyle(.borderless).help("Bearbeiten")
                        Button { s.customShortcuts.removeAll { $0.id == shortcut.id }; s.saveShortcuts() } label: { Image(systemName: "trash") }
                            .buttonStyle(.borderless).help("Löschen")
                    }
                    .padding(.vertical, 2)
                }
                HStack {
                    Button {
                        draft.isNew = true
                        draft.editing = CustomShortcut(name: "", kind: .selection, text: "", combo: nil)
                    } label: { Label("Kurzbefehl hinzufügen", systemImage: "plus") }
                    Spacer()
                    Menu("Vorlagen") {
                        ForEach(ShortcutsPage.templates, id: \.name) { template in
                            Button(template.name) { s.customShortcuts.append(template.copy()); s.saveShortcuts() }
                        }
                    }.fixedSize()
                }
            } header: {
                Text("Eigene Kurzbefehle")
            } footer: {
                Text("Markierten Text bearbeiten und Umformulieren nutzen Apple Intelligence auf diesem Mac. Einfügen braucht die Freigabe für Bedienungshilfen.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .sheet(item: $draft.editing) { shortcut in
            ShortcutEditor(shortcut: shortcut, isNew: draft.isNew) { saved in
                if let i = s.customShortcuts.firstIndex(where: { $0.id == saved.id }) { s.customShortcuts[i] = saved } else { s.customShortcuts.append(saved) }
                s.saveShortcuts()
                draft.editing = nil
            } cancel: { draft.editing = nil }
        }
    }

    static let templates: [CustomShortcut] = [
        CustomShortcut(name: "Als E-Mail", kind: .selection, text: "Formuliere den Text als freundliche, professionelle E-Mail mit Anrede und Gruß."),
        CustomShortcut(name: "Ins Englische", kind: .selection, text: "Übersetze den Text ins Englische."),
        CustomShortcut(name: "Stichpunkte diktieren", kind: .dictation, text: "Mach aus dem Diktat eine kurze Stichpunktliste."),
        CustomShortcut(name: "Grußformel", kind: .snippet, text: "Viele Grüße\n"),
    ]
}

extension CustomShortcut {
    func copy() -> CustomShortcut { CustomShortcut(name: name, kind: kind, text: text, combo: nil) }
}

final class EditorState: ObservableObject {
    @Published var value: CustomShortcut
    init(_ value: CustomShortcut) { self.value = value }
}

struct ShortcutEditor: View {
    @StateObject private var state: EditorState
    let isNew: Bool
    let save: (CustomShortcut) -> Void
    let cancel: () -> Void

    init(shortcut: CustomShortcut, isNew: Bool, save: @escaping (CustomShortcut) -> Void, cancel: @escaping () -> Void) {
        _state = StateObject(wrappedValue: EditorState(shortcut))
        self.isNew = isNew
        self.save = save
        self.cancel = cancel
    }

    var valid: Bool {
        !state.value.name.trimmingCharacters(in: .whitespaces).isEmpty && !state.value.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(isNew ? "Neuer Kurzbefehl" : "Kurzbefehl bearbeiten").font(.title3.weight(.semibold)).padding([.horizontal, .top], 20)
            Form {
                TextField("Name", text: $state.value.name, prompt: Text("z. B. Als E-Mail"))
                Picker("Aktion", selection: $state.value.kind) {
                    ForEach(CustomShortcut.Kind.allCases) { Label($0.title, systemImage: $0.symbol).tag($0) }
                }
                Text(state.value.kind.help).font(.caption).foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 6) {
                    Text(state.value.kind.textLabel)
                    ZStack(alignment: .topLeading) {
                        if state.value.text.isEmpty {
                            Text(state.value.kind.placeholder).foregroundStyle(.tertiary).padding(.top, 8).padding(.leading, 5)
                        }
                        TextEditor(text: $state.value.text).font(.body).scrollContentBackground(.hidden).padding(.top, 8)
                    }
                    .frame(height: 90)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.04)))
                }
                LabeledContent("Tastenkürzel") {
                    ShortcutRecorder(owner: state.value.id.uuidString, combo: state.value.combo) { state.value.combo = $0 }
                }
            }
            .formStyle(.grouped)
            HStack {
                Spacer()
                Button("Abbrechen", action: cancel).keyboardShortcut(.cancelAction)
                Button("Sichern") { save(state.value) }.keyboardShortcut(.defaultAction).disabled(!valid)
            }
            .padding(20)
        }
        .frame(width: 460)
        .tint(brand)
    }
}
