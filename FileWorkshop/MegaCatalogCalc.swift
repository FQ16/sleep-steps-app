import Foundation

/// عائلات الحاسبات: هندسة ومثلثات ونسب ومال وصحة وإحصاء ونظرية أعداد وتواريخ
enum MegaCatalogCalc {
    typealias M = MegaCatalog

    static let all: [ToolDef] = geometry + trig + percentFinance + health + statsNumbers + dateOps + misc

    static func calc(_ id: String, _ ar: String, _ en: String, _ summary: String, _ summaryEN: String,
                     family: String, familyEN: String, mode: String,
                     params: [ParamDef], extra: [String: String] = [:], icon: String = "function") -> ToolDef {
        var preset = ["kind": "calc", "mode": mode]
        for (k, v) in extra { preset[k] = v }
        return M.mk(id, ar, en, .calc, icon, summary, summaryEN, .none,
                    family: family, familyEN: familyEN, params: params, preset: preset)
    }

    static func p(_ key: String, _ ar: String, _ en: String, _ def: String = "1") -> ParamDef {
        M.num(key, ar, en, def)
    }

    // MARK: الهندسة

    static var geometry: [ToolDef] {
        var out: [ToolDef] = []
        let shapes2d: [(ar: String, en: String, code: String, inputs: [(String, String, String)])] = [
            ("المربع", "Square", "square", [("a", "طول الضلع", "Side length")]),
            ("المستطيل", "Rectangle", "rectangle", [("a", "الطول", "Length"), ("b", "العرض", "Width")]),
            ("الدائرة", "Circle", "circle", [("a", "نصف القطر", "Radius")]),
            ("المثلث", "Triangle", "triangle", [("a", "القاعدة", "Base"), ("b", "الارتفاع", "Height"), ("c", "الضلع الثاني", "Second side"), ("d", "الضلع الثالث", "Third side")]),
            ("متوازي الأضلاع", "Parallelogram", "parallelogram", [("a", "القاعدة", "Base"), ("b", "الارتفاع", "Height"), ("c", "الضلع المائل", "Slant side")]),
            ("شبه المنحرف", "Trapezoid", "trapezoid", [("a", "القاعدة الأولى", "First base"), ("b", "القاعدة الثانية", "Second base"), ("c", "الارتفاع", "Height")]),
            ("المعين", "Rhombus", "rhombus", [("a", "القطر الأول", "First diagonal"), ("b", "القطر الثاني", "Second diagonal")]),
            ("القطع الناقص", "Ellipse", "ellipse", [("a", "نصف المحور الأكبر", "Semi major axis"), ("b", "نصف المحور الأصغر", "Semi minor axis")]),
            ("المخمس المنتظم", "Regular pentagon", "pentagon", [("a", "طول الضلع", "Side length")]),
            ("المسدس المنتظم", "Regular hexagon", "hexagon", [("a", "طول الضلع", "Side length")]),
            ("المثمن المنتظم", "Regular octagon", "octagon", [("a", "طول الضلع", "Side length")]),
            ("القطاع الدائري", "Circular sector", "sector", [("a", "نصف القطر", "Radius"), ("b", "الزاوية بالدرجات", "Angle in degrees")]),
            ("الحلقة الدائرية", "Annulus", "annulus", [("a", "نصف القطر الخارجي", "Outer radius"), ("b", "نصف القطر الداخلي", "Inner radius")]),
            ("المضلع المنتظم", "Regular polygon", "polygon", [("a", "عدد الأضلاع", "Number of sides"), ("b", "طول الضلع", "Side length")]),
        ]
        for (i, shape) in shapes2d.enumerated() {
            let params = shape.inputs.map { p($0.0, $0.1, $0.2, $0.0 == "a" && shape.code == "polygon" ? "6" : "5") }
            for measure in ["area", "perimeter"] {
                let ar = measure == "area" ? "مساحة \(shape.ar)" : "محيط \(shape.ar)"
                let en = measure == "area" ? "Area of \(shape.en)" : "Perimeter of \(shape.en)"
                out.append(calc("mega.geo2.\(i).\(measure)", ar, en,
                                "احسب \(ar) من القياسات المدخلة", "Compute the \(en.lowercased())",
                                family: "الهندسة المستوية", familyEN: "Plane geometry",
                                mode: "geo2", params: params,
                                extra: ["shape": shape.code, "measure": measure], icon: "triangle.fill"))
            }
        }
        let shapes3d: [(ar: String, en: String, code: String, inputs: [(String, String, String)])] = [
            ("المكعب", "Cube", "cube", [("a", "طول الحرف", "Edge length")]),
            ("متوازي المستطيلات", "Cuboid", "cuboid", [("a", "الطول", "Length"), ("b", "العرض", "Width"), ("c", "الارتفاع", "Height")]),
            ("الكرة", "Sphere", "sphere", [("a", "نصف القطر", "Radius")]),
            ("الأسطوانة", "Cylinder", "cylinder", [("a", "نصف القطر", "Radius"), ("b", "الارتفاع", "Height")]),
            ("المخروط", "Cone", "cone", [("a", "نصف القطر", "Radius"), ("b", "الارتفاع", "Height")]),
            ("الهرم المربع", "Square pyramid", "pyramid", [("a", "ضلع القاعدة", "Base side"), ("b", "الارتفاع", "Height")]),
            ("المنشور المثلث", "Triangular prism", "prism", [("a", "قاعدة المثلث", "Triangle base"), ("b", "ارتفاع المثلث", "Triangle height"), ("c", "طول المنشور", "Prism length")]),
            ("نصف الكرة", "Hemisphere", "hemisphere", [("a", "نصف القطر", "Radius")]),
            ("الطارة", "Torus", "torus", [("a", "نصف قطر الأنبوب", "Tube radius"), ("b", "نصف قطر المركز", "Center radius")]),
            ("المخروط الناقص", "Frustum", "frustum", [("a", "نصف القطر الكبير", "Large radius"), ("b", "نصف القطر الصغير", "Small radius"), ("c", "الارتفاع", "Height")]),
        ]
        for (i, shape) in shapes3d.enumerated() {
            let params = shape.inputs.map { p($0.0, $0.1, $0.2, "5") }
            for measure in ["volume", "surface"] {
                let ar = measure == "volume" ? "حجم \(shape.ar)" : "مساحة سطح \(shape.ar)"
                let en = measure == "volume" ? "Volume of \(shape.en)" : "Surface area of \(shape.en)"
                out.append(calc("mega.geo3.\(i).\(measure)", ar, en,
                                "احسب \(ar) من القياسات المدخلة", "Compute the \(en.lowercased())",
                                family: "الهندسة الفراغية", familyEN: "Solid geometry",
                                mode: "geo3", params: params,
                                extra: ["shape": shape.code, "measure": measure], icon: "cube.fill"))
            }
        }
        // فيثاغورس والمسافات
        let pyth: [(ar: String, en: String, code: String)] = [
            ("الوتر من الضلعين", "Hypotenuse from legs", "hyp"), ("ضلع من الوتر والضلع الآخر", "Leg from hypotenuse", "leg"),
            ("المسافة بين نقطتين", "Distance between points", "dist2"),
            ("المسافة بين نقطتين فراغيتين", "Distance between 3D points", "dist3"),
            ("نقطة المنتصف", "Midpoint", "midpoint"), ("ميل الخط", "Line slope", "slope"),
            ("معادلة الخط من نقطتين", "Line equation from two points", "lineEq"),
        ]
        for (i, item) in pyth.enumerated() {
            let params = [p("a", "القيمة الأولى", "First value", "3"), p("b", "القيمة الثانية", "Second value", "4"),
                          p("c", "القيمة الثالثة", "Third value", "0"), p("d", "القيمة الرابعة", "Fourth value", "0")]
            out.append(calc("mega.pyth.\(i)", item.ar, item.en,
                            "احسب \(item.ar) من القيم بالترتيب الموضح في النتيجة",
                            "Compute \(item.en.lowercased())",
                            family: "الهندسة المستوية", familyEN: "Plane geometry",
                            mode: "pyth", params: params, extra: ["op": item.code], icon: "ruler.fill"))
        }
        return out
    }

