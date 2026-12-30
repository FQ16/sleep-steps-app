import Foundation

/// عائلات الصوت والمقاطع المهيأة ضمن ما يدعمه نظام الآيفون فعليًا
enum MegaCatalogMedia {
    typealias M = MegaCatalog

    static let all: [ToolDef] = videoPresets + audioPresets

    static func tool(_ id: String, _ ar: String, _ en: String, _ summary: String, _ summaryEN: String,
                     family: String, familyEN: String, preset: [String: String],
                     input: InputKind, icon: String) -> ToolDef {
        M.mk(id, ar, en, .media, icon, summary, summaryEN, input,
             family: family, familyEN: familyEN, preset: preset)
    }

    static var videoPresets: [ToolDef] {
        var out: [ToolDef] = []
        let speeds: [Double] = [0.25, 0.5, 0.75, 0.9, 1.1, 1.25, 1.5, 1.75, 2, 2.5, 3, 4, 5, 8, 10, 16]
        for speed in speeds {
            let label = speed == speed.rounded() ? String(Int(speed)) : String(speed)
            out.append(tool("mega.vid.speed.\(label)",
                            "سرعة مقطع بمقدار \(label) مرة",
                            "Video speed \(label) times",
                            "غيّر سرعة المقطع وصوته إلى \(label) مرة",
                            "Change video and audio speed to \(label) times",
                            family: "سرعات المقاطع", familyEN: "Video speeds",
                            preset: ["kind": "mediaPreset", "op": "videoSpeed", "factor": String(speed)],
                            input: .oneVideo, icon: "gauge.with.dots.needle.50percent"))
            out.append(tool("mega.aud.speed.\(label)",
                            "سرعة صوت بمقدار \(label) مرة",
                            "Audio speed \(label) times",
                            "غيّر سرعة الملف الصوتي إلى \(label) مرة",
                            "Change audio speed to \(label) times",
                            family: "سرعات الصوت", familyEN: "Audio speeds",
                            preset: ["kind": "mediaPreset", "op": "audioSpeed", "factor": String(speed)],
                            input: .oneAudio, icon: "gauge.with.dots.needle.50percent"))
        }
        let presets: [(ar: String, en: String, code: String)] = [
            ("منخفضة", "low", "low"),
            ("متوسطة", "medium", "medium"), ("عالية", "high", "high"),
            ("دقة ثلاثمائة وستين", "360p", "360"), ("دقة خمسمائة وأربعين", "540p", "540"),
            ("دقة سبعمائة وعشرين", "720p", "720"), ("دقة ألف وثمانين", "1080p", "1080"),
            ("دقة أربعة آلاف", "4K", "4k"), ("الأعلى جودة", "highest quality", "highest"),
        ]
        for (i, preset) in presets.enumerated() {
            out.append(tool("mega.vid.compress.\(i)",
                            "ضغط مقطع بجودة \(preset.ar)",
                            "Compress video at \(preset.en) quality",
                            "صدّر المقطع بجودة \(preset.ar) واعرض الحجمين",
                            "Export the video at \(preset.en) quality",
                            family: "ضغط المقاطع المهيأ", familyEN: "Preset video compression",
                            preset: ["kind": "mediaPreset", "op": "videoCompress", "quality": preset.code],
                            input: .oneVideo, icon: "arrow.down.right.video.fill"))
        }
        for count in [1, 2, 3, 4, 5, 6, 8, 10, 12, 15, 20, 30, 40, 60] {
            out.append(tool("mega.vid.frames.\(count)",
                            "استخراج \(count) لقطة من مقطع",
                            "Extract \(count) frames from video",
                            "وزّع \(count) لقطة على مدة المقطع",
                            "Spread \(count) frames across the video",
                            family: "لقطات المقاطع", familyEN: "Video frames",
                            preset: ["kind": "mediaPreset", "op": "frames", "count": String(count)],
                            input: .oneVideo, icon: "film.stack.fill"))
        }
        for width in [160, 240, 320, 360, 480, 640] {
            for seconds in [1, 2, 3, 5, 8] {
                out.append(tool("mega.vid.gif.\(width).\(seconds)",
                                "صورة متحركة بعرض \(width) ومدة \(seconds) ثوان",
                                "Animated image width \(width) for \(seconds) seconds",
                                "اصنع صورة متحركة من بداية المقطع",
                                "Make an animated image from the video start",
                                family: "صور متحركة مهيأة", familyEN: "Preset animated images",
                                preset: ["kind": "mediaPreset", "op": "gif",
                                         "width": String(width), "seconds": String(seconds)],
                                input: .oneVideo, icon: "photo.stack"))
            }
        }
        for percent in [0, 10, 20, 25, 33, 50, 66, 75, 80, 90, 99] {
            out.append(tool("mega.vid.thumb.\(percent)",
                            "مصغرة مقطع عند \(percent) بالمئة من مدته",
                            "Video thumbnail at \(percent) percent of duration",
                            "التقط صورة عند \(percent) بالمئة من مدة المقطع",
                            "Capture a frame at \(percent) percent of the video",
                            family: "لقطات المقاطع", familyEN: "Video frames",
                            preset: ["kind": "mediaPreset", "op": "thumbnailAt", "percent": String(percent)],
                            input: .oneVideo, icon: "photo.fill"))
        }
        let aspects: [(ar: String, en: String, w: Double, h: Double)] = [
            ("مربع", "square", 1, 1), ("عمودي قصص", "vertical story", 9, 16),
            ("أفقي عريض", "wide horizontal", 16, 9), ("أربعة لخمسة", "four by five", 4, 5),
            ("خمسة لأربعة", "five by four", 5, 4), ("ثلاثة لأربعة", "three by four", 3, 4),
            ("أربعة لثلاثة", "four by three", 4, 3), ("سينمائي", "cinematic", 21, 9),
            ("عمودي طويل", "tall vertical", 9, 21), ("ثلاثة لاثنين", "three by two", 3, 2),
        ]
        for (i, aspect) in aspects.enumerated() {
            out.append(tool("mega.vid.crop.\(i)",
                            "قص مقطع بنسبة \(aspect.ar)",
                            "Crop video to \(aspect.en) ratio",
                            "اقصص إطار المقطع من الوسط بنسبة \(aspect.ar)",
                            "Crop the video frame to \(aspect.en)",
                            family: "قص المقاطع المهيأ", familyEN: "Preset video crops",
                            preset: ["kind": "mediaPreset", "op": "videoCrop",
                                     "rw": String(aspect.w), "rh": String(aspect.h)],
                            input: .oneVideo, icon: "crop.rotate"))
        }
        for angle in [90, 180, 270] {
            out.append(tool("mega.vid.rotate.\(angle)",
                            "تدوير مقطع \(angle) درجة", "Rotate video \(angle) degrees",
                            "دوّر إطار المقطع بزاوية \(angle) درجة",
                            "Rotate the video frame by \(angle) degrees",
                            family: "تدوير المقاطع المهيأ", familyEN: "Preset video rotation",
                            preset: ["kind": "mediaPreset", "op": "videoRotate", "angle": String(angle)],
                            input: .oneVideo, icon: "rotate.right.fill"))
        }
        for seconds in [5, 10, 15, 30, 45, 60, 90, 120] {
            out.append(tool("mega.vid.first.\(seconds)",
                            "أول \(seconds) ثانية من مقطع", "First \(seconds) seconds of video",
                            "اقصص أول \(seconds) ثانية فقط", "Keep only the first \(seconds) seconds",
                            family: "قص المقاطع المهيأ", familyEN: "Preset video trimming",
                            preset: ["kind": "mediaPreset", "op": "videoFirst", "seconds": String(seconds)],
                            input: .oneVideo, icon: "scissors.circle.fill"))
            out.append(tool("mega.vid.last.\(seconds)",
                            "آخر \(seconds) ثانية من مقطع", "Last \(seconds) seconds of video",
                            "اقصص آخر \(seconds) ثانية فقط", "Keep only the last \(seconds) seconds",
                            family: "قص المقاطع المهيأ", familyEN: "Preset video trimming",
                            preset: ["kind": "mediaPreset", "op": "videoLast", "seconds": String(seconds)],
                            input: .oneVideo, icon: "scissors.circle.fill"))
            out.append(tool("mega.aud.first.\(seconds)",
                            "أول \(seconds) ثانية من صوت", "First \(seconds) seconds of audio",
                            "اقصص أول \(seconds) ثانية من الصوت", "Keep only the first \(seconds) seconds of audio",
                            family: "قص الصوت المهيأ", familyEN: "Preset audio trimming",
                            preset: ["kind": "mediaPreset", "op": "audioFirst", "seconds": String(seconds)],
                            input: .oneAudio, icon: "waveform.path.ecg"))
            out.append(tool("mega.aud.last.\(seconds)",
                            "آخر \(seconds) ثانية من صوت", "Last \(seconds) seconds of audio",
                            "اقصص آخر \(seconds) ثانية من الصوت", "Keep only the last \(seconds) seconds of audio",
                            family: "قص الصوت المهيأ", familyEN: "Preset audio trimming",
                            preset: ["kind": "mediaPreset", "op": "audioLast", "seconds": String(seconds)],
                            input: .oneAudio, icon: "waveform.path.ecg"))
        }
        for count in [2, 3, 4, 5, 10] {
            out.append(tool("mega.vid.loop.\(count)",
                            "تكرار مقطع \(count) مرات", "Loop video \(count) times",
                            "كرر المقطع \(count) مرات في ملف واحد",
                            "Repeat the video \(count) times in one file",
                            family: "تكرار المقاطع", familyEN: "Video looping",
                            preset: ["kind": "mediaPreset", "op": "videoLoop", "count": String(count)],
                            input: .oneVideo, icon: "repeat.circle.fill"))
            out.append(tool("mega.aud.loop.\(count)",
                            "تكرار صوت \(count) مرات", "Loop audio \(count) times",
                            "كرر الصوت \(count) مرات في ملف واحد",
                            "Repeat the audio \(count) times in one file",
                            family: "تكرار الصوت", familyEN: "Audio looping",
                            preset: ["kind": "mediaPreset", "op": "audioLoop", "count": String(count)],
                            input: .oneAudio, icon: "repeat.circle.fill"))
        }
        let combos: [(ar: String, en: String, code: String)] = [
            ("كتم وضغط متوسط", "Mute and medium compress", "muteCompress"),
            ("كتم وتسريع الضعف", "Mute and double speed", "muteSpeed2"),
            ("استخراج صوت وتلخيصه نصيًا", "Extract audio and summarize", "audioSummary"),
            ("لقطات وشبكة صور", "Frames as image grid", "framesGrid"),
            ("مصغرة وكتم نسخة", "Thumbnail plus muted copy", "thumbMute"),
        ]
        for (i, combo) in combos.enumerated() {
            out.append(tool("mega.vid.combo.\(i)", combo.ar, combo.en,
                            "وصفة مقطع مركبة بضغطة واحدة", "A composite video recipe in one tap",
                            family: "وصفات المقاطع", familyEN: "Video recipes",
                            preset: ["kind": "mediaPreset", "op": "videoCombo", "mode": combo.code],
                            input: .oneVideo, icon: "wand.and.stars"))
        }
        return out
    }

