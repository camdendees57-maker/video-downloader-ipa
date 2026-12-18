# Video Downloader IPA

Clean iOS app that downloads videos from direct links and saves to Photos. No ads, no interruptions.

## Setup
1. Open Xcode on a Mac.
2. Create a new iOS App project named `VideoDownloader` (SwiftUI, iOS 16+).
3. Replace the generated Swift files with the ones in `VideoDownloader/VideoDownloader/`.
4. Add the Info.plist keys for photo library and arbitrary loads if needed.
5. Commit the `.xcodeproj` and source, push to main.
6. GitHub Actions builds the IPA and uploads as artifact.

Sideload the IPA with AltStore, Sideloadly, or your preferred tool.
