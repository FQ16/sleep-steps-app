import Foundation

/// كتالوج التوسعة: يولّد آلاف الأدوات الحقيقية برمجيًا من جداول وعائلات.
/// كل مدخل يحمل معلماته المهيأة في preset ويمررها إلى MegaEngine للتنفيذ الفعلي.
enum MegaCatalog {

    static func mk(_ id: String, _ title: String, _ titleEN: String, _ cat: ToolCategory,
                   _ icon: String, _ summary: String, _ summaryEN: String, _ input: InputKind,
                   family: String, familyEN: String, params: [ParamDef] = [],
                   preset: [String: String], tags: [String] = [], aiMode: String = "",
                   note: String = "") -> ToolDef {
        ToolDef(id: id, title: title, cat: cat, icon: icon, summary: summary, input: input,
                params: params, note: note, titleEN: titleEN, summaryEN: summaryEN,
                family: family, familyEN: familyEN, tags: tags, preset: preset, aiMode: aiMode)
    }

    static func num(_ key: String, _ label: String, _ labelEN: String, _ def: String) -> ParamDef {
        ParamDef(key: key, label: label, kind: .number, def: def, labelEN: labelEN)
    }
    static func txt(_ key: String, _ label: String, _ labelEN: String, _ def: String = "") -> ParamDef {
        ParamDef(key: key, label: label, kind: .text, def: def, labelEN: labelEN)
    }

    static var valueParams: [ParamDef] { [num("value", "القيمة", "Value", "1")] }
    static var textParams: [ParamDef] { [] }

    static let all: [ToolDef] =
        unitTools + currencyTools + baseTools + timezoneTools + calendarTools + colorTools
        + MegaCatalogText.all + MegaCatalogCalc.all + MegaCatalogAI.all
        + MegaCatalogFiles.all + MegaCatalogMedia.all

    // MARK: - محولات الوحدات: كل زوج داخل كل فئة

    struct UnitDef { let ar: String; let en: String; let factor: Double }
    struct UnitGroup { let ar: String; let en: String; let icon: String; let units: [UnitDef]; var special: String = "" }

    static func u(_ ar: String, _ en: String, _ f: Double) -> UnitDef { UnitDef(ar: ar, en: en, factor: f) }

