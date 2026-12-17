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


## Smart Match 2.0 reliability repair
- Prevent stale analysis results from replacing recommendations for a newer photo.
- Prevent overlapping file-picker operations from replacing the latest selected image.
- Analyze a bounded 512px thumbnail to reduce temporary RGBA memory use.
- Clarify that RGB warmth is a weak color-bias hint, not a Kelvin/white-balance measurement.
- Improve workflow diagnostics so Dart/Gradle failures are not automatically reported as network errors.

## Responsive workspace refinement
- Reworked the editor shell for portrait and landscape layouts.
- Landscape uses a dedicated right-side editing panel and a larger central preview.
- Portrait retains a full-width lower editing panel with a bounded, scrollable content area.
- Reduced toolbar and navigation density for compact layouts.
- Improved rotated-photo preview aspect handling and clipped preview overlays to the preview surface.
- Kept all editing modes, preset recommendations, and offline analysis controls available in both orientations.

Validation note: source delimiter checks and ZIP integrity checks were performed. Flutter compilation and physical-device layout testing remain required.


## Responsive UI reliability repair
- Made Crop and Export sheets scrollable and safe-area aware on short screens and landscape devices.
- Reduced tone-curve graph height in landscape to preserve editing workspace space.
- Adjusted landscape inspector width to retain a usable photo preview on smaller devices.
- Capped portrait control-panel height more conservatively.
## Responsive UI refinement
- Improved landscape breakpoint so small landscape phones retain a bottom inspector instead of an undersized preview.
- Adaptive side-panel sizing preserves a minimum photo-preview width.
- Made editing-mode navigation horizontally scrollable to avoid narrow-panel overflow.
- Reduced compact tone-curve graph height for short screens.
- Corrected responsive panel decoration construction.
