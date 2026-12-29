import AppIntents
import UniformTypeIdentifiers

@available(iOS 18.0, *)
struct SaveXPostIntent: AppIntent {
    static let title: LocalizedStringResource = "Crop and Save X Post"
    static let description = IntentDescription("Save the post from an X screenshot to Photos without the X.com label.")

    @Parameter(title: "Screenshot", supportedContentTypes: [.image])
    var screenshot: IntentFile

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let source = try StickerCrop(data: screenshot.data)
        guard let post = XPostCrop.automatic(source.image) else {
            throw PostError()
        }
        try await StickerSaver.save(post)
        return .result(dialog: "Saved X post to Photos.")
    }

    private struct PostError: LocalizedError {
        var errorDescription: String? {
            "Open a post with X.com and the engagement icons visible, then try again."
        }
    }
}