    static let unitGroups: [UnitGroup] = [
        UnitGroup(ar: "الطول", en: "Length", icon: "ruler.fill", units: [
            u("نانومتر", "Nanometer", 1e-9), u("ميكرومتر", "Micrometer", 1e-6),
            u("مليمتر", "Millimeter", 0.001), u("سنتيمتر", "Centimeter", 0.01),
            u("ديسيمتر", "Decimeter", 0.1), u("متر", "Meter", 1), u("كيلومتر", "Kilometer", 1000),
            u("بوصة", "Inch", 0.0254), u("قدم", "Foot", 0.3048), u("ياردة", "Yard", 0.9144),
            u("ميل", "Mile", 1609.344), u("ميل بحري", "Nautical mile", 1852),
            u("وحدة فلكية", "Astronomical unit", 1.496e11), u("سنة ضوئية", "Light year", 9.461e15),
            u("فرسخ فلكي", "Parsec", 3.086e16), u("أنجستروم", "Angstrom", 1e-10),
        ]),
        UnitGroup(ar: "الكتلة", en: "Mass", icon: "scalemass.fill", units: [
            u("مليغرام", "Milligram", 1e-6), u("غرام", "Gram", 0.001), u("كيلوغرام", "Kilogram", 1),
            u("طن متري", "Metric ton", 1000), u("رطل", "Pound", 0.45359237), u("أوقية", "Ounce", 0.0283495231),
            u("أوقية تروي", "Troy ounce", 0.0311034768), u("قيراط", "Carat", 0.0002),
            u("حبة", "Grain", 0.00006479891), u("حجر", "Stone", 6.35029318),
            u("طن قصير", "Short ton", 907.18474), u("طن طويل", "Long ton", 1016.0469),
            u("قنطار", "Quintal", 100), u("وحدة كتل ذرية", "Atomic mass unit", 1.660539e-27),
        ]),
        UnitGroup(ar: "المساحة", en: "Area", icon: "square.dashed", units: [
            u("مليمتر مربع", "Square millimeter", 1e-6), u("سنتيمتر مربع", "Square centimeter", 1e-4),
            u("متر مربع", "Square meter", 1), u("كيلومتر مربع", "Square kilometer", 1e6),
            u("هكتار", "Hectare", 10000), u("آر", "Are", 100), u("فدان", "Feddan", 4200.83),
            u("دونم", "Dunum", 1000), u("فدان إنجليزي", "Acre", 4046.8564),
            u("قدم مربع", "Square foot", 0.09290304), u("بوصة مربعة", "Square inch", 0.00064516),
            u("ياردة مربعة", "Square yard", 0.83612736), u("ميل مربع", "Square mile", 2589988.11),
            u("بارن", "Barn", 1e-28),
        ]),
        UnitGroup(ar: "الحجم", en: "Volume", icon: "cube.fill", units: [
            u("مليلتر", "Milliliter", 0.001), u("سنتيلتر", "Centiliter", 0.01),
            u("ديسيلتر", "Deciliter", 0.1), u("لتر", "Liter", 1), u("متر مكعب", "Cubic meter", 1000),
            u("سنتيمتر مكعب", "Cubic centimeter", 0.001), u("غالون أمريكي", "US gallon", 3.785411784),
            u("غالون إمبراطوري", "Imperial gallon", 4.54609), u("كوارت", "Quart", 0.946352946),
            u("باينت", "Pint", 0.473176473), u("كوب", "Cup", 0.236588236),
            u("ملعقة كبيرة", "Tablespoon", 0.0147867648), u("ملعقة صغيرة", "Teaspoon", 0.00492892159),
            u("أوقية سائلة", "Fluid ounce", 0.0295735296), u("برميل نفط", "Oil barrel", 158.987294928),
            u("قدم مكعب", "Cubic foot", 28.316846592),
        ]),
        UnitGroup(ar: "السرعة", en: "Speed", icon: "gauge.with.dots.needle.67percent", units: [
            u("متر بالثانية", "Meter per second", 1), u("كيلومتر بالساعة", "Kilometer per hour", 0.277777778),
            u("ميل بالساعة", "Mile per hour", 0.44704), u("عقدة", "Knot", 0.514444444),
            u("قدم بالثانية", "Foot per second", 0.3048), u("سنتيمتر بالثانية", "Centimeter per second", 0.01),
            u("كيلومتر بالثانية", "Kilometer per second", 1000), u("ميل بالدقيقة", "Mile per minute", 26.8224),
            u("ياردة بالثانية", "Yard per second", 0.9144), u("سرعة الضوء", "Speed of light", 299792458),
        ]),
        UnitGroup(ar: "الزمن", en: "Time", icon: "clock.fill", units: [
            u("نانوثانية", "Nanosecond", 1e-9), u("ميكروثانية", "Microsecond", 1e-6),
            u("مليثانية", "Millisecond", 0.001), u("ثانية", "Second", 1), u("دقيقة", "Minute", 60),
            u("ساعة", "Hour", 3600), u("يوم", "Day", 86400), u("أسبوع", "Week", 604800),
            u("شهر متوسط", "Average month", 2629746), u("سنة", "Year", 31557600),
            u("عقد", "Decade", 315576000), u("قرن", "Century", 3155760000),
        ]),
        UnitGroup(ar: "الضغط", en: "Pressure", icon: "barometer", units: [
            u("باسكال", "Pascal", 1), u("كيلوباسكال", "Kilopascal", 1000),
            u("ميغاباسكال", "Megapascal", 1e6), u("بار", "Bar", 100000),
            u("مليبار", "Millibar", 100), u("ضغط جوي", "Atmosphere", 101325),
            u("رطل بالبوصة المربعة", "Pound per square inch", 6894.75729),
            u("مليمتر زئبق", "Millimeter of mercury", 133.322387), u("تور", "Torr", 133.322368),
            u("بوصة زئبق", "Inch of mercury", 3386.389),
        ]),
        UnitGroup(ar: "الطاقة", en: "Energy", icon: "bolt.fill", units: [
            u("جول", "Joule", 1), u("كيلوجول", "Kilojoule", 1000), u("ميغاجول", "Megajoule", 1e6),
            u("سعرة", "Calorie", 4.184), u("سعرة كبيرة", "Kilocalorie", 4184),
            u("واط ساعة", "Watt hour", 3600), u("كيلوواط ساعة", "Kilowatt hour", 3.6e6),
            u("إلكترون فولت", "Electron volt", 1.602176634e-19), u("وحدة حرارية بريطانية", "British thermal unit", 1055.05585),
            u("قدم رطل", "Foot pound", 1.35581795), u("إرغ", "Erg", 1e-7), u("ثيرم", "Therm", 1.05506e8),
        ]),
        UnitGroup(ar: "القدرة", en: "Power", icon: "powerplug.fill", units: [
            u("واط", "Watt", 1), u("كيلوواط", "Kilowatt", 1000), u("ميغاواط", "Megawatt", 1e6),
            u("غيغاواط", "Gigawatt", 1e9), u("حصان ميكانيكي", "Mechanical horsepower", 745.699872),
            u("حصان متري", "Metric horsepower", 735.49875),
            u("وحدة حرارية بالساعة", "BTU per hour", 0.29307107), u("سعرة بالثانية", "Calorie per second", 4.184),
            u("طن تبريد", "Ton of refrigeration", 3516.85284),
        ]),
        UnitGroup(ar: "القوة", en: "Force", icon: "arrow.up.and.down.and.arrow.left.and.right", units: [
            u("نيوتن", "Newton", 1), u("كيلونيوتن", "Kilonewton", 1000), u("داين", "Dyne", 1e-5),
            u("كيلوغرام قوة", "Kilogram force", 9.80665), u("رطل قوة", "Pound force", 4.44822162),
            u("باوندال", "Poundal", 0.138254954), u("طن قوة", "Tonne force", 9806.65),
            u("كيب", "Kip", 4448.22162),
        ]),
        UnitGroup(ar: "الزاوية", en: "Angle", icon: "angle", units: [
            u("درجة", "Degree", 1), u("راديان", "Radian", 57.2957795131),
            u("غراديان", "Gradian", 0.9), u("دقيقة قوسية", "Arc minute", 1.0 / 60),
            u("ثانية قوسية", "Arc second", 1.0 / 3600), u("دورة كاملة", "Turn", 360),
            u("ملي راديان", "Milliradian", 0.0572957795),
        ]),
        UnitGroup(ar: "الحرارة", en: "Temperature", icon: "thermometer.medium", units: [
            u("درجة مئوية", "Celsius", 1), u("درجة فهرنهايت", "Fahrenheit", 1),
            u("كلفن", "Kelvin", 1), u("رانكين", "Rankine", 1),
        ], special: "temp"),
        UnitGroup(ar: "البيانات", en: "Data", icon: "externaldrive.fill", units: [
            u("بت", "Bit", 0.125), u("بايت", "Byte", 1), u("كيلوبايت", "Kilobyte", 1000),
            u("ميغابايت", "Megabyte", 1e6), u("غيغابايت", "Gigabyte", 1e9),
            u("تيرابايت", "Terabyte", 1e12), u("بيتابايت", "Petabyte", 1e15),
            u("كيبي بايت", "Kibibyte", 1024), u("ميبي بايت", "Mebibyte", 1048576),
            u("غيبي بايت", "Gibibyte", 1073741824),
        ]),
        UnitGroup(ar: "التردد", en: "Frequency", icon: "waveform.path", units: [
            u("هرتز", "Hertz", 1), u("كيلوهرتز", "Kilohertz", 1000), u("ميغاهرتز", "Megahertz", 1e6),
            u("غيغاهرتز", "Gigahertz", 1e9), u("تيراهرتز", "Terahertz", 1e12),
            u("دورة بالدقيقة", "Revolution per minute", 1.0 / 60),
            u("دورة بالساعة", "Cycle per hour", 1.0 / 3600), u("راديان بالثانية", "Radian per second", 0.159154943),
        ]),
        UnitGroup(ar: "الكثافة", en: "Density", icon: "square.3.layers.3d", units: [
            u("كيلوغرام بالمتر المكعب", "Kilogram per cubic meter", 1),
            u("غرام بالسنتيمتر المكعب", "Gram per cubic centimeter", 1000),
            u("غرام باللتر", "Gram per liter", 1), u("كيلوغرام باللتر", "Kilogram per liter", 1000),
            u("رطل بالقدم المكعب", "Pound per cubic foot", 16.0184634),
            u("رطل بالغالون", "Pound per gallon", 119.826427), u("طن بالمتر المكعب", "Tonne per cubic meter", 1000),
        ]),
        UnitGroup(ar: "العزم", en: "Torque", icon: "arrow.triangle.2.circlepath", units: [
            u("نيوتن متر", "Newton meter", 1), u("كيلونيوتن متر", "Kilonewton meter", 1000),
            u("رطل قدم", "Pound foot", 1.35581795), u("رطل بوصة", "Pound inch", 0.112984829),
            u("كيلوغرام متر", "Kilogram meter", 9.80665), u("داين سنتيمتر", "Dyne centimeter", 1e-7),
            u("أوقية بوصة", "Ounce inch", 0.00706155181),
        ]),
        UnitGroup(ar: "الإضاءة", en: "Illuminance", icon: "lightbulb.fill", units: [
            u("لوكس", "Lux", 1), u("شمعة قدم", "Foot candle", 10.7639104),
            u("فوت", "Phot", 10000), u("نوكس", "Nox", 0.001), u("كيلولوكس", "Kilolux", 1000),
        ]),
        UnitGroup(ar: "التدفق", en: "Flow", icon: "drop.fill", units: [
            u("لتر بالثانية", "Liter per second", 1), u("لتر بالدقيقة", "Liter per minute", 1.0 / 60),
            u("متر مكعب بالثانية", "Cubic meter per second", 1000),
            u("متر مكعب بالساعة", "Cubic meter per hour", 1000.0 / 3600),
            u("غالون بالدقيقة", "Gallon per minute", 0.0630901964),
            u("قدم مكعب بالثانية", "Cubic foot per second", 28.3168466),
            u("ميللتر بالثانية", "Milliliter per second", 0.001),
            u("برميل باليوم", "Barrel per day", 0.00184013072), u("لتر بالساعة", "Liter per hour", 1.0 / 3600),
        ]),
        UnitGroup(ar: "التسارع", en: "Acceleration", icon: "speedometer", units: [
            u("متر بالثانية المربعة", "Meter per second squared", 1),
            u("قدم بالثانية المربعة", "Foot per second squared", 0.3048),
            u("جاذبية أرضية", "Standard gravity", 9.80665), u("غال", "Gal", 0.01),
            u("كيلومتر بالساعة بالثانية", "Kilometer per hour per second", 0.277777778),
            u("ميل بالساعة بالثانية", "Mile per hour per second", 0.44704),
            u("سنتيمتر بالثانية المربعة", "Centimeter per second squared", 0.01),
        ]),
        UnitGroup(ar: "معدل البيانات", en: "Data rate", icon: "antenna.radiowaves.left.and.right", units: [
            u("بت بالثانية", "Bit per second", 1), u("كيلوبت بالثانية", "Kilobit per second", 1000),
            u("ميغابت بالثانية", "Megabit per second", 1e6), u("غيغابت بالثانية", "Gigabit per second", 1e9),
            u("بايت بالثانية", "Byte per second", 8), u("كيلوبايت بالثانية", "Kilobyte per second", 8000),
            u("ميغابايت بالثانية", "Megabyte per second", 8e6), u("غيغابايت بالثانية", "Gigabyte per second", 8e9),
        ]),
        UnitGroup(ar: "الشحنة الكهربائية", en: "Electric charge", icon: "bolt.circle.fill", units: [
            u("كولوم", "Coulomb", 1), u("ملي أمبير ساعة", "Milliampere hour", 3.6),
            u("أمبير ساعة", "Ampere hour", 3600), u("فاراداي", "Faraday", 96485.3321),
            u("شحنة إلكترون", "Elementary charge", 1.602176634e-19), u("كيلوكولوم", "Kilocoulomb", 1000),
        ]),
        UnitGroup(ar: "الجهد الكهربائي", en: "Voltage", icon: "bolt.horizontal.fill", units: [
            u("ميكروفولت", "Microvolt", 1e-6), u("مليفولت", "Millivolt", 0.001),
            u("فولت", "Volt", 1), u("كيلوفولت", "Kilovolt", 1000), u("ميغافولت", "Megavolt", 1e6),
            u("ستاتفولت", "Statvolt", 299.792458), u("أبفولت", "Abvolt", 1e-8),
        ]),
        UnitGroup(ar: "التيار الكهربائي", en: "Current", icon: "waveform", units: [
            u("ميكروأمبير", "Microampere", 1e-6), u("مليأمبير", "Milliampere", 0.001),
            u("أمبير", "Ampere", 1), u("كيلوأمبير", "Kiloampere", 1000),
            u("ميغاأمبير", "Megaampere", 1e6), u("ستاتأمبير", "Statampere", 3.335641e-10),
            u("أبأمبير", "Abampere", 10),
        ]),
        UnitGroup(ar: "المقاومة الكهربائية", en: "Resistance", icon: "minus.circle.fill", units: [
            u("ملي أوم", "Milliohm", 0.001), u("أوم", "Ohm", 1), u("كيلوأوم", "Kiloohm", 1000),
            u("ميغاأوم", "Megaohm", 1e6), u("غيغاأوم", "Gigaohm", 1e9),
            u("ستاتأوم", "Statohm", 8.987552e11), u("أبأوم", "Abohm", 1e-9),
        ]),
        UnitGroup(ar: "السعة الكهربائية", en: "Capacitance", icon: "battery.100", units: [
            u("بيكوفاراد", "Picofarad", 1e-12), u("نانوفاراد", "Nanofarad", 1e-9),
            u("ميكروفاراد", "Microfarad", 1e-6), u("مليفاراد", "Millifarad", 0.001),
            u("فاراد", "Farad", 1), u("كيلوفاراد", "Kilofarad", 1000),
        ]),
    ]

