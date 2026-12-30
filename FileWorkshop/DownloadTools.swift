import Foundation

// قسم التحميل هو القسم الوحيد الذي يستخدم الشبكة في التطبيق كله.
// يجلب صفحة الرابط ويستخرج روابط الوسائط المباشرة الظاهرة فيها،
// دون أي تجاوز لحماية أو اشتراك أو تسجيل دخول.

struct MediaLink: Identifiable {
    var id: String { url.absoluteString }
    let url: URL
    let kind: String // مقطع أو صوت أو صورة
}

enum DownloadTools {
    static func platform(for url: URL) -> String {
        let host = (url.host ?? "").lowercased()
        if host.contains("youtube") || host.contains("youtu.be") { return "يوتيوب" }
        if host.contains("tiktok") { return "تيك توك" }
        if host.contains("instagram") { return "انستقرام" }
        if host.contains("twitter") || host.contains("x.com") { return "منصة إكس" }
        if host.contains("facebook") || host.contains("fb.watch") { return "فيسبوك" }
        if host.contains("snapchat") { return "سناب شات" }
        if host.contains("vimeo") { return "فيميو" }
        if host.contains("twitch") { return "تويتش" }
        if host.contains("reddit") { return "ريديت" }
        if host.contains("soundcloud") { return "ساوند كلاود" }
        return "موقع عام"
    }

    static func isDirectMedia(_ url: URL) -> String? {
        let ext = url.pathExtension.lowercased()
        if ["mp4", "mov", "m4v", "webm"].contains(ext) { return "مقطع" }
        if ["mp3", "m4a", "aac", "wav", "ogg"].contains(ext) { return "صوت" }
        if ["jpg", "jpeg", "png", "webp", "gif"].contains(ext) { return "صورة" }
        return nil
    }

    /// استخراج روابط الوسائط من نص صفحة
    static func extractLinks(fromHTML rawHTML: String, base: URL) -> [MediaLink] {
        // صفحات المنصات تهرب الروابط داخل النصوص البرمجية، فنفك التهريب
        // أولًا حتى تظهر الروابط المباشرة كاملة قبل البحث عنها.
        let html = rawHTML
            .replacingOccurrences(of: "\\/", with: "/")
            .replacingOccurrences(of: "\\u002F", with: "/")
            .replacingOccurrences(of: "\\u002f", with: "/")
            .replacingOccurrences(of: "\\u0026", with: "&")
        var found: [String: MediaLink] = [:]
        func add(_ raw: String) {
            var cleaned = raw
                .replacingOccurrences(of: "\\/", with: "/")
                .replacingOccurrences(of: "&amp;", with: "&")
                .replacingOccurrences(of: "\\u0026", with: "&")
            cleaned = cleaned.trimmingCharacters(in: CharacterSet(charactersIn: "\"'<> "))
            guard !cleaned.isEmpty else { return }
            let resolved: URL?
            if cleaned.hasPrefix("//") { resolved = URL(string: "https:" + cleaned) }
            else if cleaned.hasPrefix("http") { resolved = URL(string: cleaned) }
            else { resolved = URL(string: cleaned, relativeTo: base)?.absoluteURL }
            guard let url = resolved, let kind = isDirectMedia(url) else { return }
            found[url.absoluteString] = MediaLink(url: url, kind: kind)
        }
        // وسوم المعاينة الرسمية أولًا
        for pattern in [
            #"<meta[^>]+property=["']og:video(?::url|:secure_url)?["'][^>]+content=["']([^"']+)["']"#,
            #"<meta[^>]+content=["']([^"']+)["'][^>]+property=["']og:video(?::url|:secure_url)?["']"#,
            #"<meta[^>]+property=["']og:image["'][^>]+content=["']([^"']+)["']"#,
            #"<meta[^>]+name=["']twitter:image["'][^>]+content=["']([^"']+)["']"#,
            #"<meta[^>]+property=["']og:audio["'][^>]+content=["']([^"']+)["']"#,
        ] {
            for match in regexGroups(pattern, in: html) { add(match) }
        }
        // أي رابط وسائط مباشر ظاهر في الصفحة
        for match in regexMatches(#"https?://[^\s"'<>]+?\.(?:mp4|mov|m4v|webm|mp3|m4a|aac|wav|ogg|jpg|jpeg|png|webp|gif)(?:\?[^\s"'<>]*)?"#, in: html) {
            add(match)
        }
        // ترتيب: المقاطع أولًا ثم الصوت ثم الصور
        let order = ["مقطع": 0, "صوت": 1, "صورة": 2]
        return found.values.sorted { (order[$0.kind] ?? 9) < (order[$1.kind] ?? 9) }
    }

    static func pageTitle(fromHTML html: String) -> String {
        if let title = regexGroups(#"<meta[^>]+property=["']og:title["'][^>]+content=["']([^"']+)["']"#, in: html).first {
            return stripTags(title)
        }
        if let title = regexGroups("<title[^>]*>(.*?)</title>", in: html).first {
            return stripTags(title).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return "مقطع محمل"
    }

    static func hasStreamingOnly(_ html: String) -> Bool {
        html.contains(".m3u8")
    }
}
