//
//  PhotoReelView.swift
//  Kairos
//
//  The Personal tab's horizontal reel: one thumbnail per UserProfilePhoto, with a
//  persistent Add button after the last one. Lazy, so a long reel only builds the
//  thumbnails that are on screen; overflow scrolls horizontally.
//

import SwiftUI
import SwiftData

struct PhotoReelView: View {
    let userProfile: UserProfile
    @Environment(\.modelContext) private var modelContext
    @State private var showingAddPhoto = false

    private var photos: [UserProfilePhoto] {
        userProfile.photoReel.sorted { $0.creationDate < $1.creationDate }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Photos")
                .font(.headline)
                .foregroundStyle(.secondary)

            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: 12) {
                    ForEach(photos) { photo in
                        PhotoThumbnail(photo: photo)
                            .contextMenu {
                                Button("Remove", role: .destructive) {
                                    modelContext.delete(photo)
                                    try? modelContext.save()
                                }
                            }
                    }

                    Button {
                        showingAddPhoto = true
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: "plus.circle.fill")
                                .font(.largeTitle)
                                .foregroundStyle(.purple)
                            Text("Add")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(width: 120, height: 120)
                        .background(.secondary.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.bottom, 8)
            }
        }
        .sheet(isPresented: $showingAddPhoto) {
            UserProfilePhotoView(userProfile: userProfile)
        }
    }
}

private struct PhotoThumbnail: View {
    let photo: UserProfilePhoto
    @Environment(\.modelContext) private var modelContext
    @State private var image: NSImage?
    @State private var failed = false
    // Long-press shows a Cancel / Delete overlay on the thumbnail.
    @State private var showingActions = false

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(.secondary.opacity(0.15))
                if let image {
                    Image(nsImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: failed ? "exclamationmark.triangle" : "photo")
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 120, height: 120)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            // The long-press sits under the overlay, not on it, so it can't swallow
            // clicks meant for the Cancel / Delete buttons.
            .onLongPressGesture(minimumDuration: 0.5) {
                withAnimation { showingActions = true }
            }
            .overlay {
                if showingActions {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10).fill(.black.opacity(0.65))
                        HStack(spacing: 24) {
                            Button {
                                showingActions = false
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.title)
                                    .foregroundStyle(.secondary)
                            }
                            .help("Cancel")

                            Button {
                                modelContext.delete(photo)
                                try? modelContext.save()
                            } label: {
                                Image(systemName: "trash.circle.fill")
                                    .font(.title)
                                    .foregroundStyle(.red)
                            }
                            .help("Delete")
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Text(photo.photoName)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(width: 120)
        }
        .task(id: photo.pathName) {
            let (path, bookmark) = (photo.pathName, photo.bookmark)
            let loaded = await Task.detached { PhotoLoader.image(path: path, bookmark: bookmark, maxPixel: 240) }.value
            image = loaded
            failed = loaded == nil
        }
    }
}