    // MARK: المثلثات واللوغاريتمات

    static var trig: [ToolDef] {
        var out: [ToolDef] = []
        let funcs: [(ar: String, en: String, code: String)] = [
            ("الجيب", "Sine", "sin"), ("جيب التمام", "Cosine", "cos"), ("الظل", "Tangent", "tan"),
            ("ظل التمام", "Cotangent", "cot"), ("القاطع", "Secant", "sec"), ("قاطع التمام", "Cosecant", "csc"),
            ("معكوس الجيب", "Arcsine", "asin"), ("معكوس جيب التمام", "Arccosine", "acos"),
            ("معكوس الظل", "Arctangent", "atan"), ("الجيب الزائدي", "Hyperbolic sine", "sinh"),
            ("جيب التمام الزائدي", "Hyperbolic cosine", "cosh"), ("الظل الزائدي", "Hyperbolic tangent", "tanh"),
        ]
        for (i, f) in funcs.enumerated() {
            for unit in ["deg", "rad"] {
                let ar = unit == "deg" ? "\(f.ar) بالدرجات" : "\(f.ar) بالراديان"
                let en = unit == "deg" ? "\(f.en) in degrees" : "\(f.en) in radians"
                out.append(calc("mega.trig.\(i).\(unit)", ar, en,
                                "احسب \(ar) لقيمة تدخلها", "Compute \(en.lowercased())",
                                family: "الدوال المثلثية", familyEN: "Trigonometry",
                                mode: "trig", params: [p("a", "القيمة", "Value", unit == "deg" ? "30" : "0.5")],
                                extra: ["fn": f.code, "unit": unit], icon: "waveform.path.ecg"))
            }
        }
        let logs: [(ar: String, en: String, code: String)] = [
            ("اللوغاريتم العشري", "Common logarithm", "log10"), ("اللوغاريتم الطبيعي", "Natural logarithm", "ln"),
            ("اللوغاريتم الثنائي", "Binary logarithm", "log2"), ("الأس الطبيعي", "Exponential", "exp"),
            ("الجذر التربيعي", "Square root", "sqrt"), ("الجذر التكعيبي", "Cube root", "cbrt"),
            ("المقلوب", "Reciprocal", "inv"), ("القيمة المطلقة", "Absolute value", "abs"),
            ("المضروب", "Factorial", "fact"), ("التقريب لأقرب صحيح", "Round to nearest", "round"),
            ("الأرضية", "Floor", "floor"), ("السقف", "Ceiling", "ceil"),
        ]
        for (i, f) in logs.enumerated() {
            out.append(calc("mega.mathfn.\(i)", f.ar, f.en,
                            "احسب \(f.ar) لقيمة تدخلها", "Compute \(f.en.lowercased())",
                            family: "الدوال الرياضية", familyEN: "Math functions",
                            mode: "mathfn", params: [p("a", "القيمة", "Value", "10")],
                            extra: ["fn": f.code], icon: "function"))
        }
        for base in [2, 3, 5, 7, 10, 16, 60, 100] {
            out.append(calc("mega.logbase.\(base)", "لوغاريتم بأساس \(base)", "Logarithm base \(base)",
                            "احسب لوغاريتم قيمة بأساس \(base)", "Compute a logarithm with base \(base)",
                            family: "الدوال الرياضية", familyEN: "Math functions",
                            mode: "logbase", params: [p("a", "القيمة", "Value", "100")],
                            extra: ["base": String(base)], icon: "function"))
        }
        for power in [2, 3, 4, 5, 10, -1, -2] {
            out.append(calc("mega.power.\(power)", "رفع لقوة \(power)", "Raise to power \(power)",
                            "ارفع قيمة للقوة \(power)", "Raise a value to the power \(power)",
                            family: "الدوال الرياضية", familyEN: "Math functions",
                            mode: "power", params: [p("a", "الأساس", "Base", "2")],
                            extra: ["power": String(power)], icon: "function"))
        }
        for root in [2, 3, 4, 5, 10] {
            out.append(calc("mega.root.\(root)", "الجذر بدرجة \(root)", "Root of degree \(root)",
                            "احسب جذر قيمة بدرجة \(root)", "Compute the root of degree \(root)",
                            family: "الدوال الرياضية", familyEN: "Math functions",
                            mode: "root", params: [p("a", "القيمة", "Value", "32")],
                            extra: ["root": String(root)], icon: "function"))
        }
        return out
    }