    static var unitTools: [ToolDef] {
        var out: [ToolDef] = []
        for (gi, group) in unitGroups.enumerated() {
            for (i, from) in group.units.enumerated() {
                for (j, to) in group.units.enumerated() where i != j {
                    out.append(mk("mega.unit.\(gi).\(i).\(j)",
                                  "تحويل \(from.ar) إلى \(to.ar)",
                                  "Convert \(from.en) to \(to.en)",
                                  .calc, group.icon,
                                  "حوّل قيمة من \(from.ar) إلى \(to.ar) ضمن \(group.ar)",
                                  "Convert a value from \(from.en) to \(to.en)",
                                  .none, family: "محولات الوحدات", familyEN: "Unit converters",
                                  params: valueParams,
                                  preset: ["kind": "unit", "group": String(gi),
                                           "from": String(i), "to": String(j)],
                                  tags: [group.ar, group.en, from.ar, to.ar, from.en, to.en]))
                }
            }
        }
        return out
    }

    // MARK: - العملات بسعر يدخله المستخدم: كل زوج

    static let currencies: [(ar: String, en: String, code: String)] = [
        ("ريال سعودي", "Saudi Riyal", "SAR"), ("درهم إماراتي", "UAE Dirham", "AED"),
        ("دينار كويتي", "Kuwaiti Dinar", "KWD"), ("ريال قطري", "Qatari Riyal", "QAR"),
        ("دينار بحريني", "Bahraini Dinar", "BHD"), ("ريال عماني", "Omani Rial", "OMR"),
        ("دينار أردني", "Jordanian Dinar", "JOD"), ("جنيه مصري", "Egyptian Pound", "EGP"),
        ("درهم مغربي", "Moroccan Dirham", "MAD"), ("دينار تونسي", "Tunisian Dinar", "TND"),
        ("دينار جزائري", "Algerian Dinar", "DZD"), ("ليرة تركية", "Turkish Lira", "TRY"),
        ("دولار أمريكي", "US Dollar", "USD"), ("يورو", "Euro", "EUR"),
        ("جنيه إسترليني", "British Pound", "GBP"), ("فرنك سويسري", "Swiss Franc", "CHF"),
        ("ين ياباني", "Japanese Yen", "JPY"), ("يوان صيني", "Chinese Yuan", "CNY"),
        ("روبية هندية", "Indian Rupee", "INR"), ("روبية باكستانية", "Pakistani Rupee", "PKR"),
        ("تاكا بنغلاديشي", "Bangladeshi Taka", "BDT"), ("بيزو فلبيني", "Philippine Peso", "PHP"),
        ("روبية إندونيسية", "Indonesian Rupiah", "IDR"), ("رينغيت ماليزي", "Malaysian Ringgit", "MYR"),
        ("دولار سنغافوري", "Singapore Dollar", "SGD"), ("دولار أسترالي", "Australian Dollar", "AUD"),
        ("دولار كندي", "Canadian Dollar", "CAD"), ("روبل روسي", "Russian Ruble", "RUB"),
        ("وون كوري", "South Korean Won", "KRW"), ("بات تايلاندي", "Thai Baht", "THB"),
        ("دونغ فيتنامي", "Vietnamese Dong", "VND"), ("راند جنوب أفريقي", "South African Rand", "ZAR"),
    ]

