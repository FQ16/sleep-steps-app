import Foundation
import UIKit
import AVFoundation
import ImageIO
import UniformTypeIdentifiers

enum MediaTools {
    static func asset(_ url: URL) -> AVURLAsset { AVURLAsset(url: url) }

    static func export(asset: AVAsset, preset: String, ext: String,
                       base: String, suffix: String,
                       timeRange: CMTimeRange? = nil) async throws -> URL {
        guard let session = AVAssetExportSession(asset: asset, presetName: preset) else {
            throw FWError.msg("صيغة التصدير غير متاحة لهذا الملف")
        }
        let dest = Files.outputURL(base: base, suffix: suffix, ext: ext)
        session.outputURL = dest
        session.outputFileType = ext == "mov" ? .mov : (ext == "m4a" ? .m4a : .mp4)
        session.shouldOptimizeForNetworkUse = true
        if let range = timeRange { session.timeRange = range }
        await withCheckedContinuation { continuation in
            session.exportAsynchronously { continuation.resume() }
        }
        if session.status != .completed {
            try? FileManager.default.removeItem(at: dest)
            throw FWError.msg("فشل تصدير الوسائط: \(session.error?.localizedDescription ?? "سبب غير معروف")")
        }
        return dest
    }

    static func duration(of url: URL) async throws -> Double {
        let asset = asset(url)
        let duration = try await asset.load(.duration)
        let seconds = CMTimeGetSeconds(duration)
        if !seconds.isFinite || seconds <= 0 { throw FWError.msg("تعذر قراءة مدة الملف") }
        return seconds
    }

    static func trimVideo(_ url: URL, start: Double, end: Double) async throws -> URL {
        let total = try await duration(of: url)
        let from = max(0, min(start, total - 0.1))
        let to = end > 0 ? min(end, total) : total
        if to <= from { throw FWError.msg("نهاية القص قبل بدايته") }
        let range = CMTimeRange(start: CMTime(seconds: from, preferredTimescale: 600),
                                end: CMTime(seconds: to, preferredTimescale: 600))
        return try await export(asset: asset(url), preset: AVAssetExportPresetHighestQuality,
                                ext: "mp4", base: url.lastPathComponent, suffix: "مقصوص", timeRange: range)
    }

    static func extractAudio(_ url: URL) async throws -> URL {
        let asset = asset(url)
        let audio = try await asset.loadTracks(withMediaType: .audio)
        if audio.isEmpty { throw FWError.msg("المقطع بلا صوت") }
        return try await export(asset: asset, preset: AVAssetExportPresetAppleM4A,
                                ext: "m4a", base: url.lastPathComponent, suffix: "صوت")
    }

    static func compressVideo(_ url: URL, quality: String) async throws -> (URL, String) {
        let preset: String
        switch quality {
        case "منخفضة": preset = AVAssetExportPresetLowQuality
        case "عالية": preset = AVAssetExportPreset960x540
        default: preset = AVAssetExportPresetMediumQuality
        }
        let before = Fmt.size(of: url)
        let dest = try await export(asset: asset(url), preset: preset, ext: "mp4",
                                    base: url.lastPathComponent, suffix: "مضغوط")
        let after = Fmt.size(of: dest)
        return (dest, "الحجم قبل: \(Fmt.size(before))، وبعد: \(Fmt.size(after)).")
    }

