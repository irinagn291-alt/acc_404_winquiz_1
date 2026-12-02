import AppKit
import AVFoundation
import Vision

let file = URL(fileURLWithPath: CommandLine.arguments[1])
let destination = URL(fileURLWithPath: CommandLine.arguments[2])
let expectedTime = Double(CommandLine.arguments[3]) ?? 0
let movie = AVURLAsset(url: file)
let frames = AVAssetImageGenerator(asset: movie)
frames.appliesPreferredTrackTransform = true
frames.maximumSize = CGSize(width: 720, height: 900)
frames.requestedTimeToleranceBefore = CMTime(value: 2, timescale: 60)
frames.requestedTimeToleranceAfter = CMTime(value: 2, timescale: 60)

func saveFrame(_ image: CGImage) throws {
    let bitmap = NSBitmapImageRep(cgImage: image)
    guard let png = bitmap.representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
    try png.write(to: destination)
}

if CommandLine.arguments.dropFirst(4).contains("--frame") {
    let frame = try frames.copyCGImage(at: CMTime(seconds: expectedTime, preferredTimescale: 600), actualTime: nil)
    try saveFrame(frame)
    exit(0)
}

func matchesLaunchPalette(_ image: CGImage) -> Bool {
    let edge = CGRect(x: Double(image.width) * 0.21, y: Double(image.height) * 0.24, width: 3, height: 3)
    guard let patch = image.cropping(to: edge) else { return false }
    var rgba = [UInt8](repeating: 0, count: 4)
    let drawn = rgba.withUnsafeMutableBytes { bytes in
        guard let context = CGContext(data: bytes.baseAddress, width: 1, height: 1,
                                      bitsPerComponent: 8, bytesPerRow: 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
        context.draw(patch, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return true
    }
    return drawn && rgba[0] > 232 && rgba[1] > 223 && (192...232).contains(rgba[2])
}

let start = max(0, expectedTime - 0.8)
let end = min(movie.duration.seconds, expectedTime + 5.2)
guard start < end else { exit(1) }
for seconds in stride(from: start, to: end, by: 0.055) {
    guard let image = try? frames.copyCGImage(at: CMTime(seconds: seconds, preferredTimescale: 600),
                                             actualTime: nil), matchesLaunchPalette(image) else { continue }
    let text = VNRecognizeTextRequest()
    text.recognitionLevel = .accurate
    text.recognitionLanguages = ["en-US"]
    text.regionOfInterest = CGRect(x: 0.10, y: 0.33, width: 0.80, height: 0.34)
    try VNImageRequestHandler(cgImage: image).perform([text])
    let names = text.results?.compactMap { $0.topCandidates(1).first?.string } ?? []
    guard names.contains("WinQuiz 1") else { continue }
    try saveFrame(image)
    print("WinQuiz 1 recognized on the system launch screen at \(seconds)s")
    exit(0)
}
exit(1)
