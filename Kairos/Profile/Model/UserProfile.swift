//
//  UserProfile.swift
//  Kairos
//
//  Personal attributes of the user plus performance metrics. There is only one in
//  the app for now — always get it through `getInstance(in:)`.
//

import Foundation
import SwiftData

@Model
final class UserProfile {
    // The default unique handle, set when the profile is created.
    var creationDate: Date
    var name: String
    var location: String = ""

    @Relationship(deleteRule: .cascade, inverse: \UserProfilePhoto.profile)
    var photoReel: [UserProfilePhoto] = []

    @Relationship(deleteRule: .cascade, inverse: \UserPerformance.profile)
    var performance: UserPerformance

    init(name: String = "", creationDate: Date = .now) {
        self.name = name
        self.creationDate = creationDate
        self.performance = UserPerformance()
    }

    // The singleton accessor: returns the one stored profile, creating it the first
    // time. (If duplicates ever appear, the oldest wins.)
    static func getInstance(in context: ModelContext) -> UserProfile {
        var descriptor = FetchDescriptor<UserProfile>(sortBy: [SortDescriptor(\.creationDate)])
        descriptor.fetchLimit = 1
        if let existing = try? context.fetch(descriptor).first {
            return existing
        }
        let profile = UserProfile()
        context.insert(profile)
        try? context.save()
        return profile
    }
}
