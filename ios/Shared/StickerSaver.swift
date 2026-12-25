import Photos
import UIKit

enum StickerSaver {
    static func save(_ image: CGImage) async throws {
        try Task.checkCancellation()
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            throw VideoDownloader.ServerError(message: "Allow ShareDL to add to Photos in Settings → Privacy → Photos.")
        }
        try Task.checkCancellation()
        guard let data = UIImage(cgImage: image).pngData() else { throw StickerCrop.CropError.unreadable }
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetCreationRequest.forAsset().addResource(with: .photo, data: data, options: nil)
        }
    }
}
