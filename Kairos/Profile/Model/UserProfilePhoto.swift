//
//  UserProfilePhoto.swift
//  Kairos
//
//  A reference to a photo on disk. The image itself is never copied into the project
//  or the store — only where to find it.
//

import Foundation
import SwiftData

@Model
final class UserProfilePhoto {
    // Where the photo lives on disk.
    var pathName: String
    // The user's label for it, e.g. "professional".
    var photoName: String
    // Order in the reel (oldest first).
    var creationDate: Date = Date.now
    // The app is sandboxed, so a bare path stops being readable after relaunch. This
    // security-scoped bookmark is what lets us reopen the file at `pathName`. It's an
    // access token for that path, not image data.
    var bookmark: Data?

    var profile: UserProfile?

    init(pathName: String, photoName: String, bookmark: Data? = nil, creationDate: Date = .now) {
        self.pathName = pathName
        self.photoName = photoName
        self.bookmark = bookmark
        self.creationDate = creationDate
    }
}