    static var currencyTools: [ToolDef] {
        var out: [ToolDef] = []
        let params = [num("value", "المبلغ", "Amount", "100"),
                      num("rate", "سعر الصرف (أدخله بنفسك)", "Exchange rate (enter it yourself)", "")]
        for (i, from) in currencies.enumerated() {
            for (j, to) in currencies.enumerated() where i != j {
                out.append(mk("mega.currency.\(i).\(j)",
                              "تحويل \(from.ar) إلى \(to.ar)",
                              "Convert \(from.en) to \(to.en)",
                              .calc, "banknote.fill",
                              "احسب المبلغ بسعر صرف تدخله بنفسك، دون أي سعر جاهز",
                              "Convert using an exchange rate you enter yourself",
                              .none, family: "محولات العملات", familyEN: "Currency converters",
                              params: params,
                              preset: ["kind": "currency", "from": String(i), "to": String(j)],
                              tags: [from.ar, to.ar, from.en, to.en, from.code, to.code],
                              note: "لا نعرض سعرًا جاهزًا حتى لا يكون قديمًا، أدخل سعر اليوم بنفسك."))
            }
        }
        return out
    }

    // MARK: - أنظمة العد: كل زوج أساس من ٢ إلى ٣٦

    static var baseTools: [ToolDef] {
        var out: [ToolDef] = []
        for from in 2...36 {
            for to in 2...36 where from != to {
                out.append(mk("mega.base.\(from).\(to)",
                              "تحويل من الأساس \(from) إلى الأساس \(to)",
                              "Convert base \(from) to base \(to)",
                              .calc, "number.square.fill",
                              "حوّل عددًا صحيحًا من الأساس \(from) إلى الأساس \(to)",
                              "Convert an integer from base \(from) to base \(to)",
                              .text, family: "أنظمة العد", familyEN: "Number bases",
                              preset: ["kind": "base", "from": String(from), "to": String(to)],
                              tags: ["أساس", "base", String(from), String(to)]))
            }
        }
        return out
    }

