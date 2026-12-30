import Foundation

/// عائلات ملفات مهيأة: صور ومستندات وملفات وقوالب ووصفات مركبة
enum MegaCatalogFiles {
    typealias M = MegaCatalog

    static let all: [ToolDef] = imagePresets + pdfPresets + filePresets + templates + recipes

    static func tool(_ id: String, _ ar: String, _ en: String, _ summary: String, _ summaryEN: String,
                     _ cat: ToolCategory, family: String, familyEN: String,
                     preset: [String: String], input: InputKind, params: [ParamDef] = [],
                     icon: String) -> ToolDef {
        M.mk(id, ar, en, cat, icon, summary, summaryEN, input,
             family: family, familyEN: familyEN, params: params, preset: preset)
    }

    // MARK: إعدادات الصور الجاهزة

    static let platformSizes: [(ar: String, en: String, w: Int, h: Int)] = [
        ("منشور مربع", "Square post", 1080, 1080), ("منشور عمودي", "Portrait post", 1080, 1350),
        ("قصة عمودية", "Vertical story", 1080, 1920), ("غلاف أفقي", "Horizontal cover", 1640, 924),
        ("صورة ملف شخصي", "Profile picture", 800, 800), ("مصغرة مقطع", "Video thumbnail", 1280, 720),
        ("خلفية هاتف", "Phone wallpaper", 1170, 2532), ("خلفية هاتف كبير", "Large phone wallpaper", 1290, 2796),
        ("خلفية لوحي", "Tablet wallpaper", 2048, 2732), ("خلفية حاسوب", "Desktop wallpaper", 1920, 1080),
        ("خلفية حاسوب عريضة", "Wide desktop wallpaper", 3440, 1440), ("عرض تقديمي", "Presentation slide", 1920, 1080),
        ("طباعة أربعة بدقة عالية", "A4 print high resolution", 2480, 3508),
        ("طباعة أربعة بدقة متوسطة", "A4 print medium resolution", 1654, 2339),
        ("طباعة خمسة", "A5 print", 1748, 2480), ("صورة جواز", "Passport photo", 600, 600),
        ("صورة شخصية رسمية", "Formal portrait", 900, 1200), ("بطاقة أعمال", "Business card", 1050, 600),
        ("ملصق عمودي", "Vertical poster", 2480, 3508), ("بنر موقع", "Website banner", 1920, 600),
        ("أيقونة تطبيق كبيرة", "Large app icon", 1024, 1024), ("أيقونة تطبيق متوسطة", "Medium app icon", 512, 512),
        ("صورة منتج مربعة", "Square product photo", 2000, 2000),
        ("صورة منتج عمودية", "Portrait product photo", 1500, 2000),
        ("غلاف كتاب", "Book cover", 1600, 2560), ("غلاف مجلة", "Magazine cover", 2480, 3300),
        ("دعوة مربعة", "Square invitation", 1500, 1500), ("دعوة عمودية", "Portrait invitation", 1240, 1748),
        ("شهادة أفقية", "Landscape certificate", 3508, 2480), ("شهادة عمودية", "Portrait certificate", 2480, 3508),
        ("خلفية اجتماعات", "Meeting background", 1920, 1080), ("صورة مقال", "Article image", 1200, 630),
        ("معاينة رابط", "Link preview", 1200, 630), ("صورة قناة", "Channel banner", 2560, 1440),
        ("إعلان مربع", "Square advertisement", 1080, 1080), ("إعلان عمودي", "Portrait advertisement", 1080, 1350),
        ("إعلان قصص", "Story advertisement", 1080, 1920), ("قائمة طعام", "Menu page", 2480, 3508),
        ("سيرة ذاتية مصورة", "Visual resume", 2480, 3508), ("خريطة ذهنية", "Mind map canvas", 2400, 1600),
    ]

