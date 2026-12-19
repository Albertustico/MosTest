# Mo's HUD Test
Native SwiftUI sensor HUD for iPhone, iOS 16+.

1. Create a public GitHub repository with default branch `main`.
2. Extract this ZIP and upload all contents, including `.github/workflows/build.yml` (use Git or create the workflow file manually if the web uploader omits hidden folders).
3. Open Actions → Build unsigned iOS IPA → Run workflow (or wait for the push build).
4. Open the successful run, download the MosTest artifact and extract MosTest.ipa. Import it into Sideloadly on Windows and sign/install with your Apple ID. Enable Developer Mode on the iPhone if prompted.

The build is unsigned; no paid Apple Developer membership is needed. A free Apple ID is needed for sideloading and free provisioning normally expires after seven days. GPS requires permission and a valid fix, preferably outdoors. G-force includes gravity, so a stationary phone normally shows approximately 1 G. Reset clears the stored maximum; subsequent GPS samples can set a new maximum. Sensors run only while the app is active. No network backend or external dependencies in the app.
