# Release From GitHub

`.github/workflows/release.yml` builds, signs and publishes Mumla without a
local Mac. It starts only by hand, only from `main`, and only for a commit that
passed Contributor CI. It uses Xcode 27.2.

| Action | Result | Public? |
| --- | --- | --- |
| `mac-build` | Signed, notarized Mac app as a run artifact | Not offered to users |
| `mac-publish` | Prereleases in both repositories, then the live update feed | Yes |
| `ios-testflight` | Upload to the existing internal TestFlight groups, with testing notes | Internal testers |

This repository is public, so its logs and artifacts are too. A signed-in GitHub
user can download the `mac-app` artifact before it is published. Crash symbols
are encrypted with the certificate password. The website is not updated here.

## Set Up Once

Create a `release` environment that only `main` can use:

```bash
gh api -X PUT repos/simonbromander/Mumla/environments/release -F 'deployment_branch_policy[protected_branches]=false' -F 'deployment_branch_policy[custom_branch_policies]=true'
```

```bash
gh api -X POST repos/simonbromander/Mumla/environments/release/deployment-branch-policies -f name=main
```

In the environment's settings, also add yourself as a required reviewer. Leave
"Prevent self-review" off. Every job then waits for your approval before it can
read a secret.

Save the secrets on the `release` environment, not on the repository:

| Secret | Value |
| --- | --- |
| `APPLE_CERTIFICATES_P12` | Base64 of one `.p12` with the Apple Distribution and Developer ID Application identities, each with its private key |
| `APPLE_CERTIFICATES_PASSWORD` | The password of that `.p12`. Use a long random one |
| `ASC_KEY_P8` | Contents of the App Store Connect API key file |
| `ASC_KEY_ID`, `ASC_ISSUER_ID` | The IDs of that key |
| `SPARKLE_PRIVATE_KEY` | The key exported by Sparkle's `generate_keys --account com.mumla.app -x` |
| `RELEASES_TOKEN` | Fine-grained token for `Mumla-Releases` only, with Contents read and write |

Never commit these values or paste them in an issue, a pull request or a chat.
Delete the exported files afterwards. Anyone who can change `main` and approve
the environment can use these keys, so keep write access limited.

## Release

1. Merge the release notes: `docs/releases/macos-direct-<version>-<build>.md` for
   Mac and `fastlane/testflight/ios-<version>-<build>.json` for iOS.
2. Wait until Contributor CI passes on `main`.
3. Open Actions, Release, Run workflow. Run `mac-build` with the Mac build number.
4. Download the `mac-app` artifact and check the app by hand.
5. Run `mac-publish` with the same build number and the run ID of step 3.
6. Run `ios-testflight` with the iOS build number. If another number is the next
   free one, the run stops before the upload and says which.
7. Update the website, and record the evidence in `docs/mac-direct-release.md`
   and `docs/testflight.md`.

If `mac-publish` stops halfway, run it again. It keeps releases that exist and
publishes the feed last.
