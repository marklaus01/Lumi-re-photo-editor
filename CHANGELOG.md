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
