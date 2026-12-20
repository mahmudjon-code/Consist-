# Consist 1.5 Notification Sounds Implementation Plan

> **For agentic workers:** Use the native inline execution approach; implement each task in order and verify with GitHub Actions.

**Goal:** Ship a dedicated notification-sound selector with five original built-in tones and an imported custom audio option.

**Architecture:** Reuse Riverpod settings state, SQLite key-value storage, the existing Android MethodChannel, and flutter_local_notifications 18.0.1. Resolve the selected sound into a category-specific immutable Android channel ID so the sound change takes effect after pending reminders are rescheduled.

**Tech Stack:** Flutter/Dart, Riverpod, SQLite, Kotlin Android bridge, flutter_local_notifications, GitHub Actions.

**Spec:** `docs/superpowers/specs/2026-12-18-notification-sounds-design.md`

## Global Constraints
- Preserve offline-first operation; no backend or new package.
- Keep the existing Focus completion sound setting independent.
- Custom audio picker must use `audio/*` and persist read permission.
- Keep the existing one-time notification permission flow unchanged.
- Apply the selected sound to smart reminders, test notifications, and habit-streak reminders.
- Fall back to Calm if the saved custom URI is unavailable.

## Review Focus
- Missing or unknown stored sound ID must fall back to Calm.
- A custom selection without a URI must fall back to Calm.
- Repeated app launches must generate the same custom channel ID for the same URI.
- Switching sound must cancel and reschedule pending daily reminders.
- A custom file that becomes unavailable must not prevent reminders from being scheduled.

---

### Task 1: Sound selection model

**Files:**
- Create: `lib/features/settings/notification_sound.dart`
- Test: `test/features/settings/notification_sound_test.dart`

- [ ] Test the five built-in IDs and deterministic channel IDs.
- [ ] Verify tests fail before implementation.
- [ ] Implement immutable sound options and safe settings normalization.
- [ ] Run `flutter test`.

### Task 2: Persist selection and connect Android notification channels

**Files:**
- Modify: `lib/features/settings/settings_provider.dart`
- Modify: `lib/features/settings/notification_service.dart`
- Modify: `android-template/MainActivity.kt`
- Modify: `.github/workflows/build-native.yml`

- [ ] Persist selected ID and custom URI in existing settings table.
- [ ] Use unique sound-specific channel IDs for daily, test, and streak notifications.
- [ ] Add native custom audio picker, URI validation, preview, and stop methods.
- [ ] Generate five original WAV raw resources in the reproducible build.
- [ ] Reschedule pending reminders when selection changes.

### Task 3: Dedicated settings screen

**Files:**
- Create: `lib/features/settings/notification_sound_screen.dart`
- Modify: `lib/features/settings/settings_screen.dart`

- [ ] Add five selectable sound cards with preview controls.
- [ ] Add custom audio import and selected-state display.
- [ ] Add Apply action and test notification.
- [ ] Localize all new UI in Russian and English.

### Task 4: Version and verification

**Files:**
- Modify: `pubspec.yaml`
- Modify: `.github/workflows/build-native.yml`

- [ ] Set app version to 1.5.0 and increment build number.
- [ ] Run `flutter test`, `flutter analyze --no-fatal-infos`, and release APK build.
- [ ] Inspect workflow logs and confirm the APK artifact exists.
- [ ] Report device-only checks separately; a successful build does not prove notification playback on a physical Samsung device.