    static var imagePresets: [ToolDef] {
        var out: [ToolDef] = []
        let fits: [(ar: String, en: String, code: String)] = [
            ("ملء مع قص", "fill and crop", "fill"), ("احتواء مع خلفية", "fit with background", "fit"),
            ("تمديد كامل", "stretch", "stretch"),
        ]
        let formats: [(ar: String, en: String, code: String)] = [
            ("جي بي إي جي", "JPEG", "جي بي إي جي"), ("بي إن جي", "PNG", "بي إن جي"),
        ]
        for (i, size) in platformSizes.enumerated() {
            for (j, fit) in fits.enumerated() {
                for (k, format) in formats.enumerated() {
                    out.append(tool("mega.img.size.\(i).\(j).\(k)",
                                    "مقاس \(size.ar) بأسلوب \(fit.ar) بصيغة \(format.ar)",
                                    "\(size.en) size with \(fit.en) as \(format.en)",
                                    "جهّز صورتك بمقاس \(size.w) في \(size.h)",
                                    "Prepare your image at \(size.w) by \(size.h)",
                                    .image, family: "مقاسات الصور الجاهزة", familyEN: "Ready image sizes",
                                    preset: ["kind": "imgPreset", "op": "platformSize",
                                             "w": String(size.w), "h": String(size.h),
                                             "fit": fit.code, "format": format.code],
                                    input: .manyImages, icon: "aspectratio.fill"))
                }
            }
        }
        let ratios: [(ar: String, en: String, w: Double, h: Double)] = [
            ("مربع", "square", 1, 1), ("أربعة لثلاثة", "four by three", 4, 3),
            ("ثلاثة لأربعة", "three by four", 3, 4), ("ستة عشر لتسعة", "sixteen by nine", 16, 9),
            ("تسعة لستة عشر", "nine by sixteen", 9, 16), ("ثلاثة لاثنين", "three by two", 3, 2),
            ("اثنان لثلاثة", "two by three", 2, 3), ("أربعة لخمسة", "four by five", 4, 5),
            ("خمسة لأربعة", "five by four", 5, 4), ("واحد وعشرون لتسعة", "twenty one by nine", 21, 9),
            ("خمسة لسبعة", "five by seven", 5, 7), ("سبعة لخمسة", "seven by five", 7, 5),
        ]
        let anchors: [(ar: String, en: String, code: String)] = [
            ("الوسط", "center", "center"), ("الأعلى", "top", "top"), ("الأسفل", "bottom", "bottom"),
            ("اليسار", "left", "left"), ("اليمين", "right", "right"),
            ("أعلى اليسار", "top left", "topLeft"), ("أعلى اليمين", "top right", "topRight"),
            ("أسفل اليسار", "bottom left", "bottomLeft"), ("أسفل اليمين", "bottom right", "bottomRight"),
        ]
        for (i, ratio) in ratios.enumerated() {
            for (j, anchor) in anchors.enumerated() {
                out.append(tool("mega.img.crop.\(i).\(j)",
                                "قص \(ratio.ar) من \(anchor.ar)",
                                "Crop \(ratio.en) from \(anchor.en)",
                                "اقصص الصورة بنسبة \(ratio.ar) مثبتة عند \(anchor.ar)",
                                "Crop the image to \(ratio.en) anchored at \(anchor.en)",
                                .image, family: "قص الصور المهيأ", familyEN: "Preset image crops",
                                preset: ["kind": "imgPreset", "op": "cropRatio",
                                         "rw": String(ratio.w), "rh": String(ratio.h),
                                         "anchor": anchor.code],
                                input: .oneImage, icon: "crop.rotate"))
            }
        }
        // فلاتر بقوى مختلفة، التنفيذ يمزج النتيجة مع الأصل حسب القوة
        let filters: [(ar: String, en: String, ci: String)] = [
            ("أبيض وأسود", "Mono", "CIPhotoEffectMono"), ("نوار", "Noir", "CIPhotoEffectNoir"),
            ("كلاسيكي فوري", "Instant", "CIPhotoEffectInstant"), ("بني قديم", "Sepia", "CISepiaTone"),
            ("ألوان حية", "Chrome", "CIPhotoEffectChrome"), ("باهت", "Fade", "CIPhotoEffectFade"),
            ("معالجة ملونة", "Process", "CIPhotoEffectProcess"), ("نقل سينمائي", "Transfer", "CIPhotoEffectTransfer"),
            ("درجات ناعمة", "Tonal", "CIPhotoEffectTonal"), ("ضبابي", "Blur", "CIGaussianBlur"),
            ("حدة عالية", "Sharpen", "CISharpenLuminance"), ("كرتوني", "Comic", "CIComicEffect"),
            ("نقاط كبيرة", "Pixellate", "CIPixellate"), ("عكس الألوان", "Invert", "CIColorInvert"),
            ("خريطة حرارية", "False color", "CIFalseColor"), ("بوستر", "Posterize", "CIColorPosterize"),
            ("حواف", "Edges", "CIEdges"), ("نقش", "Edge work", "CIEdgeWork"),
            ("بلوري", "Crystallize", "CICrystallize"), ("نقاط ملونة", "Pointillize", "CIPointillize"),
            ("ألوان أحادية", "Monochrome", "CIColorMonochrome"), ("مصفوفة ألوان", "Color matrix", "CIColorMatrix"),
            ("تشبع قصوى", "Vibrance", "CIVibrance"), ("ظلال وإضاءة", "Highlight shadow", "CIHighlightShadowAdjust"),
            ("جاما", "Gamma", "CIGammaAdjust"), ("تعريض", "Exposure", "CIExposureAdjust"),
            ("صبغة", "Hue", "CIHueAdjust"), ("حرارة لون", "Temperature", "CITemperatureAndTint"),
            ("منحنى درجات", "Tone curve", "CIToneCurve"), ("توهج", "Bloom", "CIBloom"),
        ]
        for (i, filter) in filters.enumerated() {
            for strength in [20, 40, 60, 80, 100] {
                out.append(tool("mega.img.filter.\(i).\(strength)",
                                "فلتر \(filter.ar) بقوة \(strength) بالمئة",
                                "\(filter.en) filter at \(strength) percent",
                                "طبّق فلتر \(filter.ar) ممزوجًا مع الأصل بقوة \(strength) بالمئة",
                                "Apply the \(filter.en) filter blended at \(strength) percent",
                                .image, family: "فلاتر الصور بقوى", familyEN: "Image filters by strength",
                                preset: ["kind": "imgPreset", "op": "filter",
                                         "ci": filter.ci, "strength": String(strength)],
                                input: .manyImages, icon: "camera.filters"))
            }
        }
        // مظاهر ضبط جاهزة
        let looks: [(ar: String, en: String, bright: Int, contrast: Int, sat: Int, sharp: Int)] = [
            ("مشرق", "Bright", 12, 105, 110, 20), ("دافئ ناعم", "Soft warm", 6, 98, 108, 10),
            ("بارد نظيف", "Clean cool", 4, 104, 92, 25), ("تباين قوي", "Strong contrast", 0, 130, 112, 30),
            ("باهت هادئ", "Calm faded", 8, 88, 72, 0), ("ألوان غنية", "Rich color", 2, 108, 140, 20),
            ("ألوان هادئة", "Muted color", 4, 96, 68, 10), ("حدة قصوى", "Maximum sharpness", 0, 106, 104, 90),
            ("نعومة بورتريه", "Portrait softness", 8, 94, 96, 0), ("ليل واضح", "Clear night", 18, 112, 104, 35),
            ("شمس قوية", "Harsh sun fix", -8, 96, 98, 15), ("داخلي مصفر", "Indoor yellow fix", 6, 102, 88, 20),
            ("طعام شهي", "Appetizing food", 6, 108, 132, 30), ("طبيعة خضراء", "Green nature", 4, 106, 126, 25),
            ("سماء زرقاء", "Blue sky", 4, 104, 122, 20), ("بشرة طبيعية", "Natural skin", 6, 98, 94, 8),
            ("وثيقة واضحة", "Clear document", 14, 128, 40, 60), ("سبورة", "Whiteboard", 16, 124, 55, 50),
            ("قديم دافئ", "Warm vintage", 4, 92, 82, 0), ("سينمائي هادئ", "Calm cinema", -2, 112, 86, 15),
        ]
        for (i, look) in looks.enumerated() {
            out.append(tool("mega.img.look.\(i)",
                            "مظهر \(look.ar)", "\(look.en) look",
                            "ضبط جاهز للإضاءة والتباين والتشبع والحدة",
                            "Ready adjustment for light, contrast, saturation and sharpness",
                            .image, family: "مظاهر الصور", familyEN: "Image looks",
                            preset: ["kind": "imgPreset", "op": "look",
                                     "bright": String(look.bright), "contrast": String(look.contrast),
                                     "sat": String(look.sat), "sharp": String(look.sharp)],
                            input: .manyImages, icon: "slider.horizontal.3"))
        }
        let positions9 = anchors
        for (i, pos) in positions9.enumerated() {
            for opacity in [15, 25, 35, 50, 70] {
                out.append(tool("mega.img.watermark.\(i).\(opacity)",
                                "علامة مائية عند \(pos.ar) بشفافية \(opacity) بالمئة",
                                "Watermark at \(pos.en) with \(opacity) percent opacity",
                                "ضع نص علامتك عند \(pos.ar)",
                                "Place your watermark text at \(pos.en)",
                                .image, family: "علامات الصور المائية", familyEN: "Image watermarks",
                                preset: ["kind": "imgPreset", "op": "watermarkPos",
                                         "anchor": pos.code, "opacity": String(opacity)],
                                input: .manyImages,
                                params: [M.txt("text", "نص العلامة", "Watermark text", "حقوقي محفوظة")],
                                icon: "drop.fill"))
            }
        }
        let colors: [(ar: String, en: String, hex: String)] = [
            ("أبيض", "white", "#FFFFFF"), ("أسود", "black", "#000000"), ("أحمر", "red", "#DC2626"),
            ("أزرق", "blue", "#2563EB"), ("أخضر", "green", "#16A34A"), ("أصفر", "yellow", "#FACC15"),
            ("برتقالي", "orange", "#EA580C"), ("بنفسجي", "purple", "#7C3AED"),
        ]
        for (i, pos) in positions9.enumerated() {
            for (j, color) in colors.enumerated() {
                out.append(tool("mega.img.text.\(i).\(j)",
                                "نص عند \(pos.ar) بلون \(color.ar)",
                                "Text at \(pos.en) in \(color.en)",
                                "اكتب نصك على الصورة عند \(pos.ar)",
                                "Write your text on the image at \(pos.en)",
                                .image, family: "نص على صورة مهيأ", familyEN: "Preset text on image",
                                preset: ["kind": "imgPreset", "op": "textPos",
                                         "anchor": pos.code, "hex": color.hex],
                                input: .oneImage,
                                params: [M.txt("text", "النص", "Text", "عنواني")],
                                icon: "textformat.size.larger"))
            }
        }
        for width in [4, 8, 16, 24, 40, 64] {
            for (j, color) in colors.enumerated() {
                out.append(tool("mega.img.border.\(width).\(j)",
                                "إطار \(color.ar) بسماكة \(width)",
                                "\(color.en) border width \(width)",
                                "أضف إطارًا ملونًا حول الصورة",
                                "Add a colored border around the image",
                                .image, family: "إطارات الصور", familyEN: "Image borders",
                                preset: ["kind": "imgPreset", "op": "border",
                                         "width": String(width), "hex": color.hex],
                                input: .manyImages, icon: "square.dashed"))
            }
        }
        for radius in [8, 16, 24, 32, 48, 64, 96, 128] {
            out.append(tool("mega.img.rounded.\(radius)",
                            "زوايا دائرية بنصف قطر \(radius)",
                            "Rounded corners radius \(radius)",
                            "دوّر زوايا الصورة بخلفية شفافة",
                            "Round the image corners with transparency",
                            .image, family: "إطارات الصور", familyEN: "Image borders",
                            preset: ["kind": "imgPreset", "op": "rounded", "radius": String(radius)],
                            input: .manyImages, icon: "rectangle.roundedtop.fill"))
        }
        for quality in [10, 20, 30, 40, 50, 60, 70, 80, 90, 95] {
            for scale in [25, 50, 75, 90, 100] {
                out.append(tool("mega.img.compress.\(quality).\(scale)",
                                "ضغط صورة بجودة \(quality) ومقاس \(scale) بالمئة",
                                "Compress image quality \(quality) scale \(scale) percent",
                                "اضغط الصورة بهذه الجودة وهذا المقاس",
                                "Compress with this quality and scale",
                                .image, family: "ضغط الصور المهيأ", familyEN: "Preset image compression",
                                preset: ["kind": "imgPreset", "op": "compressPreset",
                                         "quality": String(quality), "scale": String(scale)],
                                input: .manyImages, icon: "arrow.down.right.and.arrow.up.left.circle.fill"))
            }
        }
        for kb in [50, 100, 200, 300, 500, 750, 1000, 1500, 2000, 3000, 5000, 8000] {
            out.append(tool("mega.img.target.\(kb)",
                            "صورة بحجم \(kb) كيلوبايت تقريبًا",
                            "Image near \(kb) kilobytes",
                            "اضغط حتى تصل الصورة قرب \(kb) كيلوبايت",
                            "Compress the image near \(kb) kilobytes",
                            .image, family: "ضغط الصور المهيأ", familyEN: "Preset image compression",
                            preset: ["kind": "imgPreset", "op": "targetKB", "kb": String(kb)],
                            input: .oneImage, icon: "target"))
        }
        let outFormats: [(ar: String, en: String, code: String)] = [
            ("جي بي إي جي", "JPEG", "جي بي إي جي"), ("بي إن جي", "PNG", "بي إن جي"),
            ("هيك", "HEIC", "هيك"), ("تيف", "TIFF", "تيف"),
        ]
        for (i, format) in outFormats.enumerated() {
            for quality in [50, 70, 85, 95, 100] {
                out.append(tool("mega.img.convert.\(i).\(quality)",
                                "تحويل صورة إلى \(format.ar) بجودة \(quality)",
                                "Convert image to \(format.en) quality \(quality)",
                                "حوّل الصورة إلى صيغة \(format.ar)",
                                "Convert the image to \(format.en)",
                                .image, family: "تحويل صيغ الصور", familyEN: "Image format conversion",
                                preset: ["kind": "imgPreset", "op": "convertPreset",
                                         "format": format.code, "quality": String(quality)],
                                input: .manyImages, icon: "arrow.triangle.2.circlepath"))
            }
            out.append(tool("mega.img.strip.\(i)",
                            "إزالة بيانات الصورة والتحويل إلى \(format.ar)",
                            "Strip image metadata and convert to \(format.en)",
                            "امسح الموقع والجهاز ثم حوّل الصيغة",
                            "Remove location and device data then convert",
                            .image, family: "تحويل صيغ الصور", familyEN: "Image format conversion",
                            preset: ["kind": "imgPreset", "op": "convertPreset",
                                     "format": format.code, "quality": "95"],
                            input: .manyImages, icon: "eye.slash.fill"))
        }
        for angle in [15, 30, 45, 60, 90, 120, 135, 180, 225, 270, 315, 350] {
            out.append(tool("mega.img.rotate.\(angle)",
                            "تدوير صورة \(angle) درجة", "Rotate image \(angle) degrees",
                            "دوّر الصورة بزاوية \(angle) درجة مع توسيع اللوحة",
                            "Rotate the image by \(angle) degrees",
                            .image, family: "تدوير الصور المهيأ", familyEN: "Preset image rotation",
                            preset: ["kind": "imgPreset", "op": "rotateAngle", "angle": String(angle)],
                            input: .manyImages, icon: "rotate.right.fill"))
        }
        for percent in [10, 20, 25, 33, 50, 66, 75, 90, 110, 125, 150, 200] {
            out.append(tool("mega.img.scale.\(percent)",
                            "تغيير مقاس صورة إلى \(percent) بالمئة",
                            "Scale image to \(percent) percent",
                            "غيّر مقاس الصورة مع الحفاظ على النسبة",
                            "Scale the image keeping its ratio",
                            .image, family: "مقاسات الصور الجاهزة", familyEN: "Ready image sizes",
                            preset: ["kind": "imgPreset", "op": "scalePercent", "percent": String(percent)],
                            input: .manyImages, icon: "aspectratio.fill"))
        }
        for size in [16, 20, 29, 40, 58, 60, 76, 80, 87, 120, 152, 167, 180, 1024] {
            out.append(tool("mega.img.icon.\(size)",
                            "أيقونة بمقاس \(size) في \(size)",
                            "Icon at \(size) by \(size)",
                            "جهّز أيقونة مربعة بهذا المقاس",
                            "Prepare a square icon at this size",
                            .image, family: "مقاسات الصور الجاهزة", familyEN: "Ready image sizes",
                            preset: ["kind": "imgPreset", "op": "platformSize",
                                     "w": String(size), "h": String(size),
                                     "fit": "fill", "format": "بي إن جي"],
                            input: .oneImage, icon: "app.fill"))
        }
        for cols in 2...5 {
            for gap in [0, 12, 24] {
                out.append(tool("mega.img.grid.\(cols).\(gap)",
                                "شبكة صور بعدد \(cols) أعمدة ومسافة \(gap)",
                                "Image grid with \(cols) columns and gap \(gap)",
                                "رتّب صورك في شبكة واحدة",
                                "Arrange your images in one grid",
                                .image, family: "تجميع الصور", familyEN: "Image collage",
                                preset: ["kind": "imgPreset", "op": "gridPreset",
                                         "cols": String(cols), "gap": String(gap)],
                                input: .manyImages, icon: "square.grid.2x2.fill"))
            }
        }
        let tiles: [(Int, Int)] = [(2, 2), (3, 3), (2, 3), (3, 2), (4, 4), (1, 3), (3, 1), (2, 4), (4, 2), (3, 4)]
        for (i, tile) in tiles.enumerated() {
            out.append(tool("mega.img.split.\(i)",
                            "تقسيم صورة إلى \(tile.0) أعمدة و\(tile.1) صفوف",
                            "Split image into \(tile.0) columns and \(tile.1) rows",
                            "قطّع الصورة شبكة لصور متجاورة",
                            "Slice the image into a tile grid",
                            .image, family: "تجميع الصور", familyEN: "Image collage",
                            preset: ["kind": "imgPreset", "op": "splitTiles",
                                     "cols": String(tile.0), "rows": String(tile.1)],
                            input: .oneImage, icon: "square.grid.3x3.fill"))
        }
        for size in [64, 96, 128, 192, 256, 320, 384, 512, 640, 768, 1024, 1280] {
            out.append(tool("mega.img.thumb.\(size)",
                            "مصغرة بعرض \(size)", "Thumbnail width \(size)",
                            "اصنع مصغرة بعرض \(size) مع الحفاظ على النسبة",
                            "Make a thumbnail of width \(size)",
                            .image, family: "مقاسات الصور الجاهزة", familyEN: "Ready image sizes",
                            preset: ["kind": "imgPreset", "op": "thumbWidth", "w": String(size)],
                            input: .manyImages, icon: "photo.fill"))
        }
        return out
    }

