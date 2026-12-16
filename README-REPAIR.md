# Lumière repair package

This package is based on the uploaded `Lumi-re-photo-editor-main` source.

## Changes
- Pinch-to-zoom and pan in the image preview (1x to 5x).
- Rotate left/right in 90-degree increments.
- Reset zoom and rotation.
- Export applies the selected quarter-turn rotation and uses the correct swapped dimensions.
- Long-press on the image compares the unadjusted original with the edited preview; normal touch gestures remain available for navigation.

## Replace in GitHub
Replace these files together:
1. `lib/main.dart`
2. `CHANGELOG.md`
3. `README-REPAIR.md`

`shaders/adjust.frag` and `.github/workflows/build-apk.yml` are unchanged and can remain as they are.

## Validation
- Source and archive integrity checks were performed.
- Flutter/Dart SDK was not available in this environment, so this package has NOT been compiled or device-tested. Run GitHub Actions before installing.