    static func frames(_ url: URL, count: Int) async throws -> [URL] {
        let asset = asset(url)
        let total = try await duration(of: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = CMTime(seconds: 0.5, preferredTimescale: 600)
        generator.requestedTimeToleranceAfter = CMTime(seconds: 0.5, preferredTimescale: 600)
        var results: [URL] = []
        let wanted = max(1, min(count, 60))
        for i in 0..<wanted {
            let at = total * Double(i) / Double(wanted)
            let time = CMTime(seconds: at, preferredTimescale: 600)
            var actual = CMTime.zero
            guard let cg = try? generator.copyCGImage(at: time, actualTime: &actual) else { continue }
            let dest = try ImageTools.save(UIImage(cgImage: cg), base: url.lastPathComponent,
                                           suffix: "لقطة-\(i + 1)", quality: 0.9)
            results.append(dest)
        }
        if results.isEmpty { throw FWError.msg("تعذر استخراج لقطات من المقطع") }
        return results
    }

    static func gif(_ url: URL, start: Double, seconds: Double, width: Int) async throws -> URL {
        let asset = asset(url)
        let total = try await duration(of: url)
        let from = max(0, min(start, total - 0.2))
        let length = min(max(0.5, seconds), total - from, 15)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: max(120, width), height: 0)
        generator.requestedTimeToleranceBefore = CMTime(seconds: 0.1, preferredTimescale: 600)
        generator.requestedTimeToleranceAfter = CMTime(seconds: 0.1, preferredTimescale: 600)
        let fps = 8
        let frameCount = max(2, Int(length * Double(fps)))
        var images: [CGImage] = []
        for i in 0..<frameCount {
            let at = from + length * Double(i) / Double(frameCount)
            var actual = CMTime.zero
            if let cg = try? generator.copyCGImage(at: CMTime(seconds: at, preferredTimescale: 600),
                                                   actualTime: &actual) {
                images.append(cg)
            }
        }
        if images.count < 2 { throw FWError.msg("تعذر بناء الصورة المتحركة من هذا الجزء") }
        let dest = Files.outputURL(base: url.lastPathComponent, suffix: "متحركة", ext: "gif")
        guard let destination = CGImageDestinationCreateWithURL(
            dest as CFURL, UTType.gif.identifier as CFString, images.count, nil) else {
            throw FWError.msg("فشل إنشاء الصورة المتحركة")
        }
        let gifProps: [String: Any] = [kCGImagePropertyGIFDictionary as String:
                                        [kCGImagePropertyGIFLoopCount as String: 0]]
        CGImageDestinationSetProperties(destination, gifProps as CFDictionary)
        let frameProps: [String: Any] = [kCGImagePropertyGIFDictionary as String:
                                          [kCGImagePropertyGIFDelayTime as String: 1.0 / Double(fps)]]
        for image in images {
            CGImageDestinationAddImage(destination, image, frameProps as CFDictionary)
        }
        if !CGImageDestinationFinalize(destination) { throw FWError.msg("فشل حفظ الصورة المتحركة") }
        return dest
    }

    private static func composition(from urls: [URL], includeAudio: Bool) async throws -> AVMutableComposition {
        let comp = AVMutableComposition()
        guard let videoTrack = comp.addMutableTrack(withMediaType: .video,
                                                    preferredTrackID: kCMPersistentTrackID_Invalid) else {
            throw FWError.msg("تعذر بناء المقطع")
        }
        var audioTrack: AVMutableCompositionTrack? = nil
        if includeAudio {
            audioTrack = comp.addMutableTrack(withMediaType: .audio,
                                              preferredTrackID: kCMPersistentTrackID_Invalid)
        }
        var cursor = CMTime.zero
        var firstTransform: CGAffineTransform? = nil
        for url in urls {
            let asset = asset(url)
            let videos = try await asset.loadTracks(withMediaType: .video)
            guard let video = videos.first else { throw FWError.msg("ملف بلا صورة: \(url.lastPathComponent)") }
            let duration = try await asset.load(.duration)
            let range = CMTimeRange(start: .zero, duration: duration)
            try videoTrack.insertTimeRange(range, of: video, at: cursor)
            if firstTransform == nil {
                firstTransform = try await video.load(.preferredTransform)
            }
            if let audioTrack = audioTrack {
                let audios = try await asset.loadTracks(withMediaType: .audio)
                if let audio = audios.first {
                    try? audioTrack.insertTimeRange(range, of: audio, at: cursor)
                }
            }
            cursor = CMTimeAdd(cursor, duration)
        }
        if let transform = firstTransform { videoTrack.preferredTransform = transform }
        return comp
    }

    static func mute(_ url: URL) async throws -> URL {
        let comp = try await composition(from: [url], includeAudio: false)
        return try await export(asset: comp, preset: AVAssetExportPresetHighestQuality,
                                ext: "mp4", base: url.lastPathComponent, suffix: "صامت")
    }

    static func mergeVideos(_ urls: [URL]) async throws -> URL {
        if urls.count < 2 { throw FWError.msg("اختر مقطعين على الأقل") }
        let comp = try await composition(from: urls, includeAudio: true)
        return try await export(asset: comp, preset: AVAssetExportPresetHighestQuality,
                                ext: "mp4", base: urls[0].lastPathComponent, suffix: "مدمج")
    }

