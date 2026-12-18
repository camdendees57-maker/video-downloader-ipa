# Video Downloader IPA

Clean iOS app that downloads videos from direct links and saves to Photos. No ads, no interruptions.

## Build
GitHub Actions now has a minimal .xcodeproj. Push to main or run the workflow.

The IPA artifact is unsigned (CODE_SIGNING_ALLOWED=NO). You said you can sign it yourself — grab the IPA from Actions artifacts and resign with your cert/provisioning profile using codesign or your usual tool.

Direct video links only.
