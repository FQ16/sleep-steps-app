import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject var store: Store
    @State private var language = "ar"

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                BrandBannerView(height: 300)
                VStack(alignment: .leading, spacing: 10) {
                    Text("ENERGY")
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .foregroundStyle(EnergyPalette.text)
                        .shadow(color: .white.opacity(0.4), radius: 18)
                    Text(L.t("appTagline", language))
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(EnergyPalette.text)
                    Text("ENE")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(EnergyPalette.text)
                        .shadow(color: .white.opacity(0.35), radius: 14)
                        .padding(.top, 8)
                    Text(L.t("eneSubtitle", language))
                        .font(.headline)
                        .foregroundStyle(EnergyPalette.ice)
                    Text(L.t("eneIntro", language))
                        .font(.body)
                        .foregroundStyle(EnergyPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, -118)
                VStack(alignment: .leading, spacing: 14) {
                    Label(L.t("eneEmbedded", language), systemImage: "sparkles")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(EnergyPalette.text)
                        .fixedSize(horizontal: false, vertical: true)
                    Label(L.t("onboardingPrivacy", language), systemImage: "lock.shield.fill")
                        .font(.subheadline)
                        .foregroundStyle(EnergyPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .energyGlass(corner: 24, strong: true)

                VStack(alignment: .leading, spacing: 12) {
                    Text(L.t("language", language))
                        .font(.headline)
                        .foregroundStyle(EnergyPalette.text)
                    Picker(L.t("language", language), selection: $language) {
                        ForEach(L.languages, id: \.code) { item in
                            Text(item.name).tag(item.code)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(minHeight: 44)
                }
                .padding(18)
                .energyGlass(corner: 24)

                Button { finish() } label: {
                    Text(L.t("start", language)).frame(maxWidth: .infinity)
                }
                .buttonStyle(.energyPrimary)
                Button { finish() } label: {
                    Text(L.t("skip", language)).frame(maxWidth: .infinity)
                }
                .buttonStyle(.energySecondary)
            }
            .padding(.horizontal, 20)
            .padding(.top, 0)
            .padding(.bottom, 32)
        }
        .energyScreen()
        .environment(\.layoutDirection, language == "ar" ? .rightToLeft : .leftToRight)
        .onAppear { language = store.settings.language }
    }

    private func finish() {
        store.settings.language = language
        store.settings.appearance = "داكن"
        store.settings.onboardingDone = true
    }
}

struct PrivacyView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                BrandBannerView(height: 260)
                Text(L.t("privacy", store.settings.language))
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(EnergyPalette.text)
                    .shadow(color: .white.opacity(0.3), radius: 14)
                    .padding(.top, -96)
                Text(L.t("privacyBody", store.settings.language))
                    .font(.body)
                    .foregroundStyle(EnergyPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .energyGlass(corner: 24, strong: true)
                Label(L.t("eneEmbedded", store.settings.language), systemImage: "sparkles")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(EnergyPalette.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .energyGlass(corner: 24)
            }
            .padding(.horizontal, 20)
            .padding(.top, 0)
            .padding(.bottom, 32)
        }
        .energyScreen()
        .navigationTitle(L.t("privacy", store.settings.language))
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct AboutView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                BrandBannerView(height: 280)
                VStack(alignment: .leading, spacing: 8) {
                    Text("ENERGY")
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .foregroundStyle(EnergyPalette.text)
                        .shadow(color: .white.opacity(0.35), radius: 16)
                    Text(L.t("appTagline", store.settings.language))
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(EnergyPalette.text)
                    Text("ENE")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(EnergyPalette.text)
                        .shadow(color: .white.opacity(0.35), radius: 12)
                        .padding(.top, 8)
                    Text(L.t("eneSubtitle", store.settings.language))
                        .font(.headline)
                        .foregroundStyle(EnergyPalette.ice)
                    Text(L.t("eneEmbedded", store.settings.language))
                        .font(.subheadline)
                        .foregroundStyle(EnergyPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, -108)
                VStack(spacing: 0) {
                    HStack {
                        Text(L.t("totalTools", store.settings.language))
                        Spacer()
                        Text("\(ToolRegistry.all.count) \(L.t("toolsWord", store.settings.language))")
                            .fontWeight(.bold).monospacedDigit()
                    }
                    .frame(minHeight: 48)
                    Divider().overlay(EnergyPalette.strokeSoft)
                    HStack {
                        Text(L.t("version", store.settings.language))
                        Spacer()
                        Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "2.0.0")
                            .monospacedDigit()
                    }
                    .frame(minHeight: 48)
                }
                .foregroundStyle(EnergyPalette.text)
                .padding(.horizontal, 18)
                .energyGlass(corner: 24)
                NavigationLink { PrivacyView() } label: {
                    Text(L.t("privacy", store.settings.language))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.energySecondary)
                NavigationLink { CatalogView() } label: {
                    Text(L.t("catalog", store.settings.language))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.energySecondary)
            }
            .padding(.horizontal, 20)
            .padding(.top, 0)
            .padding(.bottom, 32)
        }
        .energyScreen()
        .navigationTitle(L.t("about", store.settings.language))
        .navigationBarTitleDisplayMode(.inline)
    }
}
