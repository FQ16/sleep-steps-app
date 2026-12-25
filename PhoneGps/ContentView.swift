import CoreLocation
import SwiftUI

struct ContentView: View {
    @ObservedObject private var sender = LocationSender.shared
    @AppStorage("host") private var host = ""
    @AppStorage("pin") private var pin = ""
    @State private var scanning = false
    @State private var message = ""

    private var pairing: Pairing? {
        guard Pairing.isValidHost(host), Pairing.isValidPin(pin) else {
            return nil
        }
        return Pairing(host: host, port: 8767, pin: pin)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Text("سرعة من الجوال")
                    .font(.largeTitle.bold())
                Text("يرسل موقع جوالك وسرعتك لشاشة السيارة، ويكمل"
                     + " وانت قافل شاشة الجوال.")
                    .multilineTextAlignment(.center)
                    .foregroundColor(.secondary)

                VStack(spacing: 6) {
                    Text(sender.speedKmh.map { "\(Int($0.rounded()))" }
                         ?? "--")
                        .font(.system(size: 84, weight: .bold,
                                      design: .rounded))
                    Text("كم/س").foregroundColor(.secondary)
                    if let accuracy = sender.accuracyM {
                        Text("دقة الموقع ±\(Int(accuracy.rounded())) م")
                            .foregroundColor(.secondary)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color(.secondarySystemBackground))
                .cornerRadius(18)

                Text(sender.status)
                    .multilineTextAlignment(.center)
                    .foregroundColor(sender.running ? .green : .secondary)
                if !sender.bleStatus.isEmpty {
                    Text(sender.bleStatus)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                if let lastSent = sender.lastSent {
                    Text("آخر إرسال: "
                         + lastSent.formatted(date: .omitted,
                                              time: .standard))
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }


                VStack(alignment: .leading, spacing: 10) {
                    Toggle("تشغيل تلقائي بالسيارة",
                           isOn: Binding(
                            get: { sender.autoEnabled },
                            set: { sender.setAuto($0) }))
                        .font(.headline)
                    Text("الوضع الحالي: " + AutoMode.label(sender.mode))
                        .font(.footnote)
                        .foregroundColor(.secondary)
                    Text("برا السيارة يراقب الحركة بخفة بس، ما يرسل"
                         + " ولا يستهلك بطاريتك. إذا تحركت ووصلت"
                         + " لشبكة الشاشة يبدأ الإرسال من نفسه،"
                         + " وإذا وقفت أو بعدت عن الشاشة يوقف"
                         + " ويخفف الدقة.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(Color(.secondarySystemBackground))
                .cornerRadius(18)

                VStack(alignment: .leading, spacing: 10) {
                    Text("عنوان شاشة السيارة").font(.headline)
                    TextField("192.168.43.1", text: $host)
                        .keyboardType(.decimalPad)
                        .textFieldStyle(.roundedBorder)
                        .environment(\.layoutDirection, .leftToRight)
                    Text("الرقم السري (٦ أرقام)").font(.headline)
                    TextField("123456", text: $pin)
                        .keyboardType(.numberPad)
                        .textFieldStyle(.roundedBorder)
                        .environment(\.layoutDirection, .leftToRight)
                    Button {
                        scanning = true
                    } label: {
                        Label("مسح باركود الشاشة",
                              systemImage: "qrcode.viewfinder")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    Text("العنوان والرقم يظهران بشاشة السيارة:"
                         + " الإعدادات ← سرعة من الجوال.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(Color(.secondarySystemBackground))
                .cornerRadius(18)

                if sender.needsAlways {
                    VStack(spacing: 8) {
                        Text("لازم إذن موقع «دائمًا» عشان يكمل الإرسال"
                             + " وشاشة جوالك مطفأة.")
                            .multilineTextAlignment(.center)
                        Button("اطلب إذن الموقع دائمًا") {
                            sender.requestPermission()
                        }
                        .buttonStyle(.bordered)
                    }
                }
                if sender.authorization == .denied
                    || sender.authorization == .restricted {
                    Button("افتح إعدادات الجوال للسماح بالموقع") {
                        if let url = URL(
                            string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                    .buttonStyle(.bordered)
                }

                Button {
                    if sender.running || sender.autoEnabled {
                        sender.stop()
                    } else if let pairing = pairing {
                        message = ""
                        sender.start(pairing: pairing)
                    } else {
                        message = "امسح الباركود أو اكتب العنوان"
                            + " والرقم السري أول"
                    }
                } label: {
                    Text(sender.running || sender.autoEnabled ? "إيقاف كامل" : "ابدأ الإرسال")
                        .font(.title3.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .tint(sender.running || sender.autoEnabled ? .red : .green)

                if !message.isEmpty {
                    Text(message).foregroundColor(.red)
                        .multilineTextAlignment(.center)
                }

                Text("خطوات سريعة:\n"
                     + "١) وصّل الشاشة والجوال بنفس الشبكة أو نقطة"
                     + " اتصالك.\n"
                     + "٢) بالشاشة افتح الإعدادات ← سرعة من الجوال.\n"
                     + "٣) هنا امسح الباركود واضغط «ابدأ الإرسال»"
                     + " واسمح بالموقع دائمًا وبالشبكة المحلية.\n"
                     + "٤) طفّ شاشة جوالك — عداد الشاشة يكمل من جوالك.\n"
                     + "موقعك يروح لشاشة سيارتك بس، ما يطلع برا شبكتك.\n"
                     + "بصراحة: الآيفون ما يفتح التطبيق من نفسه إذا"
                     + " ركبت السيارة؛ التلقائي يعتمد على إذن الموقع"
                     + " «دائمًا» ومراقبة الحركة، فيبدأ مع مشيك.\n"
                     + "تبي ضمانًا إضافيًا؟ سوِّ أتمتة اختصارات:\n"
                     + "١) افتح تطبيق الاختصارات ← الأتمتة ← +\n"
                     + "٢) اختر «بلوتوث» واختر بلوتوث سيارتك و«متصل»\n"
                     + "٣) أضف إجراء «فتح التطبيق» واختر «سرعة من"
                     + " الجوال» وأطفِ «السؤال قبل التشغيل».")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding()
        }
        .sheet(isPresented: $scanning) {
            ScannerView { value in
                scanning = false
                if let parsed = Pairing.parse(value) {
                    host = parsed.host
                    pin = parsed.pin
                    message = ""
                } else {
                    message = "ذا الباركود مو باركود شاشة السيارة"
                }
            }
        }
    }
}
