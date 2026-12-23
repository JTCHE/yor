import CraCore
import Foundation

// What becomes of a capture once it is taken: Edit (the Mac's CaptureEditorView, CaptureOverlay.openEditor), a new easel or one of
// the easels there are (MainWindowController.captureFinished), and the shutter (CaptureSound).

/// Edit's drawing, kept until another capture is taken: Edit again goes on with it. A throwaway easel, never in a file.
@MainActor
struct CaptureEditor {
    var easel: OpenEasel
    /// It is on screen.
    var open: Bool
    var id: UUID { easel.editor.document.id }
}

extension Shell {
    var captureEditorState: EaselState? {
        guard let editor = captureEditor, editor.open else { return nil }
        return .init(page: editor.id, folder: EaselFiles.pictures(editor.id).path, board: editor.easel.editor.state(dark: shownDark))
    }

    /// The easel drawn on in `page`: a tab's, a Peek's, or the capture's own.
    func easel(in page: UUID) -> OpenEasel? {
        if let editor = captureEditor, editor.open, editor.id == page { return editor.easel }
        return easelPages.first { $0.page == page }.map { shared.open(easel: $0.easel) }
    }

    func act(onCapture command: ShellCommand, of page: UUID) -> Bool {
        switch command.title {
        // A new capture: nothing edited on it yet.
        case "taken":
            dropCaptureEditor()
            capturedFile = nil
            shutter()
        case "library": return keepInLibrary(command.text)
        case "edit":
            if captureEditor == nil {
                let easel = Easel(title: "")
                captureEditor = .init(easel: OpenEasel(easel, file: EaselFiles.store(easel.id), onCapture: true), open: true)
            }
            captureEditor?.open = true
        // The interface has put the drawing into the capture.
        case "edited":
            guard captureEditor?.open == true else { return false }
            captureEditor?.easel.editor.finishCapture()
            captureEditor?.open = false
            // One in the Library is the one on screen.
            if let file = capturedFile, let png = command.text.flatMap({ Data(base64Encoded: $0) }), PictureSize(png) != nil { try? png.write(to: file, options: .atomic) }
        case "newEasel": return toEasel(nil, command, from: page)
        case let title? where title.hasPrefix("easel:"):
            guard let id = UUID(uuidString: String(title.dropFirst(6))), shared.easelList.contains(where: { $0.id == id }) else { return false }
            return toEasel(id, command, from: page)
        default: return false
        }
        return true
    }

    func dropCaptureEditor() {
        guard let id = captureEditor?.id else { return }
        captureEditor = nil
        // The Image tool's pictures: this drawing's folder, and nothing else.
        try? FileManager.default.removeItem(at: EaselFiles.pictures(id))
    }

    /// CaptureSound.play: the interface makes the sound.
    func shutter() { if store.settings.soundEffects { shutters += 1 } }

    /// MainWindowController.keepInLibrary: in Library ▸ Media (LibraryCaptures), and out of it at a second click. The menu stays.
    private func keepInLibrary(_ text: String?) -> Bool {
        let disk = FileManager.default
        if let file = capturedFile {
            try? disk.removeItem(at: file)
            guard !disk.fileExists(atPath: file.path) else { return false }
            capturedFile = nil
        } else {
            guard let png = text.flatMap({ Data(base64Encoded: $0) }), PictureSize(png) != nil, let folder = MediaScanner.url(.captures) else { return false }
            let file = folder.appendingPathComponent(DesktopCapture.free(DesktopCapture.fileName(Date())) { disk.fileExists(atPath: folder.appendingPathComponent($0).path) })
            do {
                try disk.createDirectory(at: folder, withIntermediateDirectories: true)
                try png.write(to: file, options: .atomic)
            } catch {
                toast(L10n.tr("Failed to Save Capture"))
                return true
            }
            capturedFile = file
        }
        // Media shows them, and an open one reads its folders again.
        let folders = MediaLibrary.showingCaptures(store.settings.mediaFolders)
        if folders != store.settings.mediaFolders { store.settings.mediaFolders = folders }
        MediaScanner.shared.turn &+= 1
        return true
    }

    /// The capture `text`, which was at `x`, `y`, `width` by `height` in the page's picture.
    private func toEasel(_ id: UUID?, _ command: ShellCommand, from page: UUID) -> Bool {
        guard let size = capture?.size, let data = command.text.flatMap({ Data(base64Encoded: $0) }), let picture = PictureSize(data),
              let x = command.x, let y = command.y, let width = command.width, let height = command.height else { return false }
        let url = shownURL, title = littlePage != nil ? littleTitle : shownPeek?.title ?? store.item(page)?.displayTitle ?? ""
        endCapture()
        var sent = false
        let send: @MainActor (String) -> Void = { [weak self] answer in
            guard !sent, let self else { return }
            sent = true
            self.put(data, picture, on: id, source: DesktopCapture.source(url: url, title: title, answer: answer, rect: CGRect(x: x, y: y, width: width, height: height), of: size))
        }
        shared.ask(page, DesktopCapture.sourceScript) { send($0) }
        // Chromium holds a page's answers back while its next address hasn't responded: then without its scroll.
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(ContentCapture.sourceAnswerWait))
            send("")
        }
        return true
    }

    /// EaselFiles.create(withPicture:source:) and MainWindowController.sendCapture.
    private func put(_ data: Data, _ picture: PictureSize, on id: UUID?, source: Easel.Capture?) {
        let fresh = id == nil ? Easel() : nil
        guard let id = id ?? fresh?.id, let name = EaselFiles.keep(data, ending: picture.ending, in: id) else { return toast(L10n.tr("Capture Failed")) }
        func item(on easel: Easel?) -> Easel.Item { DesktopCapture.item(name, width: picture.width, height: picture.height, source: source, on: easel) }
        if var easel = fresh {
            easel.items = [item(on: nil)]
            EaselFiles.store(id).saveNow(easel)
            shared.listed(easel)
        } else if let open = shared.easels[id] {
            // Onto the canvas that shows it, which saves it.
            edit(open) { $0.insert(item(on: $0.document)) }
        } else {
            var easel = EaselFiles.store(id).load(or: { Easel(id: id) })
            easel.items.append(item(on: easel))
            EaselFiles.store(id).saveNow(easel)
            shared.listed(easel)
        }
        let easel = fresh ?? shared.easels[id]?.editor.document ?? EaselFiles.store(id).load(or: { Easel(id: id) })
        // A Little Window and an incognito one have no tabs for it.
        let elsewhere = little != nil || incognito, target = elsewhere ? store.lastNormalWindowID : window
        if let tab = store.allTabs().first(where: { $0.tab?.url == easel.url }) { store.selectTab(tab.id, window: target) } else {
            store.createTab(url: easel.url, title: easel.title, select: true, window: target)
        }
        if elsewhere { shared.bring(target, from: self) } else { order("focusInterface") }
    }
}
