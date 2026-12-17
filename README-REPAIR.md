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


## Crop and social export
The Crop control selects a centered aspect-ratio crop that is applied when exporting. Export includes social presets: Instagram square/portrait, Story/Reel, Facebook landscape, YouTube thumbnail and Pinterest pin. This is a centered preset crop, not yet a draggable freeform crop frame.

### Social export quality recommendations
When a social-media preset is selected, Export displays the exact output dimensions and a suggested JPEG quality. Standard social dimensions default to quality 90%; larger outputs default to 92%. Users can apply the recommendation or manually adjust JPEG quality. PNG remains lossless and does not use the JPEG quality setting. The selected social output dimensions determine the crop ratio before resizing, avoiding stretched output.

## Professional Curves
The Curves workspace now provides a draggable five-anchor graph for RGB master and individual RGB channels. Drag points vertically; use Reset to restore the selected channel. The shader uses smooth cubic interpolation. The graph is not a freeform unlimited-point curve editor.

Build and test with GitHub Actions before release.


## UI refinement
This update improves control hierarchy, adjustment tile legibility, active tool navigation, and panel labeling. Existing editing features and shader/workflow files are retained. Flutter compilation and device validation are still required.


Preset Studio: 40 original adjustment recipes in organized categories. Smart Match uses on-device brightness/saturation heuristics; it is not neural AI and does not upload images.


## Offline Smart Match 2.0
The Looks panel now reports estimated exposure class, tonal contrast, color saturation, clipped highlight/shadow percentages, and locally ranked preset suggestions. It samples the decoded image on-device and does not upload it. The current engine is statistical and rule-based; it does not yet identify semantic subjects/scenes with a trained neural model.


## Smart Match 2.0 reliability notes
Analysis runs locally on a scaled preview (maximum edge 512 px) to reduce memory use. Generation tokens prevent stale analysis results from being applied after a newer image is opened or re-analysis is requested. Concurrent image-picker operations are also guarded so only the latest request can replace the editor image. The red/blue channel comparison is only a rough image color-bias heuristic; it does not measure Kelvin or determine the correct white balance.

## Responsive UI update
The editor now adapts its workspace based on available width and height. In landscape, the photo preview occupies the main area and editing controls move into a right-side panel. In portrait, the editor keeps the preview above a bounded lower panel whose content can scroll independently from the mode navigation. The preview is clipped to its rounded frame, and rotated images use the source aspect ratio within `RotatedBox` so the visual orientation is handled by layout.

Please test on a narrow Android phone in portrait, the same phone in landscape, and a tablet or desktop-sized window. Crop and export dialogs should also be checked on short landscape screens.


### Responsive UI reliability repair
Crop and Export sheets now use bounded, scrollable layouts with safe-area and keyboard-inset padding. The tone-curve graph is shorter in landscape, and the landscape inspector width adapts to preserve preview space. The portrait control panel is capped to leave more room for the photo. Validate on actual short-height Android devices and tablets after building.
## Responsive UI notes
The workspace uses a side inspector only when the available width is at least 640 logical pixels and sufficiently landscape-shaped. Smaller landscape phones use the compact bottom inspector. The mode navigation can scroll horizontally when panel width is constrained.
