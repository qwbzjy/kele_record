import Foundation

@MainActor
final class AppState: ObservableObject {
    @Published var selectedTab: AppTab = .today
    @Published var selectedDate: String = DateUtils.today
    @Published private(set) var message: String?

    private var messageTask: Task<Void, Never>?

    init() {
        // 调试/截图用：launch argument -startTab review
        if let raw = UserDefaults.standard.string(forKey: "startTab"),
           let tab = AppTab(rawValue: raw) {
            selectedTab = tab
        }
    }

    func show(_ text: String) {
        message = text
        messageTask?.cancel()
        messageTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            guard !Task.isCancelled else { return }
            self?.message = nil
        }
    }
}
