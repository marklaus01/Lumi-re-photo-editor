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


## Preset Studio update
- Added 40 original adjustable preset recipes across portrait, wedding, cinematic, film, landscape, street, food/product, creative and monochrome categories.
- Added an offline image-statistics Smart Match that recommends looks using sampled brightness and saturation. This is heuristic analysis, not a trained AI model.
- Presets remain editable adjustment recipes; applying a new preset replaces the current global adjustment values.


## Offline Smart Match 2.0
- Added local luminance histogram sampling and percentile-based tonal range analysis.
- Added estimates for clipped shadows/highlights, average saturation, and red/blue warmth bias.
- Improved preset suggestions using multiple measured image characteristics.
- Added a compact analysis summary and re-analyze control in Looks.
- Analysis runs on the decoded image on-device; no image upload or network request is made. This is statistical/rule-based analysis, not a trained neural-network model or semantic scene recognition.
