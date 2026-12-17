import SwiftData
import SwiftUI

@main
struct WeightGlassApp: App {
    @State private var preferences = AppPreferences()

    private let sharedModelContainer: ModelContainer = {
        let schema = Schema([
            StoredBodyEntry.self,
            StoredGoalPlan.self,
            StoredCustomTag.self
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("无法初始化 SwiftData 容器: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environment(preferences)
        }
        .modelContainer(sharedModelContainer)
    }
}