    // MARK: - المناطق الزمنية: كل زوج

    static let timeZones: [(ar: String, en: String, id: String)] = [
        ("الرياض", "Riyadh", "Asia/Riyadh"), ("دبي", "Dubai", "Asia/Dubai"),
        ("القاهرة", "Cairo", "Africa/Cairo"), ("إسطنبول", "Istanbul", "Europe/Istanbul"),
        ("لندن", "London", "Europe/London"), ("باريس", "Paris", "Europe/Paris"),
        ("برلين", "Berlin", "Europe/Berlin"), ("موسكو", "Moscow", "Europe/Moscow"),
        ("نيويورك", "New York", "America/New_York"), ("شيكاغو", "Chicago", "America/Chicago"),
        ("دنفر", "Denver", "America/Denver"), ("لوس أنجلوس", "Los Angeles", "America/Los_Angeles"),
        ("تورونتو", "Toronto", "America/Toronto"), ("ساو باولو", "Sao Paulo", "America/Sao_Paulo"),
        ("طوكيو", "Tokyo", "Asia/Tokyo"), ("سيول", "Seoul", "Asia/Seoul"),
        ("بكين", "Beijing", "Asia/Shanghai"), ("هونغ كونغ", "Hong Kong", "Asia/Hong_Kong"),
        ("سنغافورة", "Singapore", "Asia/Singapore"), ("كوالالمبور", "Kuala Lumpur", "Asia/Kuala_Lumpur"),
        ("جاكرتا", "Jakarta", "Asia/Jakarta"), ("دلهي", "Delhi", "Asia/Kolkata"),
        ("كراتشي", "Karachi", "Asia/Karachi"), ("دكا", "Dhaka", "Asia/Dhaka"),
        ("سيدني", "Sydney", "Australia/Sydney"), ("بيرث", "Perth", "Australia/Perth"),
        ("أوكلاند", "Auckland", "Pacific/Auckland"), ("التوقيت العالمي", "UTC", "UTC"),
    ]

