# Consist 1.5 — Notification Sounds Design

## Intent
Give users control over the sound used by Consist reminders without adding a backend or changing the app's offline-first behavior.

## Goals
- Add a dedicated bilingual sound-selection screen in Settings.
- Provide five original bundled signals: Calm, Pulse, Focus, Orbit, and Rise.
- Let users import one custom audio file through Android's audio-only document picker.
- Preview a sound before applying it and send a test notification using the applied sound.
- Apply the selected sound to smart reminders and habit-streak reminders.

## Non-goals
- No cloud storage, analytics, subscription, or audio streaming.
- This does not change the separate Focus completion sound setting.
- No third-party or copyrighted music is bundled.

## Design
Reuse the existing settings key-value repository and Android MethodChannel/file-picker infrastructure. Generate five original short WAV tones as Android raw resources during the existing reproducible GitHub Actions build. Store the selected built-in ID or custom content URI in SQLite. Use a distinct Android notification channel ID for each sound and notification category because Android 8+ channel sound settings are immutable after channel creation. Use `RawResourceAndroidNotificationSound` for bundled signals and `UriAndroidNotificationSound` for an imported audio URI. Keep the existing one-time notification permission flow unchanged.

## Approaches
1. **Extend existing native picker and local notification plugin (chosen):** smallest change, no new package, preserves offline operation and current architecture.
2. Add a new audio plugin and move preview/picker logic to Flutter: duplicates existing native functionality and adds a dependency.
3. Store files in a cloud backend: conflicts with offline-first requirements and is unnecessary.

## Constraints and fallback
- Android picker MIME type must be `audio/*`.
- Persist the read URI permission returned by the Android document picker.
- If a saved custom URI can no longer be read, use the built-in Calm sound for notifications rather than failing scheduling.
- Android users may still mute or alter a notification channel in system settings; Consist cannot override those OS choices.
