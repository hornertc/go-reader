import AppKit
import ScreenCaptureKit

// Keep only the newest frame while Vision is working.
final class WindowFeed: NSObject, SCStreamOutput, SCStreamDelegate {
    let frames = AsyncThrowingStream<CGImage,Error>.makeStream(bufferingPolicy:.bufferingNewest(1))
    private let context = CIContext()
    func stream(_ stream: SCStream, didStopWithError error: Error) {
        frames.continuation.finish(throwing:error)
    }
    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen, sampleBuffer.isValid,
              let buffer = sampleBuffer.imageBuffer else { return }
        let image = CIImage(cvPixelBuffer:buffer)
        if let frame = context.createCGImage(image,from:image.extent) {
            frames.continuation.yield(frame)
        }
    }
}

extension Scanner: SCContentSharingPickerObserver {
    func chooseWindow() {
        status = "Select the iPhone Mirroring window in the macOS picker."
        let picker = SCContentSharingPicker.shared
        var options = SCContentSharingPickerConfiguration()
        options.allowedPickerModes = [.singleWindow]
        options.excludedBundleIDs = [Bundle.main.bundleIdentifier ?? "org.goreader.community"]
        options.allowsChangingSelectedContent = false
        picker.defaultConfiguration = options
        picker.add(self)
        picker.isActive = true
        picker.present(using:.window)
    }
    nonisolated func contentSharingPicker(_ picker:SCContentSharingPicker, didCancelFor stream:SCStream?) {
        Task { @MainActor in
            guard live else { return }
            pause()
            status = "Selection canceled. Start live scan to try again."
        }
    }
    nonisolated func contentSharingPickerStartDidFailWithError(_ error:Error) {
        Task { @MainActor in
            pause()
            status = error.localizedDescription
        }
    }
    nonisolated func contentSharingPicker(_ picker:SCContentSharingPicker, didUpdateWith filter:SCContentFilter, for stream:SCStream?) {
        Task { @MainActor in
            guard live, stream == nil else { return }
            if #available(macOS 15.2, *) {
                guard filter.includedWindows.count == 1,
                      filter.includedWindows.first?.owningApplication?.bundleIdentifier == "com.apple.ScreenContinuity" else {
                    pause()
                    status = "Please select only iPhone Mirroring."
                    return
                }
            }
            start(selected:filter)
        }
    }
    func capture(_ filter:SCContentFilter) async throws {
        let rect = filter.contentRect
        guard rect.height > rect.width, rect.width > 100 else {
            throw Problem("Connect iPhone Mirroring in portrait mode and try again.")
        }
        let config = SCStreamConfiguration()
        config.width = Int(rect.width*2)
        config.height = Int(rect.height*2)
        config.showsCursor = false
        config.ignoreShadowsSingleWindow = true
        config.scalesToFit = true
        config.capturesAudio = false
        config.minimumFrameInterval = CMTime(value:1,timescale:5)
        let feed = WindowFeed()
        let stream = SCStream(filter:filter,configuration:config,delegate:feed)
        try stream.addStreamOutput(feed,type:.screen,sampleHandlerQueue:DispatchQueue(label:"reader.frames"))
        try await stream.startCapture()
        defer { stream.stopCapture(completionHandler:nil) }
        for try await image in feed.frames.stream {
            try Task.checkCancellation()
            try await analyze(image)
        }
        try Task.checkCancellation()
        throw Problem("Sharing ended. Start live scan to reconnect.")
    }
}
