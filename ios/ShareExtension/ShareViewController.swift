import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Entry point for ShareDL in the share sheet.
final class ShareViewController: UIViewController {
    private let model = ShareModel()

    override func viewDidLoad() {
        super.viewDidLoad()
        model.close = { [weak self] in self?.extensionContext?.completeRequest(returningItems: nil) }

        let host = UIHostingController(rootView: ShareView(model: model))
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)

        let providers = (extensionContext?.inputItems as? [NSExtensionItem] ?? [])
            .flatMap { $0.attachments ?? [] }
        Task { await model.start(with: providers) }
    }
}

@MainActor
final class ShareModel: ObservableObject {
    @Published var phase: VideoDownloader.Phase = .working("Reading link…", 0)
    var close: () -> Void = { /* no-op until ShareViewController installs the real dismiss */ }
    private var task: Task<Void, Never>?

    @Published var manualImage: CGImage?
    @Published var isImage = false

    func start(with providers: [NSItemProvider]) async {
        guard let url = await Self.extractURL(from: providers) else {
            if providers.count == 1, let provider = providers.first,
               provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                isImage = true
                phase = .working("Finding crop…", 0.25)
                task = Task { await cropImage(from: provider) }
                return
            }
            phase = .failed("No link found in what was shared.")
            return
        }
        task = Task {
            await VideoDownloader().download(url) { [weak self] in self?.phase = $0 }
            if case .saved = phase {
                try? await Task.sleep(for: .seconds(1.2))
                close()
            }
        }
    }

    private func cropImage(from provider: NSItemProvider) async {
        do {
            let data: Data = try await withCheckedThrowingContinuation { continuation in
                provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, error in
                    if let data { continuation.resume(returning: data) }
                    else { continuation.resume(throwing: error ?? StickerCrop.CropError.unreadable) }
                }
            }
            try Task.checkCancellation()
            let crop = try StickerCrop(data: data)
            if let result = XPostCrop.automatic(crop.image) ?? crop.automatic() {
                await save(result)
            } else {
                manualImage = crop.image
            }
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    func confirm(_ image: CGImage) {
        manualImage = nil
        task = Task { await save(image) }
    }

    private func save(_ image: CGImage) async {
        phase = .working("Saving to Photos…", 0.8)
        do {
            try await StickerSaver.save(image)
            phase = .saved(nil)
            try await Task.sleep(for: .milliseconds(650))
            close()
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    func cancel() {
        task?.cancel()
        close()
    }

    private static func extractURL(from providers: [NSItemProvider]) async -> URL? {
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
            if let url = try? await provider.loadItem(forTypeIdentifier: UTType.url.identifier) as? URL,
               url.scheme?.hasPrefix("http") == true {
                return url
            }
        }
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
            if let text = try? await provider.loadItem(forTypeIdentifier: UTType.plainText.identifier) as? String,
               let url = VideoDownloader.firstURL(in: text) {
                return url
            }
        }
        return nil
    }
}

struct ShareView: View {
    @ObservedObject var model: ShareModel

    var body: some View {
        ZStack {
            Color.black.opacity(0.25).ignoresSafeArea()
            VStack(spacing: 18) {
                HStack {
                    Label(model.isImage ? "Crop Screenshot" : "Save Video", systemImage: model.isImage ? "crop" : "arrow.down.circle.fill")
                        .font(.headline).foregroundStyle(.pink)
                    Spacer()
                    Button(isFinished ? "Done" : "Cancel") { model.cancel() }
                }
                if let image = model.manualImage {
                    ManualCropView(image: image, confirm: model.confirm)
                } else {
                    DownloadStatusView(phase: model.phase)
                }
            }
            .padding(20)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22))
            .padding(.horizontal, 20)
        }
    }

    private var isFinished: Bool {
        switch model.phase {
        case .saved, .failed: true
        default: false
        }
    }
}
