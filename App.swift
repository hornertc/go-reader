import SwiftUI
import ScreenCaptureKit
import UniformTypeIdentifiers

@MainActor final class Scanner: NSObject, ObservableObject {
    @Published var frame: CGImage?
    @Published var reading = Reading()
    @Published var live = false
    @Published var busy = false
    @Published var status = "Open Appraise in Pokémon GO, then start scanning."
    @Published var saved = [ReviewEntry]()
    @Published var traits = ""
    @Published var moves = ""
    @Published var verified = false
    @Published var favorite = false
    @Published var collect = false
    @Published var logIV = false
    @Published var luckyMode = false
    var dexLog = LuckyDexLog()
    var log = AppraisalLog()
    var lastPage = ""
    private var repeats = 0
    private var task: Task<Void,Never>?

    func pause() {
        task?.cancel()
        dexLog.resetFrame()
        SCContentSharingPicker.shared.remove(self)
        SCContentSharingPicker.shared.isActive = false
        live = false
        busy = false
        status = "Paused. Check each field against the image."
    }

    func start(imported: CGImage? = nil, selected: SCContentFilter? = nil) {
        verified = false
        moves = ""
        busy = true
        live = imported == nil
        frame = nil
        reading = Reading()
        status = live ? "Looking for iPhone Mirroring…" : "Reading screenshot…"
        task = Task {
            do {
                if let imported {
                    try await analyze(imported)
                    busy = false
                    return
                }
                if let selected {
                    try await capture(selected)
                    return
                }
                guard CGPreflightScreenCaptureAccess() else {
                    chooseWindow()
                    return
                }
                let share = try await SCShareableContent.excludingDesktopWindows(true,onScreenWindowsOnly:true)
                try Task.checkCancellation()
                guard let window = share.windows.filter({
                    $0.owningApplication?.bundleIdentifier == "com.apple.ScreenContinuity" &&
                    $0.frame.height > $0.frame.width && $0.frame.width > 100
                }).max(by: { $0.frame.height < $1.frame.height }) else {
                    throw Problem("Open iPhone Mirroring in portrait mode, connect your phone and try again.")
                }
                let filter = SCContentFilter(desktopIndependentWindow:window)
                try await capture(filter)
            } catch {
                guard !Task.isCancelled else { return }
                pause()
                frame = nil
                reading = Reading()
                status = error.localizedDescription
            }
        }
    }
    struct Problem: LocalizedError {
        let errorDescription:String?
        init(_ message:String) { errorDescription = message }
    }
    func analyze(_ image:CGImage) async throws {
        let value = try await Task.detached(priority:.userInitiated) { try Reading.read(image) }.value
        try Task.checkCancellation()
        frame = image
        if luckyMode {
            reading = Reading()
            dexLog.observe(value.labels,still:!live)
            status = "Lucky Dex · " + String(dexLog.matches.count) + " text labels. Confirm matches in Family review."
            return
        }
        reading = value
        if live, logIV {
            status = try log.observe(image,value,traits:traits)
            favorite = log.favorite
            return
        }
        if live, collect, let page = GridPage(image,value) {
            let signature = "\(page.query)|\(page.count)"
            if lastPage != signature { repeats = 0; lastPage = signature }
            repeats += 1
            if repeats == 2 || repeats == 4 {
                try page.write(image)
            }
            status = "Grid | \(page.query) | \(page.count) | " + (repeats >= 2 ? "Recorded" : "Reading")
            return
        }
        favorite = Appraisal(image, reading:value, number:0, session:"")?.favorite ?? false
        status = value.raw.isEmpty ? "No text detected. Check the preview or import a screenshot." :
          (live ? "Live preview · Pause to review this frame." : "Check the suggested values against the screenshot.")
    }
    func load() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png,.jpeg,.heic,.tiff]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let image = NSImage(contentsOf:url)?.cgImage(forProposedRect:nil,context:nil,hints:nil) else {
            status = "Couldn’t read that image."
            return
        }
        start(imported:image)
    }
    func openReview() {
        do {
            guard let template = Bundle.main.url(forResource:"FamilyReview",withExtension:"html") else {
                throw Problem("Family review template missing.")
            }
            let inventory = Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("Inventory")
            try FileManager.default.createDirectory(at:inventory,withIntermediateDirectories:true)
            let output = inventory.appendingPathComponent("Family review " + UUID().uuidString + ".html")
            let entries = saved.isEmpty ? log.entries : saved
            let page = try ReviewEntry.page(String(contentsOf:template,encoding:.utf8), entries:entries, dex:dexLog.matches.sorted())
            try page.write(to:output,atomically:true,encoding:.utf8)
            guard NSWorkspace.shared.open(output) else { throw Problem("Open the family report in Inventory.") }
            status = saved.isEmpty ? "Opened review with \(entries.count) raw records. Verify repeats and tags." :
                "Opened \(entries.count) saved entries. Raw captures are separate."
        } catch { status = error.localizedDescription }
    }
    func export() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "Reviewed session.csv"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try ReviewEntry.csv(saved).write(to:url,atomically:true,encoding:.utf8)
            status = "Exported \(saved.count) entries."
        } catch { status = error.localizedDescription }
    }
}

