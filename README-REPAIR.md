# Lumière Professional Workspace Update

## Included
- Dedicated Light, Color, Detail, and Effects adjustment groups.
- Scrollable workspace navigation: Light, Color, Detail, Effects, HSL, Curves, Looks, Crop.
- Automatic selection of a valid adjustment when switching groups.
- Existing image preview, zoom/pan, quarter-turn rotation, crop-ratio export, social-media dimensions, and JPEG quality recommendation retained.

## Existing limitations (not implemented by this update)
- RAW files still load their embedded JPEG preview; this is not sensor RAW development.
- Crop ratios are centered export crops, not a draggable freeform crop frame.
- No offline AI inference, subject masking, generative removal, lens-profile correction, perspective correction, or advanced color-grading engine is added here.
- The source archive is a lightweight repair package and does not include a complete Flutter project or `pubspec.yaml`; the repository workflow generates the Android project.

## Apply
Replace `lib/main.dart`, `CHANGELOG.md`, and `README-REPAIR.md` in the repository. Keep `shaders/adjust.frag` and `.github/workflows/build-apk.yml` unchanged.

Run GitHub Actions after committing. This archive was checked for ZIP integrity and source consistency, but Flutter compilation and device testing have not been performed in this environment.