    static var audioPresets: [ToolDef] {
        var out: [ToolDef] = []
        for volume in [10, 25, 50, 75, 90, 110, 125, 150, 200] {
            out.append(tool("mega.aud.volume.\(volume)",
                            "مستوى صوت \(volume) بالمئة", "Audio volume \(volume) percent",
                            "اضبط مستوى الصوت إلى \(volume) بالمئة من الأصل",
                            "Set audio volume to \(volume) percent",
                            family: "مستوى الصوت المهيأ", familyEN: "Preset audio volume",
                            preset: ["kind": "mediaPreset", "op": "audioVolume", "volume": String(volume)],
                            input: .oneAudio, icon: "speaker.wave.2.fill"))
            out.append(tool("mega.vid.volume.\(volume)",
                            "مستوى صوت مقطع \(volume) بالمئة", "Video volume \(volume) percent",
                            "اضبط صوت المقطع إلى \(volume) بالمئة من الأصل",
                            "Set video volume to \(volume) percent",
                            family: "مستوى الصوت المهيأ", familyEN: "Preset audio volume",
                            preset: ["kind": "mediaPreset", "op": "videoVolume", "volume": String(volume)],
                            input: .oneVideo, icon: "speaker.wave.2.fill"))
        }
        for seconds in [1, 2, 3, 5, 8, 10] {
            out.append(tool("mega.aud.fadein.\(seconds)",
                            "تلاشي صوت دخول \(seconds) ثوان", "Audio fade in \(seconds) seconds",
                            "ابدأ الصوت تدريجيًا خلال \(seconds) ثوان",
                            "Fade the audio in over \(seconds) seconds",
                            family: "تلاشي الصوت", familyEN: "Audio fading",
                            preset: ["kind": "mediaPreset", "op": "audioFade", "mode": "in",
                                     "seconds": String(seconds)],
                            input: .oneAudio, icon: "waveform.path"))
            out.append(tool("mega.aud.fadeout.\(seconds)",
                            "تلاشي صوت خروج \(seconds) ثوان", "Audio fade out \(seconds) seconds",
                            "اختم الصوت تدريجيًا خلال \(seconds) ثوان",
                            "Fade the audio out over \(seconds) seconds",
                            family: "تلاشي الصوت", familyEN: "Audio fading",
                            preset: ["kind": "mediaPreset", "op": "audioFade", "mode": "out",
                                     "seconds": String(seconds)],
                            input: .oneAudio, icon: "waveform.path"))
            out.append(tool("mega.aud.fadeboth.\(seconds)",
                            "تلاشي صوت دخول وخروج \(seconds) ثوان",
                            "Audio fade in and out \(seconds) seconds",
                            "ابدأ واختم الصوت تدريجيًا",
                            "Fade the audio in and out",
                            family: "تلاشي الصوت", familyEN: "Audio fading",
                            preset: ["kind": "mediaPreset", "op": "audioFade", "mode": "both",
                                     "seconds": String(seconds)],
                            input: .oneAudio, icon: "waveform.path"))
        }
        let waveColors: [(ar: String, en: String, hex: String)] = [
            ("زمردي", "emerald", "#0E7A6E"), ("أزرق", "blue", "#2563EB"),
            ("أحمر", "red", "#DC2626"), ("بنفسجي", "purple", "#7C3AED"),
            ("برتقالي", "orange", "#EA580C"), ("أسود", "black", "#111827"),
        ]
        for (i, color) in waveColors.enumerated() {
            for width in [800, 1600] {
                out.append(tool("mega.aud.waveform.\(i).\(width)",
                                "موجة صوتية \(color.ar) بعرض \(width)",
                                "\(color.en) audio waveform width \(width)",
                                "ارسم شكل الموجة الصوتية صورة",
                                "Draw the audio waveform as an image",
                                family: "موجات الصوت", familyEN: "Audio waveforms",
                                preset: ["kind": "mediaPreset", "op": "waveform",
                                         "hex": color.hex, "width": String(width)],
                                input: .oneAudio, icon: "waveform"))
            }
        }
        let reports: [(ar: String, en: String, op: String, input: InputKind)] = [
            ("تقرير صوت شامل", "Full audio report", "audioReport", .oneAudio),
            ("تقرير مقطع شامل", "Full video report", "videoReport", .oneVideo),
            ("ذروة مستوى الصوت", "Audio peak level", "audioPeak", .oneAudio),
            ("متوسط مستوى الصوت", "Audio average level", "audioAverage", .oneAudio),
            ("كشف الصمت في صوت", "Detect silence in audio", "audioSilence", .oneAudio),
        ]
        for (i, report) in reports.enumerated() {
            out.append(tool("mega.media.report.\(i)", report.ar, report.en,
                            "حلّل الملف واعرض \(report.ar)", "Analyze the file and show \(report.en.lowercased())",
                            family: "تحليل الوسائط", familyEN: "Media analysis",
                            preset: ["kind": "mediaPreset", "op": report.op],
                            input: report.input, icon: "chart.bar.fill"))
        }
        return out
    }
}
