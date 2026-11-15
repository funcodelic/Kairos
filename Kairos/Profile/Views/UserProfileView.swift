//
//  UserProfileView.swift
//  Kairos
//
//  The user's profile, shown in a sheet by the head-and-shoulders button in the
//  Goals list's bottom bar. The name sits at the top with a pencil button beside it
//  that opens the personal details (name, location) for editing; Done, at the far
//  end of that row, dismisses the sheet.
//  Tabs: Performance (shown first), Professional, Health, Money.
//

import SwiftUI
import SwiftData

struct UserProfileView: View {
    @Bindable var userProfile: UserProfile
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var selectedTab: Tab = .performance
    @State private var isEditing = false
    @FocusState private var focusedField: Field?

    enum Field { case name, location }

    enum Tab: String, CaseIterable, Identifiable {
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
            // Name, with the edit/done toggle right beside it. With no name yet a
            // placeholder stands in, so the pencil always has something to sit next to.
            HStack(alignment: .firstTextBaseline, spacing: 16) {
                Text(userProfile.name.isEmpty ? "Name…" : userProfile.name)
                    .font(.title.bold())
                    .foregroundStyle(userProfile.name.isEmpty ? Color.secondary : Color.white)

                Button {
                    isEditing ? finishEditing() : startEditing()
                } label: {
                    Image(systemName: isEditing ? "checkmark" : "pencil")
                        .font(.title3)
                        .foregroundStyle(isEditing ? .purple : .secondary)
                }
                .buttonStyle(.plain)

                Spacer()

                Button("Done") { dismiss() }
            }

            // The personal details, open only while editing.
            if isEditing {
                VStack(alignment: .leading, spacing: 8) {
                    field("Name", text: $userProfile.name, focus: .name)
                    field("Location", text: $userProfile.location, focus: .location)
                }
                .frame(maxWidth: 400, alignment: .leading)
            }

            // Not a segmented Picker: that ignores .font on macOS, and these are title2.
            SegmentedTabs(options: Tab.allCases, selection: $selectedTab) { $0.rawValue }

            switch selectedTab {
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
        // Same size as the effort sheet, so the two open alike.
        .frame(minWidth: 800, minHeight: 700)
        .onDisappear { try? modelContext.save() }
    }

    // One of the personal details' text fields. Return moves from the name to the
    // location, then finishes.
    private func field(_ title: String, text: Binding<String>, focus: Field) -> some View {
        TextField(title, text: text)
            .textFieldStyle(.roundedBorder)
            .focused($focusedField, equals: focus)
            .onSubmit {
                if focus == .name { focusedField = .location } else { finishEditing() }
            }
    }

    private func startEditing() {
        isEditing = true
        focusedField = .name
    }

    private func finishEditing() {
        isEditing = false
        focusedField = nil
        try? modelContext.save()
    }
}
