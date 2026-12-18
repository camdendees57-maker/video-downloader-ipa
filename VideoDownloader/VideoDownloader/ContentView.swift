import SwiftUI
import Photos

struct ContentView: View {
    @State private var urlText = ""
    @State private var status = "Drop a link"
    @State private var progress: Double = 0
    @State private var isDownloading = false

    var body: some View {
        VStack(spacing: 24) {
            Text("Video Downloader")
                .font(.largeTitle.bold())

            TextField("https://...", text: $urlText)
                .textFieldStyle(.roundedBorder)
                .autocapitalization(.none)
                .disableAutocorrection(true)
                .padding(.horizontal)

            Button(action: startDownload) {
                Text(isDownloading ? "Downloading…" : "Download")
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(isDownloading ? Color.gray : Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(12)
            }
            .disabled(isDownloading || urlText.isEmpty)
            .padding(.horizontal)

            if isDownloading {
                ProgressView(value: progress)
                    .padding(.horizontal)
            }

            Text(status)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding()
        }
        .padding()
    }

    func startDownload() {
        guard let url = URL(string: urlText.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme == "http" || url.scheme == "https" else {
            status = "Bad link"
            return
        }

        isDownloading = true
        progress = 0
        status = "Starting…"

        let task = URLSession.shared.downloadTask(with: url) { localURL, response, error in
            DispatchQueue.main.async {
                isDownloading = false
                if let error = error {
                    status = "Failed: \(error.localizedDescription)"
                    return
                }
                guard let localURL = localURL else {
                    status = "No file"
                    return
                }

                PHPhotoLibrary.requestAuthorization { auth in
                    guard auth == .authorized || auth == .limited else {
                        DispatchQueue.main.async { status = "Photos access denied" }
                        return
                    }
                    PHPhotoLibrary.shared().performChanges({
                        PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: localURL)
                    }) { success, err in
                        DispatchQueue.main.async {
                            status = success ? "Saved to Photos" : "Save failed: \(err?.localizedDescription ?? "")"
                        }
                    }
                }
            }
        }

        let obs = task.progress.observe(\ .fractionCompleted) { prog, _ in
            DispatchQueue.main.async { self.progress = prog.fractionCompleted }
        }
        task.resume()
    }
}
