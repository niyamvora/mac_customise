// Gets the two tram clips ready for the desktop: 4K, in the painting's own colours, and meeting the painting so closely that a swap doesn't show.
// usage: clips <picDir> <outDir> coming|leaving
import AVFoundation
import CoreImage
import VideoToolbox

let args = CommandLine.arguments
guard args.count == 4 else { print("usage: clips <picDir> <outDir> coming|leaving"); exit(2) }
let pics = URL(fileURLWithPath: args[1]), out = URL(fileURLWithPath: args[2])
let W = 1280, H = 720, fps: Int32 = 24
struct Failed: Error, CustomStringConvertible { let description: String }

// Frames, counted from 0, in which the clip has the tram exactly where evening.png has it. New clips need new numbers here.
let stop = 95, go = 23, gone = 204
// The clip rolls on past the painting's spot, so from `brake` on it is slowed evenly to a standstill at `stop`; that takes twice as many frames.
let brake = 56, braking = (stop - brake) * 2
let arriving = (0..<brake).map(Double.init) + (0...braking).map { let left = 1 - Double($0) / Double(braking); return Double(stop) - Double(stop - brake) * left * left }
let leaving = (go...gone).map(Double.init)

let ci = CIContext(options: [.workingColorSpace: NSNull(), .workingFormat: CIFormat.RGBAh])   // plain numbers, no colour conversion on the way
func buffer(_ w: Int, _ h: Int) -> CVPixelBuffer {
    var b: CVPixelBuffer?
    CVPixelBufferCreate(nil, w, h, kCVPixelFormatType_64RGBAHalf, [kCVPixelBufferIOSurfacePropertiesKey: [:], kCVPixelBufferMetalCompatibilityKey: true] as CFDictionary, &b)
    return b!
}
func image(_ b: CVPixelBuffer) -> CIImage { CIImage(cvPixelBuffer: b, options: [.colorSpace: NSNull()]) }
func drawn(_ i: CIImage, _ w: Int = W, _ h: Int = H) -> CVPixelBuffer { let b = buffer(w, h); ci.render(i, to: b, bounds: CGRect(x: 0, y: 0, width: w, height: h), colorSpace: nil); return b }
func frame(_ b: CVPixelBuffer, _ n: Int) -> VTFrameProcessorFrame { VTFrameProcessorFrame(buffer: b, presentationTimeStamp: CMTime(value: CMTimeValue(n), timescale: fps))! }

func frames(of clip: URL) async throws -> [CVPixelBuffer] {
    let asset = AVURLAsset(url: clip), reader = try AVAssetReader(asset: asset)
    guard let track = try await asset.loadTracks(withMediaType: .video).first else { throw Failed(description: "\(clip.lastPathComponent) has no picture") }
    let o = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
    reader.add(o); reader.startReading(); var all: [CVPixelBuffer] = []
    while let s = o.copyNextSampleBuffer() { if let b = CMSampleBufferGetImageBuffer(s) { all.append(drawn(image(b).transformed(by: CGAffineTransform(scaleX: CGFloat(W) / CGFloat(CVPixelBufferGetWidth(b)), y: CGFloat(H) / CGFloat(CVPixelBufferGetHeight(b)))))) } }
    return all
}

