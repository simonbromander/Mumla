#!/usr/bin/env bash
set -euo pipefail

mode="${1:?Use test or archive}"
test "$(xcodebuild -version | tail -1)" = 'Build version 27C47'
test "$(xcrun --sdk iphoneos --show-sdk-version | cut -d. -f1)" = 27

case "$mode" in
  test)
    mkdir -p .build
    xcrun simctl list runtimes -j > .build/sdk27-runtimes.json
    xcrun simctl list devicetypes -j > .build/sdk27-devices.json
    read -r mumla_runtime mumla_device_type < <(python3 - <<'PY'
import json
from pathlib import Path
runtimes = json.loads(Path('.build/sdk27-runtimes.json').read_text())['runtimes']
runtimes = [r for r in runtimes if r.get('isAvailable') and r['identifier'].startswith('com.apple.CoreSimulator.SimRuntime.iOS-27')]
assert runtimes, 'No available iOS 27 Simulator runtime'
runtime = max(runtimes, key=lambda r: tuple(int(n) for n in r['version'].split('.')))
devices = json.loads(Path('.build/sdk27-devices.json').read_text())['devicetypes']
device = next((d for d in devices if d['name'] == 'iPhone 18 Pro'), None)
device = device or next(d for d in devices if d['name'] == 'iPhone 17')
print(runtime['identifier'], device['identifier'])
PY
    )
    mumla_sim_id="$(xcrun simctl create 'Mumla SDK27 CI' "$mumla_device_type" "$mumla_runtime")"
    cleanup() {
      xcrun simctl shutdown "$mumla_sim_id" >/dev/null 2>&1 || true
      xcrun simctl delete "$mumla_sim_id" >/dev/null 2>&1 || true
    }
    trap cleanup EXIT
    xcrun simctl boot "$mumla_sim_id"
    xcrun simctl bootstatus "$mumla_sim_id" -b
    xcodebuild -project Mumla.xcodeproj -scheme Mumla -configuration Debug \
      -destination "platform=iOS Simulator,id=$mumla_sim_id" \
      -derivedDataPath .build/CI-iOS -resultBundlePath .build/SDK27Tests.xcresult \
      -parallel-testing-enabled NO \
      -only-testing:MumlaIOSTests \
      -only-testing:MumlaUITests/MumlaUITests/testKeyboardExtensionTypesWithoutFullAccess \
      -only-testing:MumlaUITests/MumlaUITests/testKeyboardExtensionInsertsSharedResultOnce \
      -only-testing:MumlaUITests/MumlaUITests/testKeyboardMicShowsAcknowledgementWithoutPretendingToRecord \
      -only-testing:MumlaUITests/MumlaUITests/testKeyboardExtensionIdentifiesUnresponsiveSession \
      -only-testing:MumlaUITests/MumlaUITests/testDictationOnlyKeyboardPreviewHidesLettersAndKeepsInputRow \
      -only-testing:MumlaUITests/MumlaUITests/testDictationOnlyKeyboardStatesInLightAndDark \
      -only-testing:MumlaUITests/MumlaUITests/testKeyboardABCModeKeepsRecorderDefaultAndLocalTypingAvailable \
      -only-testing:MumlaUITests/MumlaUITests/testKeyboardSetupIsAvailableWithoutAReadyModel \
      -only-testing:MumlaUITests/MumlaUITests/testKeyboardSessionDurationChoicePersistsWithoutStartingMicrophone \
      -only-testing:MumlaUITests/MumlaUITests/testKeyboardStartLinkOpensSetupAndKeepsMissingModelGate \
      -only-testing:MumlaUITests/CoffeeTipUITests/testUnconfiguredSupportIsHiddenInNormalApp \
      -only-testing:MumlaUITests/CoffeeTipUITests/testClassicSupportSheetAndSuccessfulTip \
      CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= test
    ;;
  archive)
    [[ "${RELEASE_ACTOR:?}" == "${RELEASE_OWNER:?}" ]] || { echo 'Only the repository owner can request an archive.' >&2; exit 1; }
    [[ "${IOS_ARCHIVE_BUILD:?}" =~ ^[1-9][0-9]*$ ]] || { echo 'Invalid archive build number.' >&2; exit 1; }
    mkdir -p .build/SDK27Artifacts
    xcodebuild -project Mumla.xcodeproj -scheme Mumla -configuration Release \
      -destination 'generic/platform=iOS' -derivedDataPath .build/CI-iOS \
      -archivePath .build/Mumla-SDK27.xcarchive \
      MARKETING_VERSION=1.0.1 CURRENT_PROJECT_VERSION="$IOS_ARCHIVE_BUILD" \
      CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY= DEVELOPMENT_TEAM= archive
    tar -czf .build/SDK27Artifacts/Mumla.xcarchive.tar.gz -C .build Mumla-SDK27.xcarchive
    python3 - <<'PY'
import datetime, hashlib, json, os, plistlib, subprocess
from pathlib import Path
app = Path('.build/Mumla-SDK27.xcarchive/Products/Applications/Mumla.app')
expected = {'com.mumla.app', 'com.mumla.app.keyboard', 'com.mumla.app.widgets', 'com.mumla.app.watch'}
rows = []
for bundle in [app] + sorted(p for p in app.rglob('*') if p.is_dir() and p.suffix in ('.app', '.appex')):
    info = plistlib.loads((bundle / 'Info.plist').read_bytes())
    identifier = info['CFBundleIdentifier']
    assert identifier in expected
    assert info['CFBundleVersion'] == os.environ['IOS_ARCHIVE_BUILD']
    assert info['CFBundleShortVersionString'] == '1.0.1'
    assert int(info['DTXcode']) >= 2700
    sdk = info['DTSDKName']
    assert sdk.startswith('iphoneos27.') or sdk.startswith('watchos27.')
    rows.append({'bundle_id': identifier, 'build': info['CFBundleVersion'], 'sdk': sdk,
                 'minimum_os': info['MinimumOSVersion'], 'xcode': info['DTXcodeBuild']})
assert {r['bundle_id'] for r in rows} == expected and len(rows) == 4
assert plistlib.loads((app / 'Info.plist').read_bytes())['MumlaTipsEnabled'] is False
archive = Path('.build/SDK27Artifacts/Mumla.xcarchive.tar.gz')
report = {'source': os.environ['GITHUB_SHA'], 'repository': os.environ['GITHUB_REPOSITORY'],
          'run_id': os.environ['GITHUB_RUN_ID'], 'created_at': datetime.datetime.now(datetime.timezone.utc).isoformat(),
          'toolchain': subprocess.check_output(['xcodebuild', '-version'], text=True).strip(),
          'sdk': subprocess.check_output(['xcrun', '--sdk', 'iphoneos', '--show-sdk-version'], text=True).strip(),
          'build': os.environ['IOS_ARCHIVE_BUILD'], 'bundles': rows,
          'archive_sha256': hashlib.sha256(archive.read_bytes()).hexdigest(), 'distribution_signed': False}
Path('.build/SDK27Artifacts/manifest.json').write_text(json.dumps(report, indent=2) + '\n')
print(json.dumps(report, indent=2))
PY
    ;;
  *) echo 'Use test or archive.' >&2; exit 1 ;;
esac