@main struct ReaderApp:App {
    @StateObject var model = Scanner()
    var body:some Scene {
        Window("GO Reader",id:"main") {
            HStack(spacing:24) {
                ZStack {
                    RoundedRectangle(cornerRadius:22).fill(Color.black.opacity(0.88))
                    if let image = model.frame {
                        Image(decorative:image,scale:1).resizable().scaledToFit().padding(6)
                    } else {
                        VStack(spacing:12) {
                            Image(systemName:"iphone").font(.system(size:50))
                            Text("No frame yet")
                        }.foregroundStyle(.white.opacity(0.7))
                    }
                }.frame(width:304)
                VStack(alignment:.leading,spacing:14) {
                    Text("Appraisal scanner").font(.largeTitle.bold())
                    HStack {
                        Button(model.live ? "Pause & review" : "Start live scan",systemImage:model.live ? "pause.fill":"play.fill") {
                            if model.live { model.pause() } else { model.start() }
                        }.buttonStyle(.borderedProminent).disabled(model.busy && !model.live)
                        Button("Import screenshot…") { model.load() }.disabled(model.busy)
                    }.controlSize(.large)
                    Toggle("Read Lucky Pokédex labels only", isOn:$model.luckyMode)
                        .disabled(model.busy)
                        .onChange(of:model.luckyMode) { _,active in
                            model.dexLog.resetFrame()
                            model.frame=nil
                            model.reading=Reading()
                            model.status=active ? "Show only the Lucky Pokédex. Pause on each page, then verify matches in Family review." : "Appraisal mode. Lucky labels remain available in Family review."
                        }
                    Toggle("Save stable appraisals to Inventory", isOn:$model.logIV).disabled(model.collect || model.luckyMode)
                    Toggle("Record filtered storage grids to Inventory",isOn:$model.collect).disabled(model.logIV || model.luckyMode)
                        .onChange(of:model.collect) { _,_ in model.lastPage = "" }
                    TextField("Batch tags, e.g. Shiny, Trade or Remote Trade",text:$model.traits)
                        .textFieldStyle(.roundedBorder).disabled(model.busy)
                    Text(model.status).frame(minHeight:44,alignment:.leading).foregroundStyle(.secondary)
                    Divider()
                    Text("Review before saving").font(.headline)
                    Grid(alignment:.leading,verticalSpacing:10) {
                        GridRow { Text("Name"); TextField("Displayed name",text:$model.reading.name) }
                        GridRow { Text("CP"); TextField("Combat power",text:$model.reading.cp) }
                        ForEach(0..<3,id:\.self) { i in
                            GridRow {
                                Text(["Attack","Defense","HP"][i])
                                TextField("Unread",text:$model.reading.stats[i])
                            }
                        }
                    }.textFieldStyle(.roundedBorder).disabled(model.busy || model.frame == nil)
                    TextField("Known moves, comma separated",text:$model.moves).textFieldStyle(.roundedBorder).disabled(model.busy)
                    HStack {
                        Toggle("Favorite",isOn:$model.favorite)
                        Toggle("Species, tags and IVs verified",isOn:$model.verified)
                    }.disabled(model.busy || model.frame == nil)
                    HStack {
                        Button("Save to session") {
                            let flags = [model.traits, model.favorite ? "Favorite" : ""].filter { !$0.isEmpty }
                            model.saved.append(ReviewEntry(model.reading, traits:flags.joined(separator:", "), moves:model.moves, verified:model.verified))
                            model.moves = ""
                            model.verified = false
                            model.status = "Saved. Resume scanning or import another screenshot."
                            model.frame = nil
                            model.reading = Reading()
                        }.disabled(model.busy || model.luckyMode || model.frame == nil || !model.reading.complete)
                        if model.reading.complete && model.saved.contains(where: { $0.reading.key == model.reading.key }) {
                            Text("Possible duplicate").foregroundStyle(.orange)
                        }
                    }
                    DisclosureGroup("Detected text") {
                        ScrollView { Text(model.reading.raw).font(.caption).textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading) }
                            .frame(height:85)
                    }
                    Spacer()
                    Divider()
                    HStack {
                        Text("\(model.saved.count) saved").font(.headline)
                        Spacer()
                        Button("Undo last") { model.saved.removeLast() }.disabled(model.saved.isEmpty)
                        Button("Export CSV…") { model.export() }.disabled(model.saved.isEmpty)
                    }
                    Button("Family review…", systemImage:"list.number") { model.openReview() }.disabled(model.busy)
                    Text("Uses saved entries, or raw appraisals if none are saved. Batch tags persist until changed.").font(.caption).foregroundStyle(.secondary)
                }.frame(width:390)
            }.padding(24).frame(minHeight:675)
             .onDisappear { model.pause() }
        }.windowResizability(.contentSize)
    }
}