    // MARK: إعدادات المستندات الجاهزة

    static var pdfPresets: [ToolDef] {
        var out: [ToolDef] = []
        let pageSizes: [(ar: String, en: String, w: Int, h: Int)] = [
            ("أربعة", "A4", 595, 842), ("أخمسة", "A5", 420, 595), ("أثلاثة", "A3", 842, 1191),
            ("رسالة", "Letter", 612, 792), ("قانوني", "Legal", 612, 1008),
            ("تنفيذي", "Executive", 522, 756), ("مربع", "Square", 595, 595),
            ("عرض تقديمي", "Presentation", 960, 540), ("عمودي للهاتف", "Phone portrait", 405, 720),
            ("بطاقة", "Card", 252, 144), ("ملصق", "Poster", 1191, 1684), ("كتاب", "Book", 432, 648),
        ]
        for (i, size) in pageSizes.enumerated() {
            for orient in ["portrait", "landscape"] {
                let orientAr = orient == "portrait" ? "عمودي" : "أفقي"
                let orientEn = orient == "portrait" ? "portrait" : "landscape"
                out.append(tool("mega.pdf.pagesize.\(i).\(orient)",
                                "مقاس صفحات \(size.ar) \(orientAr)",
                                "\(size.en) page size \(orientEn)",
                                "حوّل كل الصفحات إلى مقاس \(size.ar) \(orientAr)",
                                "Convert all pages to \(size.en) \(orientEn)",
                                .pdf, family: "مقاسات المستندات", familyEN: "Document page sizes",
                                preset: ["kind": "pdfPreset", "op": "pageSize",
                                         "w": String(size.w), "h": String(size.h), "orient": orient],
                                input: .onePDF, icon: "arrow.up.left.and.arrow.down.right"))
            }
            for quality in [50, 70, 85, 95] {
                out.append(tool("mega.pdf.fromimages.\(i).\(quality)",
                                "صور إلى مستند \(size.ar) بجودة \(quality)",
                                "Images to \(size.en) document quality \(quality)",
                                "اجمع صورك في مستند بمقاس \(size.ar)",
                                "Combine images into a \(size.en) document",
                                .pdf, family: "إنشاء مستندات مهيأ", familyEN: "Preset document creation",
                                preset: ["kind": "pdfPreset", "op": "fromImagesPreset",
                                         "w": String(size.w), "h": String(size.h),
                                         "quality": String(quality)],
                                input: .manyImages, icon: "photo.on.rectangle.angled"))
            }
        }
        let anchors: [(ar: String, en: String, code: String)] = [
            ("الوسط", "center", "center"), ("الأعلى", "top", "top"), ("الأسفل", "bottom", "bottom"),
            ("أعلى اليسار", "top left", "topLeft"), ("أعلى اليمين", "top right", "topRight"),
            ("أسفل اليسار", "bottom left", "bottomLeft"), ("أسفل اليمين", "bottom right", "bottomRight"),
            ("اليسار", "left", "left"), ("اليمين", "right", "right"),
        ]
        for (i, pos) in anchors.enumerated() {
            for opacity in [10, 20, 30, 45, 60] {
                out.append(tool("mega.pdf.watermark.\(i).\(opacity)",
                                "علامة مستند عند \(pos.ar) بشفافية \(opacity) بالمئة",
                                "Document watermark at \(pos.en) opacity \(opacity) percent",
                                "ضع علامة نصية على كل الصفحات عند \(pos.ar)",
                                "Watermark every page at \(pos.en)",
                                .pdf, family: "علامات المستندات", familyEN: "Document watermarks",
                                preset: ["kind": "pdfPreset", "op": "watermarkPos",
                                         "anchor": pos.code, "opacity": String(opacity)],
                                input: .onePDF,
                                params: [M.txt("text", "نص العلامة", "Watermark text", "نسخة خاصة")],
                                icon: "textformat.alt"))
            }
        }
        let stamps: [(ar: String, en: String, text: String)] = [
            ("ختم مدفوع", "Paid stamp", "مدفوع"), ("ختم مستلم", "Received stamp", "مستلم"),
            ("ختم سري", "Confidential stamp", "سري"), ("ختم مسودة", "Draft stamp", "مسودة"),
            ("ختم معتمد", "Approved stamp", "معتمد"), ("ختم عاجل", "Urgent stamp", "عاجل"),
            ("ختم نسخة أصلية", "Original stamp", "نسخة أصلية"), ("ختم نسخة للمراجعة", "Review copy stamp", "نسخة للمراجعة"),
            ("ختم تمت المراجعة", "Reviewed stamp", "تمت المراجعة"), ("ختم ملغي", "Cancelled stamp", "ملغي"),
            ("ختم نهائي", "Final stamp", "نهائي"), ("ختم للاستخدام الداخلي", "Internal use stamp", "للاستخدام الداخلي"),
        ]
        let stampColors: [(ar: String, en: String, code: String)] = [
            ("أحمر", "red", "أحمر"), ("أزرق", "blue", "أزرق"), ("أخضر", "green", "أخضر"), ("أسود", "black", "أسود"),
        ]
        for (i, stamp) in stamps.enumerated() {
            for (j, pos) in anchors.enumerated() {
                out.append(tool("mega.pdf.stamp.\(i).\(j)",
                                "\(stamp.ar) عند \(pos.ar)",
                                "\(stamp.en) at \(pos.en)",
                                "اختم كل الصفحات عند \(pos.ar)",
                                "Stamp every page at \(pos.en)",
                                .pdf, family: "أختام المستندات", familyEN: "Document stamps",
                                preset: ["kind": "pdfPreset", "op": "stamp",
                                         "text": stamp.text, "anchor": pos.code, "color": "أحمر"],
                                input: .onePDF, icon: "checkmark.seal.fill"))
            }
            for (j, color) in stampColors.enumerated() {
                out.append(tool("mega.pdf.stampcolor.\(i).\(j)",
                                "\(stamp.ar) بلون \(color.ar)",
                                "\(stamp.en) in \(color.en)",
                                "اختم الصفحة الأولى بلون \(color.ar)",
                                "Stamp the first page in \(color.en)",
                                .pdf, family: "أختام المستندات", familyEN: "Document stamps",
                                preset: ["kind": "pdfPreset", "op": "stampFirst",
                                         "text": stamp.text, "color": color.code],
                                input: .onePDF, icon: "checkmark.seal.fill"))
            }
        }
        let numberPositions: [(ar: String, en: String, code: String)] = [
            ("أسفل الوسط", "bottom center", "أسفل الوسط"), ("أسفل اليسار", "bottom left", "أسفل اليسار"),
            ("أسفل اليمين", "bottom right", "أسفل اليمين"), ("أعلى الوسط", "top center", "أعلى الوسط"),
            ("أعلى اليسار", "top left", "أعلى اليسار"), ("أعلى اليمين", "top right", "أعلى اليمين"),
        ]
        let numberFormats: [(ar: String, en: String, code: String)] = [
            ("رقم فقط", "number only", "plain"), ("بين شرطتين", "between dashes", "dashes"),
            ("كلمة صفحة ورقم", "page word and number", "word"), ("رقم من مجموع", "number of total", "ofTotal"),
            ("أرقام رومانية", "roman numerals", "roman"), ("أرقام عربية مشرقية", "Arabic Indic digits", "arabicDigits"),
        ]
        for (i, pos) in numberPositions.enumerated() {
            for (j, format) in numberFormats.enumerated() {
                out.append(tool("mega.pdf.pagenum.\(i).\(j)",
                                "أرقام صفحات عند \(pos.ar) بصيغة \(format.ar)",
                                "Page numbers at \(pos.en) as \(format.en)",
                                "رقّم الصفحات عند \(pos.ar)",
                                "Number pages at \(pos.en)",
                                .pdf, family: "أرقام الصفحات المهيأة", familyEN: "Preset page numbers",
                                preset: ["kind": "pdfPreset", "op": "pageNumbersPreset",
                                         "pos": pos.code, "format": format.code],
                                input: .onePDF,
                                params: [M.num("start", "البدء من", "Start from", "1")],
                                icon: "list.number"))
            }
        }
        for angle in [90, 180, 270] {
            let scopes: [(ar: String, en: String, code: String)] = [
                ("كل الصفحات", "all pages", "all"), ("الصفحات الفردية", "odd pages", "odd"),
                ("الصفحات الزوجية", "even pages", "even"), ("الصفحة الأولى", "first page", "first"),
                ("الصفحة الأخيرة", "last page", "last"),
            ]
            for (j, scope) in scopes.enumerated() {
                out.append(tool("mega.pdf.rotate.\(angle).\(j)",
                                "تدوير \(scope.ar) بزاوية \(angle)",
                                "Rotate \(scope.en) by \(angle) degrees",
                                "دوّر \(scope.ar) فقط",
                                "Rotate \(scope.en) only",
                                .pdf, family: "تدوير المستندات المهيأ", familyEN: "Preset document rotation",
                                preset: ["kind": "pdfPreset", "op": "rotateScope",
                                         "angle": String(angle), "scope": scope.code],
                                input: .onePDF, icon: "rotate.right.fill"))
            }
        }
        let extractPresets: [(ar: String, en: String, code: String)] = [
            ("الصفحة الأولى فقط", "First page only", "first"), ("الصفحة الأخيرة فقط", "Last page only", "last"),
            ("الصفحات الفردية", "Odd pages", "odd"), ("الصفحات الزوجية", "Even pages", "even"),
            ("النصف الأول", "First half", "firstHalf"), ("النصف الثاني", "Second half", "secondHalf"),
            ("أول ثلاث صفحات", "First three pages", "first3"), ("آخر ثلاث صفحات", "Last three pages", "last3"),
            ("حذف الصفحة الأولى", "Remove first page", "dropFirst"), ("حذف الصفحة الأخيرة", "Remove last page", "dropLast"),
            ("كل صفحة ثانية", "Every second page", "every2"), ("كل صفحة ثالثة", "Every third page", "every3"),
        ]
        for (i, preset) in extractPresets.enumerated() {
            out.append(tool("mega.pdf.extract.\(i)", "استخراج \(preset.ar)", "Extract \(preset.en)",
                            "استخرج \(preset.ar) في ملف جديد", "Extract \(preset.en.lowercased()) to a new file",
                            .pdf, family: "استخراج صفحات مهيأ", familyEN: "Preset page extraction",
                            preset: ["kind": "pdfPreset", "op": "extractPreset", "mode": preset.code],
                            input: .onePDF, icon: "doc.badge.plus"))
        }
        for n in 2...12 {
            out.append(tool("mega.pdf.splitevery.\(n)",
                            "تقسيم كل \(n) صفحات في ملف",
                            "Split every \(n) pages into a file",
                            "قسّم المستند مجموعات من \(n) صفحات",
                            "Split the document into groups of \(n) pages",
                            .pdf, family: "تقسيم المستندات المهيأ", familyEN: "Preset document splitting",
                            preset: ["kind": "pdfPreset", "op": "splitEvery", "n": String(n)],
                            input: .onePDF, icon: "doc.on.doc"))
        }
        for percent in [2, 4, 6, 8, 10, 15, 20, 25] {
            out.append(tool("mega.pdf.cropmargin.\(percent)",
                            "قص هوامش بنسبة \(percent) بالمئة",
                            "Crop margins by \(percent) percent",
                            "قلّص هوامش كل الصفحات بنسبة \(percent) بالمئة",
                            "Shrink page margins by \(percent) percent",
                            .pdf, family: "قص المستندات المهيأ", familyEN: "Preset document cropping",
                            preset: ["kind": "pdfPreset", "op": "cropMarginPreset", "percent": String(percent)],
                            input: .onePDF, icon: "crop"))
        }
        for count in [1, 2, 3, 5, 10] {
            let places: [(ar: String, en: String, code: String)] = [
                ("في البداية", "at the start", "start"), ("في النهاية", "at the end", "end"),
                ("بعد الصفحة الأولى", "after first page", "afterFirst"), ("في الوسط", "in the middle", "middle"),
            ]
            for (j, place) in places.enumerated() {
                out.append(tool("mega.pdf.blank.\(count).\(j)",
                                "إضافة \(count) صفحات فارغة \(place.ar)",
                                "Add \(count) blank pages \(place.en)",
                                "أدرج صفحات فارغة \(place.ar)",
                                "Insert blank pages \(place.en)",
                                .pdf, family: "صفحات فارغة مهيأة", familyEN: "Preset blank pages",
                                preset: ["kind": "pdfPreset", "op": "blankPreset",
                                         "count": String(count), "place": place.code],
                                input: .onePDF, icon: "doc.badge.plus.fill"))
            }
        }
        let dpiLevels: [(ar: String, en: String, code: String)] = [
            ("منخفضة", "low", "منخفضة"), ("متوسطة", "medium", "متوسطة"),
            ("عالية", "high", "عالية"), ("فائقة", "ultra", "فائقة"),
        ]
        for (i, dpi) in dpiLevels.enumerated() {
            for format in ["جي بي إي جي", "بي إن جي"] {
                let formatEn = format == "جي بي إي جي" ? "JPEG" : "PNG"
                out.append(tool("mega.pdf.toimages.\(i).\(formatEn)",
                                "مستند إلى صور \(format) بدقة \(dpi.ar)",
                                "Document to \(formatEn) images at \(dpi.en) resolution",
                                "حوّل كل صفحة إلى صورة بدقة \(dpi.ar)",
                                "Convert every page to an image at \(dpi.en) resolution",
                                .pdf, family: "تحويل المستندات المهيأ", familyEN: "Preset document conversion",
                                preset: ["kind": "pdfPreset", "op": "toImagesPreset",
                                         "format": format, "dpi": dpi.code],
                                input: .onePDF, icon: "photo.stack.fill"))
            }
        }
        let compressLevels: [(ar: String, en: String, code: String)] = [
            ("خفيف", "light", "خفيف"),
            ("متوسط", "medium", "متوسط"), ("قوي", "strong", "قوي"),
        ]
        for (i, level) in compressLevels.enumerated() {
            out.append(tool("mega.pdf.compress.\(i)",
                            "ضغط مستند \(level.ar)", "Compress document \(level.en)",
                            "صغّر حجم المستند بضغط \(level.ar) مع عرض الحجمين",
                            "Shrink the document with \(level.en) compression",
                            .pdf, family: "ضغط المستندات المهيأ", familyEN: "Preset document compression",
                            preset: ["kind": "pdfPreset", "op": "compressPreset", "level": level.code],
                            input: .onePDF, icon: "arrow.down.right.and.arrow.up.left"))
        }
        let headerTemplates: [(ar: String, en: String, header: String, footer: String)] = [
            ("رأس جامعي", "University header", "جامعة — كلية — قسم", "صفحة من محاضرة"),
            ("رأس شركة", "Company header", "اسم الشركة", "وثيقة داخلية"),
            ("رأس تقرير", "Report header", "تقرير شهري", "نهاية التقرير"),
            ("رأس عقد", "Contract header", "عقد اتفاق", "توقيع الطرفين في النهاية"),
            ("رأس محاضرة", "Lecture header", "محاضرة", "مراجعة قبل الاختبار"),
            ("رأس واجب", "Assignment header", "واجب منزلي", "الاسم والرقم الجامعي"),
            ("رأس فاتورة", "Invoice header", "فاتورة", "شكرًا لتعاملكم"),
            ("رأس سري", "Confidential header", "سري", "لا يوزع خارج الجهة"),
            ("رأس مسودة", "Draft header", "مسودة للمراجعة", "ليست النسخة النهائية"),
            ("رأس تاريخ فقط", "Date only header", "", "تم الإنشاء بواسطة ENERGY"),
        ]
        for (i, template) in headerTemplates.enumerated() {
            out.append(tool("mega.pdf.headertpl.\(i)",
                            template.ar, template.en,
                            "أضف رأسًا وتذييلًا جاهزين لكل الصفحات",
                            "Add a ready header and footer to every page",
                            .pdf, family: "قوالب رؤوس المستندات", familyEN: "Document header templates",
                            preset: ["kind": "pdfPreset", "op": "headerTemplate",
                                     "header": template.header, "footer": template.footer],
                            input: .onePDF, icon: "rectangle.topthird.inset.filled"))
        }
        return out
    }