func make(_ name: String, _ plan: [Double], meets: Int) async throws {
    let raw = try await frames(of: pics.appending(path: "train_\(name).mp4"))
    guard raw.count > Int(plan.max()!) else { throw Failed(description: "train_\(name).mp4 is too short: \(raw.count) frames") }

    // Positions between two frames are drawn by the Mac's own frame maker.
    let between = VTFrameProcessor()
    try between.startSession(configuration: VTFrameRateConversionConfiguration(frameWidth: W, frameHeight: H, usePrecomputedFlow: false, qualityPrioritization: .quality, revision: VTFrameRateConversionConfiguration.defaultRevision)!)
    var steps: [CVPixelBuffer] = []
    for s in plan {
        let i = Int(s), part = Float(s - Double(i))
        if part < 0.01 { steps.append(raw[i]); continue }
        if part > 0.99 { steps.append(raw[i + 1]); continue }
        let b = buffer(W, H)
        try await between.process(parameters: VTFrameRateConversionParameters(sourceFrame: frame(raw[i], i), nextFrame: frame(raw[i + 1], i + 1), opticalFlow: nil, interpolationPhase: [part], submissionMode: .random, destinationFrames: [frame(b, i)])!)
        steps.append(b)
    }
    between.endSession()

    let done = out.appending(path: "\(name).mov"), file = out.appending(path: "\(name)-unfinished.mov"); try? FileManager.default.removeItem(at: file)
    let writer = try AVAssetWriter(outputURL: file, fileType: .mov)
    let colour = [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2, AVVideoTransferFunctionKey: AVVideoTransferFunction_IEC_sRGB, AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2]
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.hevc, AVVideoWidthKey: 3840, AVVideoHeightKey: 2160, AVVideoColorPropertiesKey: colour,
        AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 45_000_000, AVVideoProfileLevelKey: kVTProfileLevel_HEVC_Main10_AutoLevel as String, AVVideoMaxKeyFrameIntervalKey: 24]])
    let sink = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: nil)
    writer.add(input); guard writer.startWriting() else { throw writer.error! }; writer.startSession(atSourceTime: .zero)

    let big = VTSuperResolutionScalerConfiguration(frameWidth: W, frameHeight: H, scaleFactor: 4, inputType: .video, usePrecomputedFlow: false, qualityPrioritization: .normal, revision: VTSuperResolutionScalerConfiguration.defaultRevision)!
    if big.configurationModelStatus != .ready { print("downloading Apple's upscaling model, once"); try await big.downloadConfigurationModel() }
    let up = VTFrameProcessor(); try up.startSession(configuration: big)
    var last: (VTFrameProcessorFrame, VTFrameProcessorFrame)?
    func upscaled(_ b: CVPixelBuffer, _ n: Int) async throws -> CIImage {
        let from = frame(b, n), to = frame(buffer(W * 4, H * 4), n)
        try await up.process(parameters: VTSuperResolutionScalerParameters(sourceFrame: from, previousFrame: last?.0, previousOutputFrame: last?.1, opticalFlow: nil, submissionMode: last == nil ? .random : .sequential, destinationFrame: to)!)
        last = (from, to)
        // The clips are drawn softer than the paintings; this brings the ink lines up to the same crispness.
        let sharp = image(to.buffer)   // its transparency is not filled in, and one stray value there blanks every filter after it
        return sharp.settingAlphaOne(in: sharp.extent).transformed(by: CGAffineTransform(scaleX: 0.75, y: 0.75), highQualityDownsample: true).clampedToExtent()
            .applyingFilter("CIUnsharpMask", parameters: ["inputRadius": 3, "inputIntensity": 0.8]).cropped(to: CGRect(x: 0, y: 0, width: 3840, height: 2160))
    }
    // Slow colour differences between the clip and the painting where they meet, on a coarse grid. The same goes onto every frame.
    // (Core Image's wide blur loses a little light, more so at the edges, so this is averaged by hand.)
    guard let art = CIImage(contentsOf: pics.appending(path: "evening.png"), options: [.colorSpace: NSNull()]) else { throw Failed(description: "evening.png is missing") }
    let whole = CGRect(x: 0, y: 0, width: 3840, height: 2160), painting = art.transformed(by: CGAffineTransform(scaleX: whole.width / art.extent.width, y: whole.height / art.extent.height))
    let cell = 60, across = 3840 / cell, down = 2160 / cell, grid = buffer(across, down)
    func values(_ b: CVPixelBuffer, _ use: (UnsafeMutablePointer<Float16>, Int) -> Void) { CVPixelBufferLockBaseAddress(b, []); use(CVPixelBufferGetBaseAddress(b)!.assumingMemoryBound(to: Float16.self), CVPixelBufferGetBytesPerRow(b) / 2); CVPixelBufferUnlockBaseAddress(b, []) }
    func coarse(_ i: CIImage) -> [Float] {
        var v = [Float](repeating: 0, count: across * down * 4)
        values(drawn(i, 3840, 2160)) { p, row in for y in 0..<2160 { for x in 0..<3840 { for c in 0..<3 { v[(y / cell * across + x / cell) * 4 + c] += Float(p[y * row + x * 4 + c]) / Float(cell * cell) } } } }
        return v
    }
    let theirs = coarse(try await upscaled(raw[meets], 0)), ours = coarse(painting); last = nil
    values(grid) { p, row in
        for y in 0..<down { for x in 0..<across {
            for c in 0..<3 {
                let near = (-1...1).flatMap { dy in (-1...1).map { dx in ours[(min(max(y + dy, 0), down - 1) * across + min(max(x + dx, 0), across - 1)) * 4 + c] - theirs[(min(max(y + dy, 0), down - 1) * across + min(max(x + dx, 0), across - 1)) * 4 + c] } }
                p[y * row + x * 4 + c] = Float16(0.5 + min(max(near.reduce(0, +) / 9, -0.06), 0.06) / 2)
            }
            p[y * row + x * 4 + 3] = 1
        } }
    }
    let tint = image(drawn(image(grid).clampedToExtent().transformed(by: CGAffineTransform(scaleX: CGFloat(cell), y: CGFloat(cell))).cropped(to: whole), 3840, 2160))

    for (n, b) in steps.enumerated() {
        let four = drawn(tint.applyingFilter("CILinearLightBlendMode", parameters: ["inputBackgroundImage": try await upscaled(b, n)]), 3840, 2160)
        if plan[n] == Double(meets) {   // the swap only goes unseen if this frame and the painting are the same scene
            let gap = drawn(image(four).applyingFilter("CIDifferenceBlendMode", parameters: ["inputBackgroundImage": painting]).applyingFilter("CIAreaAverage", parameters: ["inputExtent": CIVector(cgRect: whole)]), 1, 1)
            CVPixelBufferLockBaseAddress(gap, .readOnly); let p = CVPixelBufferGetBaseAddress(gap)!.assumingMemoryBound(to: Float16.self), off = Float(p[0] + p[1] + p[2]) / 3 * 100; CVPixelBufferUnlockBaseAddress(gap, .readOnly)
            guard off < 8 else { throw Failed(description: "frame \(meets) of train_\(name).mp4 is not the scene in evening.png (\(off)% apart)") }
            print("\(name): meets the painting, \(String(format: "%.1f", off))% apart")
        }
        CVBufferSetAttachments(four, [kCVImageBufferColorPrimariesKey: kCVImageBufferColorPrimaries_ITU_R_709_2, kCVImageBufferTransferFunctionKey: kCVImageBufferTransferFunction_sRGB, kCVImageBufferYCbCrMatrixKey: kCVImageBufferYCbCrMatrix_ITU_R_709_2] as CFDictionary, .shouldPropagate)
        while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(5)) }
        guard sink.append(four, withPresentationTime: CMTime(value: CMTimeValue(n), timescale: fps)) else { throw writer.error ?? Failed(description: "could not write \(file.lastPathComponent)") }
    }
    up.endSession(); input.markAsFinished(); await writer.finishWriting()
    guard writer.status == .completed else { throw writer.error! }
    try? FileManager.default.removeItem(at: done); try FileManager.default.moveItem(at: file, to: done)
    print("\(name): \(steps.count) frames in 4K")
}

do {
    try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
    if args[3] == "coming" { try await make("coming", arriving, meets: stop) } else { try await make("leaving", leaving, meets: go) }
} catch { print("clips: \(error)"); exit(1) }
