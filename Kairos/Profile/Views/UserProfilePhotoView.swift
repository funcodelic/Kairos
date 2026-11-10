//
//  UserProfilePhotoView.swift
//  Kairos
//
//  The "add a photo" sheet: an image placeholder (tap to pick a file, or drop one on
//  it), a name field, and a round checkmark button to save. Only the photo's path is
//  kept — the image is never copied anywhere.
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct UserProfilePhotoView: View {
    let userProfile: UserProfile

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var photoURL: URL?
    @State private var bookmark: Data?
    @State private var preview: NSImage?
    @State private var photoName = ""
    @State private var showingImporter = false
    @State private var isDropTargeted = false

    var body: some View {
        VStack(spacing: 20) {
            // Image placeholder
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(.secondary.opacity(isDropTargeted ? 0.35 : 0.2))
                if let preview {
                    Image(nsImage: preview)
                        .resizable()
                        .scaledToFill()
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "photo")
                            .font(.largeTitle)
                        Text("Click to choose, or drop a photo here")
                            .font(.caption)
                    }
                    .foregroundStyle(.secondary)
                }
            }
            .frame(width: 260, height: 260)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .contentShape(RoundedRectangle(cornerRadius: 12))
            .onTapGesture { showingImporter = true }
            // Take the dropped file's original URL (not a copy), so only the path is kept.
            .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
                guard let provider = providers.first else { return false }
                _ = provider.loadObject(ofClass: URL.self) { url, _ in
                    guard let url else { return }
                    Task { @MainActor in
                        if isImage(url) { choose(url) }
                    }
                }
                return true
            }

            HStack(spacing: 12) {
                TextField("name", text: $photoName)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(save)

                Button(action: save) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title)
                        .foregroundStyle((photoURL == nil || bookmark == nil) ? Color.secondary : Color.purple)
                }
                .buttonStyle(.plain)
                .disabled(photoURL == nil || bookmark == nil)
                .keyboardShortcut(.defaultAction)
            }
            .frame(width: 260)

            if photoURL != nil && bookmark == nil {
                Text("Can't keep access to that file. Photos-app drags are temporary copies — drop from Finder, or click and choose the file.")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .frame(width: 260)
            }
        }
        .padding(24)
        .overlay(alignment: .topTrailing) {
            Button("Cancel") { dismiss() }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .keyboardShortcut(.cancelAction)
                .padding(10)
        }
        .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.image]) { result in
            if case .success(let url) = result { choose(url) }
        }
    }

    private func isImage(_ url: URL) -> Bool {
        guard let type = UTType(filenameExtension: url.pathExtension) else { return false }
        return type.conforms(to: .image)
    }

    private func choose(_ url: URL) {
        photoURL = url
        // Grab the bookmark now, while the picker/drop access to the file is fresh.
        bookmark = PhotoLoader.makeBookmark(for: url)
        preview = PhotoLoader.image(at: url, maxPixel: 520)
        if photoName.isEmpty {
            photoName = url.deletingPathExtension().lastPathComponent
        }
    }

    private func save() {
        guard let photoURL else { return }
        let trimmed = photoName.trimmingCharacters(in: .whitespaces)
        let photo = UserProfilePhoto(
            pathName: photoURL.path,
            photoName: trimmed.isEmpty ? photoURL.deletingPathExtension().lastPathComponent : trimmed,
            bookmark: bookmark
        )
        photo.profile = userProfile
        modelContext.insert(photo)
        try? modelContext.save()
        dismiss()
    }
}

// Loads photos from disk on demand, going through the security-scoped bookmark when
// there is one (the app is sandboxed). Nothing is cached on disk.
enum PhotoLoader {
    nonisolated static func makeBookmark(for url: URL) -> Data? {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        // The app only holds read access to user-selected files, so the bookmark has to
        // be read-only too — a read-write one can't be created and fails silently.
        do {
            return try url.bookmarkData(options: [.withSecurityScope, .securityScopeAllowOnlyReadAccess])
        } catch {
            print("Bookmark failed for \(url.path): \(error)")
            return nil
        }
    }

    nonisolated static func image(path: String, bookmark: Data?, maxPixel: Int) -> NSImage? {
        var url = URL(fileURLWithPath: path)
        if let bookmark {
            var stale = false
            if let resolved = try? URL(resolvingBookmarkData: bookmark, options: .withSecurityScope, relativeTo: nil, bookmarkDataIsStale: &stale) {
                url = resolved
            }
        }
        return image(at: url, maxPixel: maxPixel)
    }

    // Decodes a downsampled copy so a reel full of large photos stays cheap.
    nonisolated static func image(at url: URL, maxPixel: Int) -> NSImage? {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return NSImage(cgImage: cgImage, size: .zero)
    }
}