    // MARK: إعدادات الملفات الجاهزة

    static var filePresets: [ToolDef] {
        var out: [ToolDef] = []
        for level in 0...3 {
            let names = ["بدون ضغط", "سريع", "متوسط", "أقوى"]
            let namesEn = ["no compression", "fast", "medium", "strongest"]
            out.append(tool("mega.file.zip.\(level)",
                            "أرشيف مضغوط بمستوى \(names[level])",
                            "Archive with \(namesEn[level]) compression",
                            "اجمع ملفاتك في أرشيف بمستوى \(names[level])",
                            "Pack your files with \(namesEn[level]) compression",
                            .archive, family: "أرشفة مهيأة", familyEN: "Preset archiving",
                            preset: ["kind": "filePreset", "op": "zipLevel", "level": String(level)],
                            input: .manyFiles,
                            params: [M.txt("name", "اسم الأرشيف", "Archive name", "أرشيف")],
                            icon: "archivebox.fill"))
        }
        for mb in [1, 2, 5, 10, 16, 25, 50, 100, 200, 500, 1000, 2000] {
            out.append(tool("mega.file.split.\(mb)",
                            "تقسيم ملف إلى أجزاء \(mb) ميجابايت",
                            "Split file into \(mb) megabyte parts",
                            "قسّم ملفك أجزاء مرقمة بحجم \(mb) ميجابايت",
                            "Split your file into numbered \(mb) megabyte parts",
                            .archive, family: "تقسيم الملفات المهيأ", familyEN: "Preset file splitting",
                            preset: ["kind": "filePreset", "op": "splitMB", "mb": String(mb)],
                            input: .oneFile, icon: "scissors"))
        }
        let hashAlgos: [(ar: String, en: String, code: String)] = [
            ("بصمة الرسالة الخامسة", "MD5", "md5"), ("بصمة آمنة أولى", "SHA-1", "sha1"),
            ("بصمة آمنة مئتان وستة وخمسون", "SHA-256", "sha256"),
            ("بصمة آمنة ثلاثمائة وأربعة وثمانون", "SHA-384", "sha384"),
            ("بصمة آمنة خمسمائة واثنا عشر", "SHA-512", "sha512"),
            ("فحص التكرار الدوري", "CRC32", "crc32"),
        ]
        for (i, algo) in hashAlgos.enumerated() {
            out.append(tool("mega.file.hash.\(i)",
                            "بصمة ملف \(algo.ar)", "File fingerprint \(algo.en)",
                            "احسب بصمة ملفاتك بخوارزمية \(algo.ar)",
                            "Hash your files with \(algo.en)",
                            .files, family: "بصمات الملفات", familyEN: "File fingerprints",
                            preset: ["kind": "filePreset", "op": "fileHash", "algo": algo.code],
                            input: .manyFiles, icon: "fingerprint"))
        }
        let renamePatterns: [(ar: String, en: String, pattern: String)] = [
            ("ترقيم بسيط", "Simple numbering", "ملف-{n}"), ("ترقيم مع تاريخ", "Numbering with date", "{date}-{n}"),
            ("محاضرات مرقمة", "Numbered lectures", "محاضرة-{n}"), ("صور مرقمة", "Numbered photos", "صورة-{n}"),
            ("مستندات مرقمة", "Numbered documents", "مستند-{n}"), ("نسخ احتياطية", "Backups", "نسخة-{name}-{date}"),
            ("واجبات", "Assignments", "واجب-{n}"), ("تقارير", "Reports", "تقرير-{n}"),
            ("فواتير", "Invoices", "فاتورة-{n}"), ("عقود", "Contracts", "عقد-{n}"),
            ("اسم وتاريخ", "Name and date", "{name}-{date}"), ("تاريخ واسم", "Date and name", "{date}-{name}"),
            ("مشروع مرقم", "Numbered project", "مشروع-{n}"), ("اجتماعات", "Meetings", "اجتماع-{date}-{n}"),
            ("تسجيلات", "Recordings", "تسجيل-{n}"), ("مقاطع", "Clips", "مقطع-{n}"),
            ("ملفات نهائية", "Final files", "{name}-نهائي"), ("مسودات", "Drafts", "{name}-مسودة"),
            ("مراجعات", "Reviews", "{name}-مراجعة"), ("أرشيف سنوي", "Yearly archive", "أرشيف-{date}-{n}"),
        ]
        for (i, pattern) in renamePatterns.enumerated() {
            out.append(tool("mega.file.rename.\(i)",
                            "إعادة تسمية بنمط \(pattern.ar)",
                            "Rename with \(pattern.en) pattern",
                            "سمّ ملفاتك دفعة واحدة بنمط \(pattern.ar)",
                            "Rename your files in bulk with the \(pattern.en) pattern",
                            .files, family: "أنماط إعادة التسمية", familyEN: "Rename patterns",
                            preset: ["kind": "filePreset", "op": "renamePattern", "pattern": pattern.pattern],
                            input: .manyFiles,
                            params: [M.num("start", "البدء من رقم", "Start from number", "1")],
                            icon: "pencil.and.list.clipboard"))
        }
        // تحويلات نصية بين صيغ مدعومة فعليًا
        let textFormats: [(ar: String, en: String, code: String)] = [
            ("نص عادي", "plain text", "txt"), ("نص مزخرف", "Markdown", "md"),
            ("صفحة ويب", "HTML", "html"), ("بيانات منظمة", "JSON", "json"),
            ("جدول بفواصل", "CSV", "csv"), ("بيانات وصفية", "XML", "xml"),
            ("مستند بي دي إف", "PDF document", "pdf"),
        ]
        for (i, from) in textFormats.enumerated() {
            for (j, to) in textFormats.enumerated() where i != j {
                out.append(tool("mega.file.textconv.\(i).\(j)",
                                "تحويل ملف من \(from.ar) إلى \(to.ar)",
                                "Convert file from \(from.en) to \(to.en)",
                                "حوّل ملفًا نصيًا من \(from.ar) إلى \(to.ar)",
                                "Convert a text file from \(from.en) to \(to.en)",
                                .files, family: "تحويل صيغ المستندات النصية",
                                familyEN: "Text document conversion",
                                preset: ["kind": "filePreset", "op": "textConvert",
                                         "from": from.code, "to": to.code],
                                input: .oneFile, icon: "arrow.triangle.2.circlepath.doc.on.clipboard"))
            }
        }
        let extensions = ["pdf", "jpg", "png", "heic", "mp4", "mov", "mp3", "m4a", "docx", "xlsx",
                          "pptx", "txt", "csv", "json", "zip", "md", "html", "xml", "gif", "wav"]
        let extensionNames = ["مستندات", "صور مضغوطة", "صور شفافة", "صور آيفون", "مقاطع", "مقاطع آيفون",
                              "صوتيات", "تسجيلات", "وورد", "إكسل", "عروض", "نصوص", "جداول", "بيانات",
                              "أرشيفات", "نصوص مزخرفة", "صفحات ويب", "ملفات وصفية", "صور متحركة", "صوتيات خام"]
        for (i, ext) in extensions.enumerated() {
            out.append(tool("mega.file.find.\(i)",
                            "ملفات المكتبة: \(extensionNames[i])",
                            "Library files with \(ext) extension",
                            "اعرض كل ملفات مكتبتك بهذا الامتداد مع أحجامها",
                            "List every library file with this extension",
                            .files, family: "بحث المكتبة بالامتداد", familyEN: "Library search by extension",
                            preset: ["kind": "filePreset", "op": "findExtension", "ext": ext],
                            input: .none, icon: "magnifyingglass"))
        }
        let libraryReports: [(ar: String, en: String, op: String)] = [
            ("أكبر عشرين ملفًا", "Twenty largest files", "largest20"),
            ("أحدث عشرين ملفًا", "Twenty newest files", "newest20"),
            ("أقدم عشرين ملفًا", "Twenty oldest files", "oldest20"),
            ("توزيع المكتبة بالأنواع", "Library breakdown by type", "byType"),
            ("توزيع المكتبة بالأشهر", "Library breakdown by month", "byMonth"),
            ("ملفات فارغة في المكتبة", "Empty files in library", "empty"),
            ("ملفات بلا امتداد", "Files without extension", "noExt"),
            ("إحصاء شامل للمكتبة", "Full library statistics", "stats"),
        ]
        for (i, report) in libraryReports.enumerated() {
            out.append(tool("mega.file.report.\(i)", report.ar, report.en,
                            "اعرض تقرير \(report.ar) من مكتبتك",
                            "Show the \(report.en.lowercased()) report",
                            .files, family: "تقارير المكتبة", familyEN: "Library reports",
                            preset: ["kind": "filePreset", "op": "libraryReport", "mode": report.op],
                            input: .none, icon: "chart.bar.doc.horizontal.fill"))
        }
        return out
    }