    // MARK: النسب والمال

    static var percentFinance: [ToolDef] {
        var out: [ToolDef] = []
        let percentOps: [(ar: String, en: String, code: String)] = [
            ("نسبة من عدد", "Percent of a number", "of"), ("كم النسبة بين عددين", "What percent", "what"),
            ("زيادة بنسبة", "Increase by percent", "increase"), ("نقصان بنسبة", "Decrease by percent", "decrease"),
            ("نسبة التغير", "Percent change", "change"), ("الفرق النسبي", "Percent difference", "diff"),
            ("الأصل قبل الزيادة", "Original before increase", "beforeIncrease"),
            ("الأصل قبل الخصم", "Original before discount", "beforeDiscount"),
            ("نسبة الخصم من السعرين", "Discount percent from prices", "discountPct"),
            ("هامش الربح", "Profit margin", "margin"),
        ]
        for (i, op) in percentOps.enumerated() {
            out.append(calc("mega.percent.\(i)", op.ar, op.en,
                            "احسب \(op.ar) من قيمتين", "Compute \(op.en.lowercased()) from two values",
                            family: "النسب المئوية", familyEN: "Percentages",
                            mode: "percent",
                            params: [p("a", "القيمة الأولى", "First value", "100"),
                                     p("b", "القيمة الثانية أو النسبة", "Second value or percent", "20")],
                            extra: ["op": op.code], icon: "percent"))
        }
        for tip in [5, 10, 12, 15, 18, 20, 25] {
            for people in [1, 2, 3, 4, 5, 6, 8, 10] {
                out.append(calc("mega.tip.\(tip).\(people)",
                                "إكرامية \(tip) بالمئة على \(people) أشخاص",
                                "Tip \(tip) percent split by \(people) people",
                                "احسب الإكرامية والمجموع ونصيب كل شخص",
                                "Compute tip, total and share per person",
                                family: "المال اليومي", familyEN: "Everyday money",
                                mode: "tip", params: [p("a", "قيمة الفاتورة", "Bill amount", "200")],
                                extra: ["tip": String(tip), "people": String(people)], icon: "banknote.fill"))
            }
        }
        for discount in [5, 10, 15, 20, 25, 30, 40, 50, 60, 70, 75, 90] {
            out.append(calc("mega.discount.\(discount)",
                            "خصم \(discount) بالمئة", "Discount \(discount) percent",
                            "احسب السعر بعد خصم \(discount) بالمئة ومقدار التوفير",
                            "Compute the price after a \(discount) percent discount",
                            family: "المال اليومي", familyEN: "Everyday money",
                            mode: "discount", params: [p("a", "السعر قبل الخصم", "Price before discount", "500")],
                            extra: ["discount": String(discount)], icon: "tag.fill"))
        }
        for tax in [5, 10, 15, 20, 25] {
            out.append(calc("mega.taxadd.\(tax)", "إضافة ضريبة \(tax) بالمئة", "Add \(tax) percent tax",
                            "احسب السعر شاملًا ضريبة \(tax) بالمئة", "Compute the price including \(tax) percent tax",
                            family: "المال اليومي", familyEN: "Everyday money",
                            mode: "taxAdd", params: [p("a", "السعر قبل الضريبة", "Price before tax", "100")],
                            extra: ["tax": String(tax)], icon: "receipt.fill"))
            out.append(calc("mega.taxremove.\(tax)", "استخراج ضريبة \(tax) بالمئة", "Extract \(tax) percent tax",
                            "افصل الضريبة عن سعر شامل بنسبة \(tax) بالمئة",
                            "Split the tax out of a price including \(tax) percent",
                            family: "المال اليومي", familyEN: "Everyday money",
                            mode: "taxRemove", params: [p("a", "السعر شامل الضريبة", "Price including tax", "115")],
                            extra: ["tax": String(tax)], icon: "receipt.fill"))
        }
        for years in [1, 2, 3, 5, 7, 10, 15, 20, 25, 30] {
            out.append(calc("mega.loan.\(years)", "قسط قرض لعدد \(years) سنوات", "Loan payment over \(years) years",
                            "احسب القسط الشهري وإجمالي الفائدة", "Compute monthly payment and total interest",
                            family: "القروض والاستثمار", familyEN: "Loans and investing",
                            mode: "loan",
                            params: [p("a", "مبلغ القرض", "Loan amount", "100000"),
                                     p("b", "الفائدة السنوية بالمئة", "Annual interest percent", "5")],
                            extra: ["years": String(years)], icon: "building.columns.fill"))
            out.append(calc("mega.savings.\(years)", "ادخار شهري لعدد \(years) سنوات",
                            "Monthly savings over \(years) years",
                            "احسب ما تجمعه بادخار شهري وعائد سنوي", "Compute savings growth with annual return",
                            family: "القروض والاستثمار", familyEN: "Loans and investing",
                            mode: "savings",
                            params: [p("a", "الادخار الشهري", "Monthly saving", "1000"),
                                     p("b", "العائد السنوي بالمئة", "Annual return percent", "6")],
                            extra: ["years": String(years)], icon: "chart.line.uptrend.xyaxis"))
        }
        let compounds: [(ar: String, en: String, n: Int)] = [
            ("سنويًا", "annually", 1), ("نصف سنوي", "semiannually", 2), ("ربع سنوي", "quarterly", 4),
            ("شهريًا", "monthly", 12), ("أسبوعيًا", "weekly", 52), ("يوميًا", "daily", 365),
        ]
        for (i, c) in compounds.enumerated() {
            for years in [1, 5, 10, 20, 30] {
                out.append(calc("mega.compound.\(i).\(years)",
                                "فائدة مركبة \(c.ar) لعدد \(years) سنوات",
                                "Compound interest \(c.en) for \(years) years",
                                "احسب نمو مبلغ بفائدة مركبة \(c.ar)",
                                "Compute compound growth \(c.en)",
                                family: "القروض والاستثمار", familyEN: "Loans and investing",
                                mode: "compound",
                                params: [p("a", "المبلغ الأصلي", "Principal", "10000"),
                                         p("b", "الفائدة السنوية بالمئة", "Annual rate percent", "6")],
                                extra: ["freq": String(c.n), "years": String(years)],
                                icon: "chart.line.uptrend.xyaxis"))
            }
        }
        let grades: [(ar: String, en: String, code: String)] = [
            ("نسبة الدرجة", "Grade percentage", "gradePct"), ("المعدل التراكمي من خمسة", "GPA out of five", "gpa5"),
            ("المعدل التراكمي من أربعة", "GPA out of four", "gpa4"),
            ("الدرجة اللازمة للنجاح", "Score needed to pass", "needed"),
            ("متوسط درجات قائمة", "Average of a grade list", "gradeAvg"),
        ]
        for (i, g) in grades.enumerated() {
            out.append(calc("mega.grade.\(i)", g.ar, g.en,
                            "احسب \(g.ar) من القيم المدخلة", "Compute \(g.en.lowercased())",
                            family: "الدراسة والدرجات", familyEN: "Study and grades",
                            mode: "grade",
                            params: [p("a", "الدرجة أو المجموع", "Score or total", "85"),
                                     p("b", "الدرجة الكاملة أو الهدف", "Full mark or target", "100"),
                                     M.txt("list", "قائمة درجات مفصولة بفواصل عند الحاجة", "Grade list separated by commas")],
                            extra: ["op": g.code], icon: "graduationcap.fill"))
        }
        return out
    }

