//
//  UserProfileView.swift
//  Kairos
//
//  The user's profile, shown in the detail column when the head-and-shoulders button
//  in the Goals list's bottom bar is on. Tabs: Personal, Performance, Professional,
//  Health, Money.
//

import SwiftUI
import SwiftData

struct UserProfileView: View {
    @Bindable var userProfile: UserProfile
    @Environment(\.modelContext) private var modelContext

    @State private var selectedTab: Tab = .personal
    @State private var isEditing = false
    @FocusState private var focusedField: Field?

    enum Field { case name, location }

    enum Tab: String, CaseIterable, Identifiable {
        case personal = "Personal"
        case performance = "Performance"
        case professional = "Professional"
        case health = "Health"
        case money = "Money"
        var id: Self { self }
    }

    // Factory: the only way a UserProfileView gets its profile, which keeps the
    // profile a singleton (see UserProfile.getInstance).
    static func make(in context: ModelContext) -> UserProfileView {
        UserProfileView(userProfile: UserProfile.getInstance(in: context))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Name, with the edit/done toggle
            HStack {
                Text(userProfile.name.isEmpty ? "Your Profile" : userProfile.name)
                    .font(.title.bold())
                    .foregroundStyle(.white)

                Spacer()

                Button {
                    isEditing ? finishEditing() : startEditing()
                } label: {
                    Image(systemName: isEditing ? "checkmark" : "pencil")
                        .font(.title3)
                        .foregroundStyle(isEditing ? .purple : .secondary)
                }
                .buttonStyle(.plain)
            }

            Picker("Section", selection: $selectedTab) {
                ForEach(Tab.allCases) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .frame(maxWidth: 500)

            switch selectedTab {
            case .personal:
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("About")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                        field("Name", text: $userProfile.name, focus: .name)
                        field("Location", text: $userProfile.location, focus: .location)
                    }
                    .frame(maxWidth: 400, alignment: .leading)

                    PhotoReelView(userProfile: userProfile)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            case .performance:
                UserPerformanceView()
            case .professional, .health, .money:
                Text("Coming soon")
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .onDisappear { try? modelContext.save() }
    }

    // A text field while editing, plain text otherwise.
    @ViewBuilder
    private func field(_ title: String, text: Binding<String>, focus: Field) -> some View {
        if isEditing {
            TextField(title, text: text)
                .textFieldStyle(.roundedBorder)
                .focused($focusedField, equals: focus)
                .onSubmit {
                    if focus == .name { focusedField = .location } else { finishEditing() }
                }
        } else {
            Text(text.wrappedValue.isEmpty ? "\(title): —" : text.wrappedValue)
                .foregroundStyle(text.wrappedValue.isEmpty ? Color.secondary : Color.white)
        }
    }

    private func startEditing() {
        selectedTab = .personal
        isEditing = true
        focusedField = .name
    }

    private func finishEditing() {
        isEditing = false
        focusedField = nil
        try? modelContext.save()
    }
}