    // MARK: قوالب جامعة وشغل

    static var templates: [ToolDef] {
        let items: [(ar: String, en: String, code: String, fields: [String])] = [
            ("غلاف واجب جامعي", "University assignment cover", "assignmentCover",
             ["الجامعة", "الكلية", "المقرر", "الاسم", "الرقم الجامعي", "الشعبة"]),
            ("تقرير مختبر", "Lab report", "labReport", ["العنوان", "الهدف", "الأدوات", "الخطوات", "النتائج", "الاستنتاج"]),
            ("تقرير مشروع", "Project report", "projectReport", ["العنوان", "المقدمة", "الأهداف", "المنهجية", "النتائج", "الخاتمة"]),
            ("محضر اجتماع", "Meeting minutes", "meeting", ["العنوان", "التاريخ", "الحضور", "النقاط", "القرارات", "المهام"]),
            ("فاتورة بسيطة", "Simple invoice", "invoice", ["الجهة", "العميل", "البنود", "المجموع", "الضريبة", "الإجمالي"]),
            ("عرض سعر", "Price quotation", "quotation", ["الجهة", "العميل", "البنود", "المجموع", "الصلاحية"]),
            ("خطاب رسمي", "Formal letter", "letter", ["إلى", "الموضوع", "النص", "الاسم", "التوقيع"]),
            ("طلب إجازة", "Leave request", "leave", ["الاسم", "القسم", "من تاريخ", "إلى تاريخ", "السبب"]),
            ("سيرة ذاتية", "Resume", "resume", ["الاسم", "المسمى", "الملخص", "الخبرات", "التعليم", "المهارات"]),
            ("خطة مذاكرة أسبوعية", "Weekly study plan", "studyPlan", ["المقررات", "الأيام", "الساعات", "الأهداف"]),
            ("ملخص محاضرة", "Lecture summary", "lectureSummary", ["المقرر", "العنوان", "النقاط", "التعاريف", "أسئلة"]),
            ("بطاقة مراجعة", "Review card", "reviewCard", ["الموضوع", "التعريف", "مثال", "ملاحظة"]),
            ("قائمة مهام يومية", "Daily task list", "tasks", ["التاريخ", "المهام", "الأولويات", "ملاحظات"]),
            ("خطة مشروع", "Project plan", "projectPlan", ["الهدف", "المراحل", "المسؤوليات", "المواعيد", "المخاطر"]),
            ("تقرير زيارة", "Visit report", "visit", ["الجهة", "التاريخ", "الهدف", "الملاحظات", "التوصيات"]),
            ("شهادة تقدير", "Certificate of appreciation", "certificate", ["الاسم", "السبب", "الجهة", "التاريخ"]),
            ("دعوة مناسبة", "Event invitation", "invitation", ["المناسبة", "المكان", "التاريخ", "الوقت"]),
            ("قائمة مشتريات", "Shopping list", "shopping", ["الأصناف", "الكميات", "ملاحظات"]),
            ("ميزانية شهرية", "Monthly budget", "budget", ["الدخل", "المصروفات", "الادخار", "ملاحظات"]),
            ("سجل حضور", "Attendance sheet", "attendance", ["المقرر", "التاريخ", "الأسماء", "الحالة"]),
            ("نموذج تقييم", "Evaluation form", "evaluation", ["الاسم", "المعايير", "الدرجات", "الملاحظات"]),
            ("وصفة طبخ", "Recipe card", "recipeCard", ["الاسم", "المكونات", "الخطوات", "الوقت"]),
            ("خطة سفر", "Travel plan", "travel", ["الوجهة", "الأيام", "الأماكن", "الميزانية"]),
            ("عقد بسيط", "Simple agreement", "agreement", ["الطرف الأول", "الطرف الثاني", "البنود", "التوقيع"]),
        ]
        var out: [ToolDef] = []
        for (i, item) in items.enumerated() {
            for format in ["pdf", "txt"] {
                let formatAr = format == "pdf" ? "مستند" : "نص"
                let formatEn = format == "pdf" ? "PDF" : "text"
                out.append(tool("mega.template.\(i).\(format)",
                                "قالب \(item.ar) بصيغة \(formatAr)",
                                "\(item.en) template as \(formatEn)",
                                "املأ الحقول في سطور وولّد \(item.ar) جاهزًا",
                                "Fill the fields and generate a ready \(item.en.lowercased())",
                                .files, family: "قوالب جاهزة", familyEN: "Ready templates",
                                preset: ["kind": "template", "code": item.code,
                                         "title": item.ar, "fields": item.fields.joined(separator: "|"),
                                         "format": format],
                                input: .text, icon: "doc.badge.gearshape.fill"))
            }
        }
        return out
    }

