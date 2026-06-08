//
//  KairosApp.swift
//  Kairos
//
//  Created by Troy Mulder on 6/1/26.
//

import SwiftUI
import SwiftData

@main
struct KairosApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            Pomodoro.self, Goal.self
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            GoalsView()
        }
        .modelContainer(sharedModelContainer)
    }
}