    // MARK: الصحة

    static var health: [ToolDef] {
        var out: [ToolDef] = []
        out.append(calc("mega.bmi", "مؤشر كتلة الجسم", "Body mass index",
                        "احسب مؤشر كتلة جسمك وفئته", "Compute your body mass index and category",
                        family: "الصحة واللياقة", familyEN: "Health and fitness", mode: "bmi",
                        params: [p("a", "الوزن بالكيلوغرام", "Weight in kilograms", "70"),
                                 p("b", "الطول بالسنتيمتر", "Height in centimeters", "170")],
                        icon: "figure.stand"))
        let sexes: [(ar: String, en: String, code: String)] = [("للرجال", "for men", "m"), ("للنساء", "for women", "f")]
        for (i, sex) in sexes.enumerated() {
            out.append(calc("mega.bmr.\(i)", "معدل الأيض الأساسي \(sex.ar)", "Basal metabolic rate \(sex.en)",
                            "احسب سعرات الراحة اليومية", "Compute resting daily calories",
                            family: "الصحة واللياقة", familyEN: "Health and fitness", mode: "bmr",
                            params: [p("a", "الوزن بالكيلوغرام", "Weight in kilograms", "70"),
                                     p("b", "الطول بالسنتيمتر", "Height in centimeters", "170"),
                                     p("c", "العمر بالسنوات", "Age in years", "30")],
                            extra: ["sex": sex.code], icon: "flame.fill"))
            let activities: [(ar: String, en: String, factor: Double)] = [
                ("خامل", "sedentary", 1.2), ("نشاط خفيف", "light activity", 1.375),
                ("نشاط متوسط", "moderate activity", 1.55), ("نشاط عال", "high activity", 1.725),
                ("رياضي محترف", "athlete", 1.9),
            ]
            for (j, act) in activities.enumerated() {
                out.append(calc("mega.tdee.\(i).\(j)",
                                "سعرات يومية \(sex.ar) مع \(act.ar)",
                                "Daily calories \(sex.en) with \(act.en)",
                                "احسب احتياجك اليومي الكلي من السعرات",
                                "Compute total daily energy expenditure",
                                family: "الصحة واللياقة", familyEN: "Health and fitness", mode: "tdee",
                                params: [p("a", "الوزن بالكيلوغرام", "Weight in kilograms", "70"),
                                         p("b", "الطول بالسنتيمتر", "Height in centimeters", "170"),
                                         p("c", "العمر بالسنوات", "Age in years", "30")],
                                extra: ["sex": sex.code, "factor": String(act.factor)], icon: "flame.fill"))
            }
            out.append(calc("mega.idealweight.\(i)", "الوزن المثالي التقريبي \(sex.ar)",
                            "Approximate ideal weight \(sex.en)",
                            "احسب نطاق وزن صحي تقريبي لطولك", "Compute an approximate healthy weight range",
                            family: "الصحة واللياقة", familyEN: "Health and fitness", mode: "idealWeight",
                            params: [p("a", "الطول بالسنتيمتر", "Height in centimeters", "170")],
                            extra: ["sex": sex.code], icon: "scalemass.fill"))
            out.append(calc("mega.bodyfat.\(i)", "نسبة الدهون التقريبية \(sex.ar)",
                            "Approximate body fat \(sex.en)",
                            "قدّر نسبة الدهون من مؤشر الكتلة والعمر", "Estimate body fat from BMI and age",
                            family: "الصحة واللياقة", familyEN: "Health and fitness", mode: "bodyFat",
                            params: [p("a", "الوزن بالكيلوغرام", "Weight in kilograms", "70"),
                                     p("b", "الطول بالسنتيمتر", "Height in centimeters", "170"),
                                     p("c", "العمر بالسنوات", "Age in years", "30")],
                            extra: ["sex": sex.code], icon: "figure.stand"))
        }
        for zone in 1...5 {
            out.append(calc("mega.hrzone.\(zone)", "منطقة نبض القلب \(zone)", "Heart rate zone \(zone)",
                            "احسب نطاق النبض لمنطقة التدريب \(zone)", "Compute the pulse range for zone \(zone)",
                            family: "الصحة واللياقة", familyEN: "Health and fitness", mode: "hrZone",
                            params: [p("a", "العمر بالسنوات", "Age in years", "30")],
                            extra: ["zone": String(zone)], icon: "heart.fill"))
        }
        for pace in [4, 5, 6, 7, 8, 10] {
            out.append(calc("mega.pace.\(pace)", "زمن سباق بسرعة \(pace) دقائق للكيلومتر",
                            "Race time at \(pace) minutes per kilometer",
                            "احسب زمن قطع مسافة بهذه السرعة", "Compute finish time at this pace",
                            family: "الصحة واللياقة", familyEN: "Health and fitness", mode: "pace",
                            params: [p("a", "المسافة بالكيلومتر", "Distance in kilometers", "10")],
                            extra: ["pace": String(pace)], icon: "figure.run"))
        }
        out.append(calc("mega.water", "احتياج الماء اليومي", "Daily water need",
                        "احسب كمية ماء تقريبية لوزنك ونشاطك", "Compute approximate water for your weight",
                        family: "الصحة واللياقة", familyEN: "Health and fitness", mode: "water",
                        params: [p("a", "الوزن بالكيلوغرام", "Weight in kilograms", "70"),
                                 p("b", "دقائق الرياضة", "Exercise minutes", "30")],
                        icon: "drop.fill"))
        out.append(calc("mega.sleepcycles", "دورات النوم", "Sleep cycles",
                        "احسب أوقات استيقاظ مناسبة من وقت نومك", "Compute good wake times from bedtime",
                        family: "الصحة واللياقة", familyEN: "Health and fitness", mode: "sleep",
                        params: [M.txt("time", "وقت النوم", "Bedtime", "23:00")],
                        icon: "moon.zzz.fill"))
        return out
    }