    // MARK: وصفات مركبة جاهزة

    static var recipes: [ToolDef] {
        let items: [(ar: String, en: String, code: String, input: InputKind, icon: String)] = [
            ("تجهيز صور واجب للإرسال", "Prepare assignment photos to send", "assignmentPhotos", .manyImages, "paperplane.fill"),
            ("صور إلى مستند مضغوط", "Images to compressed document", "imagesPdfCompress", .manyImages, "doc.zipper"),
            ("مستند محمي بعلامة مائية", "Watermarked protected document", "pdfWatermarkProtect", .onePDF, "lock.doc.fill"),
            ("مستند مرقم مع رأس وتذييل", "Numbered document with header", "pdfNumberHeader", .onePDF, "list.number"),
            ("ضغط مستند وأرشفته", "Compress and archive document", "pdfCompressZip", .onePDF, "archivebox.fill"),
            ("استخراج نص وتلخيصه", "Extract text and summarize", "pdfTextSummary", .onePDF, "text.quote"),
            ("صورة نظيفة بلا بيانات", "Clean image without metadata", "imageClean", .manyImages, "eye.slash.fill"),
            ("صورة مربعة للمنصات", "Square image for platforms", "imageSquarePlatform", .oneImage, "square.fill"),
            ("مقطع خفيف للإرسال", "Light clip to send", "videoLight", .oneVideo, "paperplane.fill"),
            ("صوت مقطع ملخص نصيًا", "Clip audio summarized as text", "videoAudioSummary", .oneVideo, "waveform.badge.mic"),
            ("أرشيف محاضرات مرقم", "Numbered lectures archive", "lecturesArchive", .manyFiles, "archivebox.fill"),
            ("نسخة احتياطية مشفرة", "Encrypted backup", "encryptedBackup", .manyFiles, "lock.fill"),
        ]
        var out: [ToolDef] = []
        for (i, item) in items.enumerated() {
            out.append(tool("mega.recipe.\(i)", item.ar, item.en,
                            "وصفة مركبة تنفذ خطوات متتالية بضغطة واحدة",
                            "A composite recipe that runs steps in one tap",
                            .quick, family: "وصفات مركبة جاهزة", familyEN: "Ready composite recipes",
                            preset: ["kind": "recipe", "code": item.code],
                            input: item.input,
                            params: item.code == "pdfWatermarkProtect" || item.code == "encryptedBackup"
                                ? [M.txt("text", "نص العلامة أو كلمة المرور", "Watermark text or password", "نسخة خاصة")]
                                : [],
                            icon: item.icon))
        }
        return out
    }
}
