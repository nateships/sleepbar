#!/bin/bash
# Run unit tests. The test host needs a signed app, so Xcode must be signed in
# to the team. The provisioning flags let xcodebuild register this Mac and
# fetch or create the development certificate and profile.
#
# CI has no team account. There the app gets an ad hoc signature without
# entitlements, and analytics is off because CloudKit needs its entitlement.

source "$(dirname "$0")/common.sh"

if [ -n "${CI:-}" ]; then
    defaults write "$BUNDLE_ID" telemetryEnabled -bool NO
    SIGNING=(
        CODE_SIGN_STYLE=Manual
        CODE_SIGN_IDENTITY=-
        CODE_SIGN_ENTITLEMENTS=
        DEVELOPMENT_TEAM=
        ENABLE_HARDENED_RUNTIME=NO
    )
else
    SIGNING=(-allowProvisioningUpdates -allowProvisioningDeviceRegistration)
fi

xcodebuild -project "$PROJECT" -scheme "$SCHEME" \
    -derivedDataPath "$DERIVED_DATA_PATH" \
    "${SIGNING[@]}" \
    test | pretty