    // MARK: الإحصاء ونظرية الأعداد

    static var statsNumbers: [ToolDef] {
        var out: [ToolDef] = []
        let stats: [(ar: String, en: String, code: String)] = [
            ("المتوسط الحسابي", "Mean", "mean"), ("الوسيط", "Median", "median"),
            ("المنوال", "Mode", "mode"), ("المدى", "Range", "range"),
            ("الانحراف المعياري", "Standard deviation", "std"), ("التباين", "Variance", "variance"),
            ("الربيع الأول", "First quartile", "q1"), ("الربيع الثالث", "Third quartile", "q3"),
            ("المجموع", "Sum", "sum"), ("الجداء", "Product", "product"),
            ("أكبر قيمة", "Maximum", "max"), ("أصغر قيمة", "Minimum", "min"),
            ("المتوسط الهندسي", "Geometric mean", "geomean"), ("المتوسط التوافقي", "Harmonic mean", "harmean"),
            ("معامل الاختلاف", "Coefficient of variation", "cv"), ("الخطأ المعياري", "Standard error", "se"),
        ]
        for (i, s) in stats.enumerated() {
            out.append(calc("mega.stat.\(i)", s.ar, s.en,
                            "احسب \(s.ar) لقائمة أرقام", "Compute the \(s.en.lowercased()) of a number list",
                            family: "الإحصاء", familyEN: "Statistics", mode: "stat",
                            params: [M.txt("list", "الأرقام مفصولة بفواصل أو مسافات", "Numbers separated by commas or spaces",
                                           "4, 8, 15, 16, 23, 42")],
                            extra: ["op": s.code], icon: "chart.bar.fill"))
        }
        for pct in [10, 25, 50, 75, 90, 95, 99] {
            out.append(calc("mega.percentile.\(pct)", "المئوي \(pct)", "Percentile \(pct)",
                            "احسب قيمة المئوي \(pct) لقائمة أرقام", "Compute percentile \(pct) of a list",
                            family: "الإحصاء", familyEN: "Statistics", mode: "percentile",
                            params: [M.txt("list", "الأرقام مفصولة بفواصل أو مسافات", "Numbers separated by commas or spaces",
                                           "4, 8, 15, 16, 23, 42")],
                            extra: ["pct": String(pct)], icon: "chart.bar.fill"))
        }
        let numbers: [(ar: String, en: String, code: String)] = [
            ("فحص عدد أولي", "Prime check", "isPrime"), ("العوامل الأولية", "Prime factorization", "factorize"),
            ("كل قواسم العدد", "All divisors", "divisors"), ("عدد القواسم", "Divisor count", "divisorCount"),
            ("مجموع القواسم", "Divisor sum", "divisorSum"), ("هل العدد كامل", "Perfect number check", "perfect"),
            ("العدد الأولي التالي", "Next prime", "nextPrime"), ("أعداد أولية حتى حد", "Primes up to a limit", "primesUpTo"),
            ("فيبوناتشي", "Fibonacci number", "fib"), ("متتالية فيبوناتشي", "Fibonacci sequence", "fibSeq"),
            ("أرقام رومانية من عدد", "Number to Roman numerals", "toRoman"),
            ("عدد من أرقام رومانية", "Roman numerals to number", "fromRoman"),
            ("تبسيط كسر", "Simplify fraction", "simplifyFraction"),
            ("كسر إلى عشري", "Fraction to decimal", "fractionDecimal"),
            ("عشري إلى كسر", "Decimal to fraction", "decimalFraction"),
            ("القاسم المشترك الأكبر", "Greatest common divisor", "gcd"),
            ("المضاعف المشترك الأصغر", "Least common multiple", "lcm"),
            ("التباديل", "Permutations", "perm"), ("التوافيق", "Combinations", "comb"),
            ("حل معادلة تربيعية", "Solve quadratic equation", "quadratic"),
            ("حل معادلة خطية", "Solve linear equation", "linear"),
            ("نسبة ذهبية تقسيم", "Golden ratio split", "golden"),
            ("عدد بالحروف العربية", "Number in Arabic words", "wordsAr"),
            ("عدد بالحروف الإنجليزية", "Number in English words", "wordsEn"),
        ]
        for (i, n) in numbers.enumerated() {
            out.append(calc("mega.number.\(i)", n.ar, n.en,
                            "نفّذ \(n.ar) على قيم تدخلها", "Run \(n.en.lowercased()) on your values",
                            family: "نظرية الأعداد", familyEN: "Number theory", mode: "number",
                            params: [M.txt("list", "القيم مفصولة بفواصل", "Values separated by commas", "12, 18"),
                                     M.txt("text", "نص عند الحاجة", "Text when needed", "")],
                            extra: ["op": n.code], icon: "number.circle.fill"))
        }
        return out
    }

