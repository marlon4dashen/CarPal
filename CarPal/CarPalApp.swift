import UserNotifications
import SwiftData
import SwiftUI

@main
struct CarPalApp: App {
    init() { UNUserNotificationCenter.current().delegate = TripAlerts.shared }
    @AppStorage(AppTheme.key) private var theme = AppTheme.dark

    private var temporaryHistory: Bool {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        return args.contains("-useMockAdapter") && args.contains("-temporaryHistory")
        #else
        return false
        #endif
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(theme.scheme)
                .tint(CarPalColor.accent)
        }
        .modelContainer(for: [VehicleProfileEntity.self, ScanHistoryEntity.self, TripRecord.self, GarageReadings.self], inMemory: temporaryHistory)
    }
}
