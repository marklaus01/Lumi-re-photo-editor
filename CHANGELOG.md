# Lumière — Stability & Workspace Repair

## Image workspace repair
- Added pinch-to-zoom and pan using Flutter InteractiveViewer (1x–5x).
- Added 90-degree left/right rotation controls and a reset control.
- Rotation is applied to the exported image, with output dimensions swapped for portrait/landscape quarter turns.
- Added a live zoom percentage indicator.
- Replaced pointer-down before/after behavior with long-press comparison so ordinary gestures can be used for zoom and pan.
- Resets zoom and rotation when a new image is opened.
- Preserved the existing premium graphite and champagne visual style.

## Existing limitations
- RAW files still load their embedded JPEG preview; there is no sensor RAW development.
- No crop tool, editable project format, autosave, undo/redo, ICC color management, or offline AI engine is included.
- Free rotation and flip controls are not included; rotation is in 90-degree increments.


## Crop and social export update
- Added crop aspect-ratio presets with centered crop applied during export.
- Added social export dimensions for Instagram, Stories/Reels, Facebook, YouTube and Pinterest.
- Crop and export settings do not modify the source image.

## Social export recommendations
- Added platform-specific recommended JPEG quality (90% for standard social dimensions, 92% for larger outputs).
- Added an export recommendation panel showing the selected platform, exact pixel dimensions, and suggested JPEG quality.
- Added an Apply action to select the recommended JPG format and quality, plus a one-tap Recommended quality reset.
- Social export now derives its crop ratio directly from the selected output dimensions, preventing aspect-ratio distortion for formats such as 1200×630.

## Professional Curves Update
- Replaced the point-and-slider curve workflow with a direct-manipulation tone-curve graph.
- Added RGB master and independent Red, Green and Blue curve channels.
- Added draggable five-point anchors, grid, selected-point feedback and per-channel reset.
- Updated shader interpolation to smooth cubic Hermite segments with output clamping.
- Existing curve uniforms and project parameter keys remain compatible.

Validation: ZIP integrity and source-level checks only; Flutter/GLSL compilation and device testing are still required.


## Professional UI refinement
- Refined adjustment tiles with clearer selected and modified states.
- Improved slider value reset controls and readability.
- Added contextual editing section labels.
- Refined tool navigation spacing, selected states, and workspace header typography.


### Build fix
- Replaced invalid Flutter color constant `Colors.white45` with `Colors.white54` in the curve editor helper text.

## Professional workspace update — 2026-12-16
- Reorganized supported adjustments into dedicated Light, Color, Detail, and Effects workspaces.
- Added horizontally scrollable navigation for Light, Color, Detail, Effects, HSL, Curves, Looks, and Crop to fit narrow mobile screens.
- Automatically selects the first relevant adjustment when switching tool groups, preventing stale selection labels and mismatched controls.
- Preserved existing shader uniforms, image preview, zoom/pan, rotation, crop-ratio export, social-media sizing, and quality recommendations.
- This update reorganizes existing functional controls; it does not add unimplemented RAW development, AI masking, lens profiles, perspective correction, or color-grading engines.
