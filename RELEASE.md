# Release checklist

1. Update `CHANGELOG.md`.
2. Run `just release-check`.
3. Confirm the bundle in `dist/` contains `main.roc`, `Distribution.roc`,
   `Log.roc`, and `RandomState.roc`.
4. Tag the release `v0.1.0` and push the tag.
5. The Release workflow runs `just ci`, builds the bundle, uploads it as the
   `release-bundle` CI artifact, and publishes the same hash-named bundle.
6. Copy the published asset URL from the release page. Users select it from the
   release page, so `README.md` needs no update after the build.

Roc package URLs must end in the bundle content hash. Do not rename the release
asset. CI uploads the same bundle as an artifact, so it can be inspected before
or after publishing.
