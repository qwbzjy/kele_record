import SwiftUI

enum AppTab: String, CaseIterable {
    case today, review, links, places, meds, settings

    var title: String {
        switch self {
        case .today: return "今日"
        case .review: return "回顾"
        case .links: return "资料库"
        case .places: return "游玩地"
        case .meds: return "药物"
        case .settings: return "我的"
        }
    }

    var icon: String {
        switch self {
        case .today: return "calendar"
        case .review: return "chart.bar.xaxis"
        case .links: return "bookmark"
        case .places: return "mappin.and.ellipse"
        case .meds: return "pills"
        case .settings: return "gearshape"
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var store: RecordStore
    @EnvironmentObject private var app: AppState
    @ObservedObject private var settings = SyncSettings.shared

    var body: some View {
        VStack(spacing: 0) {
            if !settings.config.isPrimary {
                HStack(spacing: 8) {
                    Image(systemName: "lock.fill")
                    Text("只读设备 · 仅可查看与从云端同步，录入请使用主设备")
                    Spacer(minLength: 0)
                }
                .font(.caption)
                .foregroundStyle(Theme.primary)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .background(Theme.primaryContainer)
            }
            tabs
        }
        .tint(Theme.primary)
        .task {
            store.onReadOnlyBlocked = {
                app.show("本机为只读设备，请在主设备上录入")
            }
            store.onChange = {
                SyncService.shared.onLocalChange()
            }
        }
        .overlay(alignment: .bottom) {
            if let message = app.message {
                Text(message)
                    .font(.footnote)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.regularMaterial, in: Capsule())
                    .shadow(color: .black.opacity(0.12), radius: 8, y: 3)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 72)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .allowsHitTesting(false)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: app.message)
    }

    private var tabs: some View {
        TabView(selection: $app.selectedTab) {
            TodayView()
                .tabItem { Label(AppTab.today.title, systemImage: AppTab.today.icon) }
                .tag(AppTab.today)

            ReviewView()
                .tabItem { Label(AppTab.review.title, systemImage: AppTab.review.icon) }
                .tag(AppTab.review)

            LinksView()
                .tabItem { Label(AppTab.links.title, systemImage: AppTab.links.icon) }
                .tag(AppTab.links)

            PlacesView()
                .tabItem { Label(AppTab.places.title, systemImage: AppTab.places.icon) }
                .tag(AppTab.places)

            MedsView()
                .tabItem { Label(AppTab.meds.title, systemImage: AppTab.meds.icon) }
                .tag(AppTab.meds)

            SettingsView()
                .tabItem { Label(AppTab.settings.title, systemImage: AppTab.settings.icon) }
                .tag(AppTab.settings)
        }
    }
}

#Preview {
    RootView()
        .environmentObject(RecordStore.shared)
        .environmentObject(AppState())
}
