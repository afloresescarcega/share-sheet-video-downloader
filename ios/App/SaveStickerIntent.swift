import AppIntents
import UniformTypeIdentifiers

@available(iOS 18.0, *)
struct SaveStickerIntent: AppIntent {
    static let title: LocalizedStringResource = "Crop and Save TikTok Sticker"
    static let description = IntentDescription("Find the sticker in a TikTok screenshot and save just the crop to Photos.")

    @Parameter(title: "Screenshot", supportedContentTypes: [.image])
    var screenshot: IntentFile

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let crop = try StickerCrop(data: screenshot.data)
        guard let sticker = crop.automatic() else { throw StickerCrop.CropError.uncertain }
        try await StickerSaver.save(sticker)
        return .result(dialog: "Saved sticker to Photos.")
    }
}