    static var timezoneTools: [ToolDef] {
        var out: [ToolDef] = []
        let params = [txt("datetime", "التاريخ والوقت", "Date and time", "2026-01-15 12:00")]
        for (i, from) in timeZones.enumerated() {
            for (j, to) in timeZones.enumerated() where i != j {
                out.append(mk("mega.tz.\(i).\(j)",
                              "وقت \(from.ar) إلى وقت \(to.ar)",
                              "\(from.en) time to \(to.en) time",
                              .calc, "globe.europe.africa.fill",
                              "حوّل تاريخًا ووقتًا من توقيت \(from.ar) إلى توقيت \(to.ar)",
                              "Convert a date and time from \(from.en) to \(to.en)",
                              .none, family: "المناطق الزمنية", familyEN: "Time zones",
                              params: params,
                              preset: ["kind": "timezone", "from": String(i), "to": String(j)],
                              tags: [from.ar, to.ar, from.en, to.en]))
            }
        }
        return out
    }

    // MARK: - التقاويم: كل زوج

    static let calendars: [(ar: String, en: String, id: String)] = [
        ("الميلادي", "Gregorian", "gregorian"), ("الهجري", "Islamic", "islamic"),
        ("أم القرى", "Umm al-Qura", "islamicUmmAlQura"), ("الهجري المدني", "Islamic civil", "islamicCivil"),
        ("البوذي", "Buddhist", "buddhist"), ("الياباني", "Japanese", "japanese"),
        ("الفارسي", "Persian", "persian"), ("العبري", "Hebrew", "hebrew"),
        ("الصيني", "Chinese", "chinese"), ("الهندي", "Indian", "indian"),
    ]