    static func speedVideo(_ url: URL, factor: Double) async throws -> URL {
        let asset = asset(url)
        let comp = AVMutableComposition()
        let duration = try await asset.load(.duration)
        let range = CMTimeRange(start: .zero, duration: duration)
        let videos = try await asset.loadTracks(withMediaType: .video)
        guard let video = videos.first,
              let videoTrack = comp.addMutableTrack(withMediaType: .video,
                                                    preferredTrackID: kCMPersistentTrackID_Invalid) else {
            throw FWError.msg("تعذر قراءة المقطع")
        }
        try videoTrack.insertTimeRange(range, of: video, at: .zero)
        videoTrack.preferredTransform = try await video.load(.preferredTransform)
        let audios = try await asset.loadTracks(withMediaType: .audio)
        if let audio = audios.first,
           let audioTrack = comp.addMutableTrack(withMediaType: .audio,
                                                 preferredTrackID: kCMPersistentTrackID_Invalid) {
            try? audioTrack.insertTimeRange(range, of: audio, at: .zero)
        }
        let scaled = CMTimeMultiplyByFloat64(duration, multiplier: 1.0 / factor)
        comp.scaleTimeRange(range, toDuration: scaled)
        return try await export(asset: comp, preset: AVAssetExportPresetHighestQuality,
                                ext: "mp4", base: url.lastPathComponent, suffix: "بسرعة-جديدة")
    }

    static func info(of url: URL) async throws -> String {
        let asset = asset(url)
        let total = try await duration(of: url)
        let videos = try await asset.loadTracks(withMediaType: .video)
        let audios = try await asset.loadTracks(withMediaType: .audio)
        var lines = [
            "الاسم: \(url.lastPathComponent)",
            "المدة: \(Fmt.duration(total))",
            "الحجم: \(Fmt.size(Fmt.size(of: url)))",
            "فيه صوت: \(audios.isEmpty ? "لا" : "نعم")",
        ]
        if let video = videos.first {
            let size = try await video.load(.naturalSize)
            lines.append("المقاس: \(Int(abs(size.width))) في \(Int(abs(size.height)))")
            let rate = try await video.load(.nominalFrameRate)
            lines.append("الإطارات بالثانية: \(Int(rate.rounded()))")
        }
        return lines.joined(separator: "\n")
    }

    // MARK: صوت

    static func trimAudio(_ url: URL, start: Double, end: Double) async throws -> URL {
        let total = try await duration(of: url)
        let from = max(0, min(start, total - 0.1))
        let to = end > 0 ? min(end, total) : total
        if to <= from { throw FWError.msg("نهاية القص قبل بدايته") }
        let range = CMTimeRange(start: CMTime(seconds: from, preferredTimescale: 600),
                                end: CMTime(seconds: to, preferredTimescale: 600))
        return try await export(asset: asset(url), preset: AVAssetExportPresetAppleM4A,
                                ext: "m4a", base: url.lastPathComponent, suffix: "مقصوص", timeRange: range)
    }

    static func mergeAudio(_ urls: [URL]) async throws -> URL {
        if urls.count < 2 { throw FWError.msg("اختر ملفين صوتيين على الأقل") }
        let comp = AVMutableComposition()
        guard let track = comp.addMutableTrack(withMediaType: .audio,
                                               preferredTrackID: kCMPersistentTrackID_Invalid) else {
            throw FWError.msg("تعذر بناء الصوت")
        }
        var cursor = CMTime.zero
        for url in urls {
            let asset = asset(url)
            let audios = try await asset.loadTracks(withMediaType: .audio)
            guard let audio = audios.first else { throw FWError.msg("ملف بلا صوت: \(url.lastPathComponent)") }
            let duration = try await asset.load(.duration)
            try track.insertTimeRange(CMTimeRange(start: .zero, duration: duration), of: audio, at: cursor)
            cursor = CMTimeAdd(cursor, duration)
        }
        return try await export(asset: comp, preset: AVAssetExportPresetAppleM4A,
                                ext: "m4a", base: urls[0].lastPathComponent, suffix: "مدمج")
    }

    static func convertAudio(_ url: URL) async throws -> URL {
        try await export(asset: asset(url), preset: AVAssetExportPresetAppleM4A,
                         ext: "m4a", base: url.lastPathComponent, suffix: "محول")
    }
}
