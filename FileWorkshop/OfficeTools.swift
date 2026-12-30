import Foundation
import UIKit
import PDFKit

// توليد وقراءة ملفات المكتب الحديثة يدويًا: حزمة مضغوطة فيها ملفات وصفية،
// دون أي مكتبات خارجية. التحويل نصي صادق الحدود كما يوضح التطبيق للمستخدم.

enum OfficeTools {
    private static func package(parts: [(String, Data)], base: String, suffix: String, ext: String) throws -> URL {
        let data = try zipWithNames(parts: parts)
        let dest = Files.outputURL(base: base, suffix: suffix, ext: ext)
        try Files.write(data, to: dest)
        return dest
    }

    /// بناء حزمة بأسماء داخلية فيها مجلدات، باستخدام كاتب الأرشيف نفسه عبر ملفات مؤقتة
    private static func zipWithNames(parts: [(String, Data)]) throws -> Data {
        // نعيد استخدام منطق الكتابة ببناء الحزمة مباشرة
        var out = Data()
        var central = Data()
        for (name, data) in parts {
            let nameData = Data(name.utf8)
            let crc = CRC32.compute(data)
            let offset = out.count
            func le16(_ v: UInt16, into d: inout Data) {
                d.append(UInt8(v & 0xFF)); d.append(UInt8((v >> 8) & 0xFF))
            }
            func le32(_ v: UInt32, into d: inout Data) {
                d.append(UInt8(v & 0xFF)); d.append(UInt8((v >> 8) & 0xFF))
                d.append(UInt8((v >> 16) & 0xFF)); d.append(UInt8((v >> 24) & 0xFF))
            }
            le32(0x04034b50, into: &out); le16(20, into: &out); le16(0x0800, into: &out)
            le16(0, into: &out); le16(0, into: &out); le16(0x21, into: &out)
            le32(crc, into: &out); le32(UInt32(data.count), into: &out); le32(UInt32(data.count), into: &out)
            le16(UInt16(nameData.count), into: &out); le16(0, into: &out)
            out.append(nameData); out.append(data)

            le32(0x02014b50, into: &central); le16(20, into: &central); le16(20, into: &central)
            le16(0x0800, into: &central); le16(0, into: &central); le16(0, into: &central); le16(0x21, into: &central)
            le32(crc, into: &central); le32(UInt32(data.count), into: &central); le32(UInt32(data.count), into: &central)
            le16(UInt16(nameData.count), into: &central); le16(0, into: &central); le16(0, into: &central)
            le16(0, into: &central); le16(0, into: &central); le32(0, into: &central); le32(UInt32(offset), into: &central)
            central.append(nameData)
        }
        let centralOffset = out.count
        out.append(central)
        func le16(_ v: UInt16, into d: inout Data) { d.append(UInt8(v & 0xFF)); d.append(UInt8((v >> 8) & 0xFF)) }
        func le32(_ v: UInt32, into d: inout Data) {
            d.append(UInt8(v & 0xFF)); d.append(UInt8((v >> 8) & 0xFF))
            d.append(UInt8((v >> 16) & 0xFF)); d.append(UInt8((v >> 24) & 0xFF))
        }
        le32(0x06054b50, into: &out); le16(0, into: &out); le16(0, into: &out)
        le16(UInt16(parts.count), into: &out); le16(UInt16(parts.count), into: &out)
        le32(UInt32(central.count), into: &out); le32(UInt32(centralOffset), into: &out); le16(0, into: &out)
        return out
    }