    static var calendarTools: [ToolDef] {
        var out: [ToolDef] = []
        let params = [txt("date", "التاريخ", "Date", "2026-01-15")]
        for (i, from) in calendars.enumerated() {
            for (j, to) in calendars.enumerated() where i != j {
                out.append(mk("mega.cal.\(i).\(j)",
                              "تحويل من التقويم \(from.ar) إلى \(to.ar)",
                              "Convert \(from.en) calendar to \(to.en)",
                              .calc, "calendar",
                              "حوّل تاريخًا من التقويم \(from.ar) إلى التقويم \(to.ar)",
                              "Convert a date from the \(from.en) calendar to \(to.en)",
                              .none, family: "التقاويم", familyEN: "Calendars",
                              params: params,
                              preset: ["kind": "calendar", "from": String(i), "to": String(j)],
                              tags: [from.ar, to.ar, from.en, to.en]))
            }
        }
        return out
    }

    // MARK: - الألوان

    static let colorFormats: [(ar: String, en: String, code: String)] = [
        ("رمز سداسي", "Hex", "hex"), ("أحمر أخضر أزرق", "RGB", "rgb"),
        ("صبغة تشبع إضاءة", "HSL", "hsl"), ("صبغة تشبع سطوع", "HSV", "hsv"),
        ("سماوي أرجواني أصفر أسود", "CMYK", "cmyk"), ("مختبر لوني", "Lab", "lab"),
        ("ثلاثي محاور", "XYZ", "xyz"), ("سطوع ولونان", "YIQ", "yiq"),
        ("أحمر أخضر أزرق مع شفافية", "RGBA", "rgba"),
    ]