    // MARK: التواريخ

    static var dateOps: [ToolDef] {
        var out: [ToolDef] = []
        let units: [(ar: String, en: String, code: String)] = [
            ("أيام", "days", "day"), ("أسابيع", "weeks", "week"), ("أشهر", "months", "month"),
            ("سنوات", "years", "year"), ("ساعات", "hours", "hour"), ("دقائق", "minutes", "minute"),
        ]
        for (i, unit) in units.enumerated() {
            for amount in [1, 3, 7, 10, 30, 90, 100, 365] where unit.code == "day" || amount <= 30 {
                out.append(calc("mega.dateadd.\(i).\(amount)",
                                "إضافة \(amount) \(unit.ar) إلى تاريخ",
                                "Add \(amount) \(unit.en) to a date",
                                "احسب التاريخ بعد إضافة \(amount) \(unit.ar)",
                                "Compute the date after adding \(amount) \(unit.en)",
                                family: "حاسبات التواريخ", familyEN: "Date calculators", mode: "dateAdd",
                                params: [M.txt("date", "التاريخ", "Date", "2026-01-15")],
                                extra: ["unit": unit.code, "amount": String(amount)], icon: "calendar.badge.plus"))
                out.append(calc("mega.datesub.\(i).\(amount)",
                                "طرح \(amount) \(unit.ar) من تاريخ",
                                "Subtract \(amount) \(unit.en) from a date",
                                "احسب التاريخ قبل \(amount) \(unit.ar)",
                                "Compute the date \(amount) \(unit.en) earlier",
                                family: "حاسبات التواريخ", familyEN: "Date calculators", mode: "dateAdd",
                                params: [M.txt("date", "التاريخ", "Date", "2026-01-15")],
                                extra: ["unit": unit.code, "amount": String(-amount)], icon: "calendar.badge.minus"))
            }
        }
        let ops: [(ar: String, en: String, code: String)] = [
            ("يوم الأسبوع لتاريخ", "Weekday of a date", "weekday"),
            ("رقم الأسبوع في السنة", "Week number of year", "weekNumber"),
            ("يوم السنة", "Day of year", "dayOfYear"), ("أيام باقية في السنة", "Days left in year", "daysLeftYear"),
            ("أيام الشهر", "Days in month", "daysInMonth"), ("هل السنة كبيسة", "Leap year check", "leap"),
            ("العمر عند تاريخ", "Age on a date", "ageOn"), ("العد التنازلي لتاريخ", "Countdown to a date", "countdown"),
            ("أيام عمل بين تاريخين", "Business days between dates", "businessDays"),
            ("نهاية الأسبوع التالية", "Next weekend", "nextWeekend"),
            ("أول الشهر وآخره", "Month start and end", "monthBounds"),
            ("تنسيقات التاريخ كلها", "All date formats", "formats"),
        ]
        for (i, op) in ops.enumerated() {
            out.append(calc("mega.dateop.\(i)", op.ar, op.en,
                            "احسب \(op.ar) لتاريخ تدخله", "Compute \(op.en.lowercased())",
                            family: "حاسبات التواريخ", familyEN: "Date calculators", mode: "dateOp",
                            params: [M.txt("date", "التاريخ", "Date", "2026-01-15"),
                                     M.txt("date2", "تاريخ ثان عند الحاجة", "Second date when needed", "2026-12-31")],
                            extra: ["op": op.code], icon: "calendar"))
        }
        let formats: [(ar: String, en: String, code: String)] = [
            ("طويل عربي", "long Arabic", "arLong"), ("قصير عربي", "short Arabic", "arShort"),
            ("طويل إنجليزي", "long English", "enLong"), ("قصير إنجليزي", "short English", "enShort"),
            ("عالمي مرتب", "ISO order", "iso"), ("هجري طويل", "long Hijri", "hijriLong"),
            ("أم القرى", "Umm al-Qura", "ummAlQura"), ("يوم وشهر فقط", "day and month only", "dayMonth"),
            ("شهر وسنة فقط", "month and year only", "monthYear"), ("مع الوقت", "with time", "withTime"),
        ]
        for (i, f) in formats.enumerated() {
            out.append(calc("mega.datefmt.\(i)", "تنسيق تاريخ \(f.ar)", "Date format \(f.en)",
                            "اعرض تاريخك بتنسيق \(f.ar)", "Show your date in \(f.en) format",
                            family: "حاسبات التواريخ", familyEN: "Date calculators", mode: "dateFormat",
                            params: [M.txt("date", "التاريخ", "Date", "2026-01-15")],
                            extra: ["format": f.code], icon: "calendar"))
        }
        return out
    }