    private static func readPart(_ archive: Data, name: String) -> String? {
        guard let entries = try? ZipTools.entries(of: archive),
              let entry = entries.first(where: { $0.name == name }),
              let data = try? ZipTools.extractData(entry: entry, from: archive) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    // MARK: توليد وورد

    static func makeWord(pageTexts: [String], base: String) throws -> URL {
        var paragraphs = ""
        for (i, text) in pageTexts.enumerated() {
            if i > 0 {
                paragraphs += "<w:p><w:r><w:br w:type=\"page\"/></w:r></w:p>"
            }
            for line in text.components(separatedBy: "\n") {
                let clean = line.trimmingCharacters(in: .whitespaces)
                if clean.isEmpty { continue }
                paragraphs += "<w:p><w:pPr><w:bidi/></w:pPr><w:r><w:t xml:space=\"preserve\">\(xmlEscape(clean))</w:t></w:r></w:p>"
            }
        }
        if paragraphs.isEmpty { paragraphs = "<w:p><w:r><w:t>لا يوجد نص</w:t></w:r></w:p>" }
        let document = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>\(paragraphs)<w:sectPr><w:pgSz w:w="11906" w:h="16838"/><w:pgMar w:top="1134" w:right="1134" w:bottom="1134" w:left="1134"/></w:sectPr></w:body></w:document>
        """
        let contentTypes = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>
        """
        let rels = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>
        """
        return try package(parts: [
            ("[Content_Types].xml", Data(contentTypes.utf8)),
            ("_rels/.rels", Data(rels.utf8)),
            ("word/document.xml", Data(document.utf8)),
        ], base: base, suffix: "وورد", ext: "docx")
    }

    // MARK: توليد إكسل

    static func makeExcel(pageTexts: [String], base: String) throws -> URL {
        var rows = ""
        var rowIndex = 1
        for text in pageTexts {
            for line in text.components(separatedBy: "\n") {
                let clean = line.trimmingCharacters(in: .whitespaces)
                if clean.isEmpty { continue }
                let cells = clean.components(separatedBy: "   ")
                    .flatMap { $0.components(separatedBy: "\t") }
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                    .filter { !$0.isEmpty }
                var cellXML = ""
                for (col, cell) in cells.enumerated() {
                    let ref = "\(columnName(col))\(rowIndex)"
                    if let number = Double(cell.replacingOccurrences(of: ",", with: "")) {
                        cellXML += "<c r=\"\(ref)\"><v>\(number)</v></c>"
                    } else {
                        cellXML += "<c r=\"\(ref)\" t=\"inlineStr\"><is><t xml:space=\"preserve\">\(xmlEscape(cell))</t></is></c>"
                    }
                }
                rows += "<row r=\"\(rowIndex)\">\(cellXML)</row>"
                rowIndex += 1
            }
        }
        if rows.isEmpty { rows = "<row r=\"1\"><c r=\"A1\" t=\"inlineStr\"><is><t>لا يوجد نص</t></is></c></row>" }
        let sheet = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData>\(rows)</sheetData></worksheet>
        """
        let workbook = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="البيانات" sheetId="1" r:id="rId1"/></sheets></workbook>
        """
        let workbookRels = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/></Relationships>
        """
        let contentTypes = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/></Types>
        """
        let rels = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>
        """
        return try package(parts: [
            ("[Content_Types].xml", Data(contentTypes.utf8)),
            ("_rels/.rels", Data(rels.utf8)),
            ("xl/workbook.xml", Data(workbook.utf8)),
            ("xl/_rels/workbook.xml.rels", Data(workbookRels.utf8)),
            ("xl/worksheets/sheet1.xml", Data(sheet.utf8)),
        ], base: base, suffix: "إكسل", ext: "xlsx")
    }

    private static func columnName(_ index: Int) -> String {
        var n = index
        var name = ""
        repeat {
            name = String(UnicodeScalar(UInt8(65 + (n % 26)))) + name
            n = n / 26 - 1
        } while n >= 0
        return name
    }

    // MARK: توليد عرض تقديمي

    static func makePPT(pdf: URL) throws -> URL {
        let doc = try PDFTools.open(pdf)
        var parts: [(String, Data)] = []
        var slideOverrides = ""
        var slideRels = ""
        var slideIds = ""
        for i in 0..<doc.pageCount {
            guard let page = doc.page(at: i) else { continue }
            let image = PDFTools.renderPageImage(page, scale: 1.5)
            let imageData = image.jpegData(compressionQuality: 0.8) ?? Data()
            let text = PDFTools.normalizedExtractedText(page.string ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let firstLine = text.components(separatedBy: "\n").first ?? "شريحة \(i + 1)"
            let slide = """
            <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
            <p:sld xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main"><p:cSld><p:spTree><p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/><a:chOff x="0" y="0"/><a:chExt cx="0" cy="0"/></a:xfrm></p:grpSpPr><p:pic><p:nvPicPr><p:cNvPr id="2" name="صورة الصفحة"/><p:cNvPicPr/><p:nvPr/></p:nvPicPr><p:blipFill><a:blip r:embed="rId2"/><a:stretch><a:fillRect/></a:stretch></p:blipFill><p:spPr><a:xfrm><a:off x="457200" y="685800"/><a:ext cx="8229600" cy="4114800"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></p:spPr></p:pic><p:sp><p:nvSpPr><p:cNvPr id="3" name="العنوان"/><p:cNvSpPr/><p:nvPr/></p:nvSpPr><p:spPr><a:xfrm><a:off x="457200" y="228600"/><a:ext cx="8229600" cy="457200"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></p:spPr><p:txBody><a:bodyPr/><a:lstStyle/><a:p><a:r><a:rPr lang="ar-SA" sz="2400" b="1"/><a:t>\(xmlEscape(String(firstLine.prefix(90))))</a:t></a:r></a:p></p:txBody></p:sp></p:spTree></p:cSld><p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr></p:sld>
            """
            let slideRel = """
            <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
            <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout" Target="../slideLayouts/slideLayout1.xml"/><Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="../media/image\(i + 1).jpg"/></Relationships>
            """
            parts.append(("ppt/slides/slide\(i + 1).xml", Data(slide.utf8)))
            parts.append(("ppt/slides/_rels/slide\(i + 1).xml.rels", Data(slideRel.utf8)))
            parts.append(("ppt/media/image\(i + 1).jpg", imageData))
            slideOverrides += "<Override PartName=\"/ppt/slides/slide\(i + 1).xml\" ContentType=\"application/vnd.openxmlformats-officedocument.presentationml.slide+xml\"/>"
            slideRels += "<Relationship Id=\"rId\(i + 2)\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide\" Target=\"slides/slide\(i + 1).xml\"/>"
            slideIds += "<p:sldId id=\"\(256 + i)\" r:id=\"rId\(i + 2)\"/>"
        }
        let presentation = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <p:presentation xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main"><p:sldMasterIdLst><p:sldMasterId id="2147483648" r:id="rId1"/></p:sldMasterIdLst><p:sldIdLst>\(slideIds)</p:sldIdLst><p:sldSz cx="9144000" cy="5143500"/><p:notesSz cx="6858000" cy="9144000"/></p:presentation>
        """
        let presentationRels = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideMaster" Target="slideMasters/slideMaster1.xml"/>\(slideRels)</Relationships>
        """
        let master = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <p:sldMaster xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main"><p:cSld><p:bg><p:bgPr><a:solidFill><a:srgbClr val="FFFFFF"/></a:solidFill><a:effectLst/></p:bgPr></p:bg><p:spTree><p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/><a:chOff x="0" y="0"/><a:chExt cx="0" cy="0"/></a:xfrm></p:grpSpPr></p:spTree></p:cSld><p:clrMap bg1="lt1" tx1="dk1" bg2="lt2" tx2="dk2" accent1="accent1" accent2="accent2" accent3="accent3" accent4="accent4" accent5="accent5" accent6="accent6" hlink="hlink" folHlink="folHlink"/><p:sldLayoutIdLst><p:sldLayoutId id="2147483649" r:id="rId1"/></p:sldLayoutIdLst><p:txStyles><p:titleStyle/><p:bodyStyle/><p:otherStyle/></p:txStyles></p:sldMaster>
        """
        let masterRels = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout" Target="../slideLayouts/slideLayout1.xml"/><Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/theme" Target="../theme/theme1.xml"/></Relationships>
        """
        let layout = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <p:sldLayout xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main" type="blank"><p:cSld name="فارغ"><p:spTree><p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/><a:chOff x="0" cy="0"/><a:chExt cx="0" cy="0"/></a:xfrm></p:grpSpPr></p:spTree></p:cSld><p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr></p:sldLayout>
        """
        let layoutRels = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideMaster" Target="../slideMasters/slideMaster1.xml"/></Relationships>
        """
        let theme = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <a:theme xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" name="ورشة الملفات"><a:themeElements><a:clrScheme name="ألوان"><a:dk1><a:sysClr val="windowText" lastClr="000000"/></a:dk1><a:lt1><a:sysClr val="window" lastClr="FFFFFF"/></a:lt1><a:dk2><a:srgbClr val="1F497D"/></a:dk2><a:lt2><a:srgbClr val="EEECE1"/></a:lt2><a:accent1><a:srgbClr val="0E7A6E"/></a:accent1><a:accent2><a:srgbClr val="C0504D"/></a:accent2><a:accent3><a:srgbClr val="9BBB59"/></a:accent3><a:accent4><a:srgbClr val="8064A2"/></a:accent4><a:accent5><a:srgbClr val="4BACC6"/></a:accent5><a:accent6><a:srgbClr val="F79646"/></a:accent6><a:hlink><a:srgbClr val="0000FF"/></a:hlink><a:folHlink><a:srgbClr val="800080"/></a:folHlink></a:clrScheme><a:fontScheme name="خطوط"><a:majorFont><a:latin typeface="Calibri"/><a:ea typeface=""/><a:cs typeface=""/></a:majorFont><a:minorFont><a:latin typeface="Calibri"/><a:ea typeface=""/><a:cs typeface=""/></a:minorFont></a:fontScheme><a:fmtScheme name="تنسيق"><a:fillStyleLst><a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:fillStyleLst><a:lnStyleLst><a:ln w="9525"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:ln><a:ln w="9525"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:ln><a:ln w="9525"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:ln></a:lnStyleLst><a:effectStyleLst><a:effectStyle><a:effectLst/></a:effectStyle><a:effectStyle><a:effectLst/></a:effectStyle><a:effectStyle><a:effectLst/></a:effectStyle></a:effectStyleLst><a:bgFillStyleLst><a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:bgFillStyleLst></a:fmtScheme></a:themeElements></a:theme>
        """
        let contentTypes = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Default Extension="jpg" ContentType="image/jpeg"/><Override PartName="/ppt/presentation.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml"/><Override PartName="/ppt/slideMasters/slideMaster1.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slideMaster+xml"/><Override PartName="/ppt/slideLayouts/slideLayout1.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slideLayout+xml"/><Override PartName="/ppt/theme/theme1.xml" ContentType="application/vnd.openxmlformats-officedocument.theme+xml"/>\(slideOverrides)</Types>
        """
        let rels = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="ppt/presentation.xml"/></Relationships>
        """
        parts += [
            ("[Content_Types].xml", Data(contentTypes.utf8)),
            ("_rels/.rels", Data(rels.utf8)),
            ("ppt/presentation.xml", Data(presentation.utf8)),
            ("ppt/_rels/presentation.xml.rels", Data(presentationRels.utf8)),
            ("ppt/slideMasters/slideMaster1.xml", Data(master.utf8)),
            ("ppt/slideMasters/_rels/slideMaster1.xml.rels", Data(masterRels.utf8)),
            ("ppt/slideLayouts/slideLayout1.xml", Data(layout.utf8)),
            ("ppt/slideLayouts/_rels/slideLayout1.xml.rels", Data(layoutRels.utf8)),
            ("ppt/theme/theme1.xml", Data(theme.utf8)),
        ]
        return try package(parts: parts, base: pdf.lastPathComponent, suffix: "عرض-تقديمي", ext: "pptx")
    }

    static func makeHTML(pageTexts: [String], base: String) throws -> URL {
        var body = ""
        for (i, text) in pageTexts.enumerated() {
            body += "<section><h2>صفحة \(i + 1)</h2>"
            for line in text.components(separatedBy: "\n") {
                let clean = line.trimmingCharacters(in: .whitespaces)
                if !clean.isEmpty { body += "<p>\(xmlEscape(clean))</p>" }
            }
            body += "</section>"
        }
        let html = """
        <!DOCTYPE html>
        <html lang="ar" dir="rtl"><head><meta charset="utf-8"><title>\(xmlEscape(base))</title>
        <style>body{font-family:-apple-system,sans-serif;margin:24px;line-height:1.9}section{border-bottom:1px solid #ccc;padding:12px 0}</style>
        </head><body>\(body)</body></html>
        """
        let dest = Files.outputURL(base: base, suffix: "صفحة-ويب", ext: "html")
        try Files.write(Data(html.utf8), to: dest)
        return dest
    }

    // MARK: قراءة ملفات المكتب إلى نص

    static func readWord(_ url: URL) throws -> String {
        let data = try Data(contentsOf: url)
        guard let xml = readPart(data, name: "word/document.xml") else {
            throw FWError.msg("هذا الملف ليس وورد حديثًا، الصيغ القديمة غير مدعومة")
        }
        let paragraphs = regexGroups("<w:p[ >](.*?)</w:p>", in: xml)
        let lines = paragraphs.map { para -> String in
            regexGroups("<w:t[^>]*>(.*?)</w:t>", in: para).map { stripTags($0) }.joined()
        }.filter { !$0.isEmpty }
        if lines.isEmpty { throw FWError.msg("لم نجد نصًا في ملف الوورد") }
        return lines.joined(separator: "\n")
    }

    static func readExcel(_ url: URL) throws -> String {
        let data = try Data(contentsOf: url)
        guard let entries = try? ZipTools.entries(of: data) else {
            throw FWError.msg("هذا الملف ليس إكسل حديثًا، الصيغ القديمة غير مدعومة")
        }
        var shared: [String] = []
        if let sharedXML = readPart(data, name: "xl/sharedStrings.xml") {
            shared = regexGroups("<si>(.*?)</si>", in: sharedXML).map { item in
                regexGroups("<t[^>]*>(.*?)</t>", in: item).map { stripTags($0) }.joined()
            }
        }
        let sheetEntry = entries.first { $0.name.hasPrefix("xl/worksheets/sheet") && $0.name.hasSuffix(".xml") }
        guard let sheetEntry = sheetEntry,
              let sheetData = try? ZipTools.extractData(entry: sheetEntry, from: data),
              let xml = String(data: sheetData, encoding: .utf8) else {
            throw FWError.msg("لم نجد ورقة بيانات في ملف الإكسل")
        }
        var lines: [String] = []
        for row in regexGroups("<row[^>]*>(.*?)</row>", in: xml) {
            var cells: [String] = []
            for cell in regexGroups("<c [^>]*>(.*?)</c>|<c>(.*?)</c>", in: row, group: 0) {
                if cell.contains("t=\"s\"") {
                    if let v = regexGroups("<v>(.*?)</v>", in: cell).first, let idx = Int(v), idx < shared.count {
                        cells.append(shared[idx])
                    } else { cells.append("") }
                } else if cell.contains("inlineStr") {
                    cells.append(regexGroups("<t[^>]*>(.*?)</t>", in: cell).map { stripTags($0) }.joined())
                } else if let v = regexGroups("<v>(.*?)</v>", in: cell).first {
                    cells.append(v)
                } else {
                    cells.append("")
                }
            }
            let line = cells.joined(separator: "   ").trimmingCharacters(in: .whitespaces)
            if !line.isEmpty { lines.append(line) }
        }
        if lines.isEmpty { throw FWError.msg("لم نجد بيانات في ملف الإكسل") }
        return lines.joined(separator: "\n")
    }

    static func readPPT(_ url: URL) throws -> [String] {
        let data = try Data(contentsOf: url)
        guard let entries = try? ZipTools.entries(of: data) else {
            throw FWError.msg("هذا الملف ليس عرضًا تقديميًا حديثًا، الصيغ القديمة غير مدعومة")
        }
        let slides = entries
            .filter { $0.name.hasPrefix("ppt/slides/slide") && $0.name.hasSuffix(".xml") }
            .sorted { $0.name < $1.name }
        if slides.isEmpty { throw FWError.msg("لم نجد شرائح في العرض التقديمي") }
        return slides.map { entry in
            guard let slideData = try? ZipTools.extractData(entry: entry, from: data),
                  let xml = String(data: slideData, encoding: .utf8) else { return "" }
            let texts = regexGroups("<a:t>(.*?)</a:t>", in: xml).map { stripTags($0) }
            return texts.joined(separator: "\n")
        }
    }
}