    static var colorTools: [ToolDef] {
        var out: [ToolDef] = []
        let params = [txt("color", "قيمة اللون", "Color value", "#0E7A6E")]
        for (i, from) in colorFormats.enumerated() {
            for (j, to) in colorFormats.enumerated() where i != j {
                out.append(mk("mega.color.\(i).\(j)",
                              "لون من \(from.ar) إلى \(to.ar)",
                              "Color from \(from.en) to \(to.en)",
                              .quick, "paintpalette.fill",
                              "حوّل لونًا من صيغة \(from.ar) إلى صيغة \(to.ar)",
                              "Convert a color from \(from.en) to \(to.en)",
                              .none, family: "تحويل الألوان", familyEN: "Color conversion",
                              params: params,
                              preset: ["kind": "colorConvert", "from": from.code, "to": to.code],
                              tags: [from.ar, to.ar, from.en, to.en]))
            }
        }
        let harmonies: [(ar: String, en: String, code: String)] = [
            ("المكمل", "Complementary", "complementary"), ("المثلث", "Triadic", "triadic"),
            ("المربع", "Square", "square"), ("المستطيل", "Tetradic", "tetradic"),
            ("المتجاور", "Analogous", "analogous"), ("المنقسم المكمل", "Split complementary", "split"),
            ("أحادي اللون", "Monochromatic", "mono"), ("درجات فاتحة", "Tints", "tints"),
            ("درجات غامقة", "Shades", "shades"), ("درجات باهتة", "Tones", "tones"),
        ]
        for (i, h) in harmonies.enumerated() {
            for steps in [3, 4, 5, 6, 8, 10] {
                out.append(mk("mega.palette.\(i).\(steps)",
                              "لوحة \(h.ar) بعدد \(steps) ألوان",
                              "\(h.en) palette with \(steps) colors",
                              .quick, "swatchpalette.fill",
                              "ولّد لوحة ألوان \(h.ar) من لونك الأساسي",
                              "Generate a \(h.en) palette from your base color",
                              .none, family: "لوحات الألوان", familyEN: "Color palettes",
                              params: params,
                              preset: ["kind": "colorPalette", "mode": h.code, "steps": String(steps)],
                              tags: [h.ar, h.en]))
            }
        }
        let backgrounds: [(ar: String, en: String, hex: String)] = [
            ("الأبيض", "white", "#FFFFFF"), ("الأسود", "black", "#000000"),
            ("الرمادي الفاتح", "light gray", "#F3F4F6"), ("الرمادي الغامق", "dark gray", "#1F2937"),
            ("الأزرق الغامق", "dark blue", "#1E3A8A"), ("الأخضر الغامق", "dark green", "#064E3B"),
            ("الأحمر الغامق", "dark red", "#7F1D1D"), ("الأصفر الفاتح", "light yellow", "#FEF9C3"),
        ]
        for (i, bg) in backgrounds.enumerated() {
            out.append(mk("mega.contrast.\(i)",
                          "تباين لونك على \(bg.ar)",
                          "Contrast of your color on \(bg.en)",
                          .quick, "circle.lefthalf.filled",
                          "احسب نسبة التباين وصلاحية اللون للنصوص",
                          "Compute the contrast ratio and text suitability",
                          .none, family: "تباين الألوان", familyEN: "Color contrast",
                          params: params,
                          preset: ["kind": "colorContrast", "bg": bg.hex],
                          tags: [bg.ar, bg.en]))
        }
        return out
    }
}