    // MARK: متنوعات عملية

    static var misc: [ToolDef] {
        var out: [ToolDef] = []
        let items: [(ar: String, en: String, code: String, params: [(String, String, String, String)])] = [
            ("تكلفة الوقود لرحلة", "Trip fuel cost", "fuel",
             [("a", "المسافة بالكيلومتر", "Distance in kilometers", "300"),
              ("b", "الاستهلاك لتر لكل مئة كيلومتر", "Liters per 100 kilometers", "8"),
              ("c", "سعر اللتر", "Price per liter", "2.3")]),
            ("استهلاك الوقود", "Fuel consumption", "fuelUse",
             [("a", "المسافة بالكيلومتر", "Distance in kilometers", "500"),
              ("b", "اللترات المستهلكة", "Liters used", "40")]),
            ("تكلفة الكهرباء", "Electricity cost", "electricity",
             [("a", "القدرة بالواط", "Power in watts", "1500"),
              ("b", "ساعات التشغيل يوميًا", "Hours per day", "8"),
              ("c", "سعر الكيلوواط ساعة", "Price per kilowatt hour", "0.18")]),
            ("قانون أوم للجهد", "Ohm law voltage", "ohmV",
             [("a", "التيار بالأمبير", "Current in amperes", "2"), ("b", "المقاومة بالأوم", "Resistance in ohms", "12")]),
            ("قانون أوم للتيار", "Ohm law current", "ohmI",
             [("a", "الجهد بالفولت", "Voltage in volts", "12"), ("b", "المقاومة بالأوم", "Resistance in ohms", "6")]),
            ("قانون أوم للمقاومة", "Ohm law resistance", "ohmR",
             [("a", "الجهد بالفولت", "Voltage in volts", "12"), ("b", "التيار بالأمبير", "Current in amperes", "2")]),
            ("القدرة الكهربائية", "Electric power", "powerE",
             [("a", "الجهد بالفولت", "Voltage in volts", "220"), ("b", "التيار بالأمبير", "Current in amperes", "5")]),
            ("مقاومة على التوالي", "Series resistance", "seriesR",
             [("a", "المقاومة الأولى", "First resistance", "10"), ("b", "المقاومة الثانية", "Second resistance", "20")]),
            ("مقاومة على التوازي", "Parallel resistance", "parallelR",
             [("a", "المقاومة الأولى", "First resistance", "10"), ("b", "المقاومة الثانية", "Second resistance", "20")]),
            ("ساعات العمل والأجر", "Work hours and pay", "workPay",
             [("a", "ساعات العمل", "Work hours", "40"), ("b", "أجر الساعة", "Hourly wage", "50")]),
            ("تقسيم فاتورة بالتساوي", "Split a bill evenly", "splitBill",
             [("a", "قيمة الفاتورة", "Bill amount", "300"), ("b", "عدد الأشخاص", "Number of people", "4")]),
            ("نسبة الخلط", "Mixing ratio", "mixRatio",
             [("a", "الجزء الأول", "First part", "1"), ("b", "الجزء الثاني", "Second part", "4"),
              ("c", "المجموع المطلوب", "Desired total", "1000")]),
            ("تدرج وصفة طبخ", "Scale a recipe", "recipeScale",
             [("a", "الكمية الأصلية", "Original amount", "200"),
              ("b", "عدد الأشخاص الأصلي", "Original servings", "4"),
              ("c", "عدد الأشخاص الجديد", "New servings", "6")]),
            ("حرارة فرن بين المقياسين", "Oven temperature conversion", "oven",
             [("a", "الحرارة بالمئوية", "Celsius temperature", "180")]),
            ("مقاس شاشة من القطر", "Screen size from diagonal", "screen",
             [("a", "القطر بالبوصة", "Diagonal in inches", "27"),
              ("b", "نسبة العرض", "Width ratio", "16"), ("c", "نسبة الارتفاع", "Height ratio", "9")]),
            ("كثافة البكسل", "Pixel density", "ppi",
             [("a", "العرض بالبكسل", "Width in pixels", "1920"), ("b", "الارتفاع بالبكسل", "Height in pixels", "1080"),
              ("c", "القطر بالبوصة", "Diagonal in inches", "24")]),
            ("حجم ملف مقطع تقريبي", "Approximate video file size", "videoSize",
             [("a", "معدل البت بالميغابت", "Bitrate in megabits", "8"),
              ("b", "المدة بالدقائق", "Duration in minutes", "10")]),
            ("زمن تحميل ملف", "File download time", "downloadTime",
             [("a", "حجم الملف بالميغابايت", "File size in megabytes", "500"),
              ("b", "سرعة الاتصال بالميغابت", "Connection speed in megabits", "50")]),
            ("مساحة طلاء جدار", "Wall paint area", "paint",
             [("a", "طول الجدار بالمتر", "Wall length in meters", "4"),
              ("b", "ارتفاع الجدار بالمتر", "Wall height in meters", "3"),
              ("c", "تغطية اللتر بالمتر المربع", "Coverage per liter", "10")]),
            ("بلاط أرضية", "Floor tiles", "tiles",
             [("a", "طول الغرفة بالمتر", "Room length in meters", "4"),
              ("b", "عرض الغرفة بالمتر", "Room width in meters", "3"),
              ("c", "ضلع البلاطة بالسنتيمتر", "Tile side in centimeters", "60")]),
        ]
        for (i, item) in items.enumerated() {
            out.append(calc("mega.misc.\(i)", item.ar, item.en,
                            "احسب \(item.ar) من القيم المدخلة", "Compute \(item.en.lowercased())",
                            family: "حاسبات عملية", familyEN: "Practical calculators", mode: "misc",
                            params: item.params.map { p($0.0, $0.1, $0.2, $0.3) },
                            extra: ["op": item.code], icon: "wrench.and.screwdriver.fill"))
        }
        return out
    }
}
