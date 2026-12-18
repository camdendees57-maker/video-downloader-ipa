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
        let raw = urlText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: raw),
              url.scheme == "http" || url.scheme == "https" else {
            status = "Bad link"
            return
        }

        isDownloading = true
        progress = 0
        status = "Starting…"

        if raw.contains("tiktok.com") {
            resolveTikTok(url: url)
        } else {
            downloadAndSave(url: url)
        }
    }

    func resolveTikTok(url: URL) {
        status = "Resolving TikTok…"
        var request = URLRequest(url: url)
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")

        URLSession.shared.dataTask(with: request) { data, _, error in
            DispatchQueue.main.async {
                if let error = error {
                    self.isDownloading = false
                    self.status = "Resolve failed: \(error.localizedDescription)"
                    return
                }
                guard let data = data, let html = String(data: data, encoding: .utf8) else {
                    self.isDownloading = false
                    self.status = "No page data"
                    return
                }

                // crude extract of playAddr / downloadAddr from embedded JSON
                let patterns = [
                    "\"playAddr\":\"([^\"]+)\"",
                    "\"downloadAddr\":\"([^\"]+)\"",
                    "\"play_addr\":\"([^\"]+)\""
                ]
                var videoURLString: String?
                for pattern in patterns {
                    if let regex = try? NSRegularExpression(pattern: pattern),
                       let match = regex.firstMatch(in: html, range: NSRange(html.startIndex..., in: html)),
                       let range = Range(match.range(at: 1), in: html) {
                        videoURLString = String(html[range]).replacingOccurrences(of: "\\u002F", with: "/")
                        break
                    }
                }

                guard let videoURLString = videoURLString, let videoURL = URL(string: videoURLString) else {
                    self.isDownloading = false
                    self.status = "Could not find video URL"
                    return
                }

                self.status = "Got direct link"
                self.downloadAndSave(url: videoURL)
            }
        }.resume()
    }

    func downloadAndSave(url: URL) {
        let task = URLSession.shared.downloadTask(with: url) { localURL, _, error in
            DispatchQueue.main.async {
                self.isDownloading = false
                if let error = error {
                    self.status = "Failed: \(error.localizedDescription)"
                    return
                }
                guard let localURL = localURL else {
                    self.status = "No file"
                    return
                }

                PHPhotoLibrary.requestAuthorization { auth in
                    guard auth == .authorized || auth == .limited else {
                        DispatchQueue.main.async { self.status = "Photos access denied" }
                        return
                    }
                    PHPhotoLibrary.shared().performChanges({
                        PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: localURL)
                    }) { success, err in
                        DispatchQueue.main.async {
                            self.status = success ? "Saved to Photos" : "Save failed: \(err?.localizedDescription ?? "")"
                        }
                    }
                }
            }
        }

        let obs = task.progress.observe(\.fractionCompleted) { prog, _ in
            DispatchQueue.main.async { self.progress = prog.fractionCompleted }
        }
        task.resume()
    }
}
