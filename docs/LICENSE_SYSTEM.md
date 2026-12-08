# License System

Zaplr runs as a 15-day trial, then needs a Polar.sh license key. Code: `Zaplr/Core/LicenseManager.swift`.

- **Trial start**: creation date of `~/Library/Application Support/Zaplr/` (created on first launch). Deleting the folder resets the trial; this is accepted.
- **Key format**: `ZAPLR-` followed by an uppercase UUID, e.g. `ZAPLR-1234ABCD-5678-9ABC-DEF0-0123456789AB`.
- **Key storage**: Keychain, service `app.zaplr.license`, account `license-key`. A key stored in UserDefaults (`license_key`) by older versions moves to the Keychain once per launch; the UserDefaults copy is deleted only after the Keychain write succeeds. Activation fails with a visible message if the Keychain write fails.
- **Validation**: on launch, on activation, and again when a hotkey is blocked (the launch check may have run before the network was up), `POST https://api.polar.sh/v1/customer-portal/license-keys/validate` with `{key, organization_id: "0a537070-a393-4294-9d30-fb3479359548"}` (production org `rbaumier`).
  - 200 with `status: "granted"` and no past `expires_at` → valid; the marker is written.
  - 200 not granted, 400, 404 (unknown/revoked/expired key) or 422 (malformed request) → invalid; the marker is deleted.
  - Any other answer (no response, 401/403 from a proxy, 429, 5xx) → offline grace (below).
- **Activation** stores the key only after an online grant: it never succeeds offline.
- **Offline grace**: the app stays licensed for 30 days after the last successful online validation, the modification date of `~/Library/Application Support/Zaplr/.do_not_remove`. The marker exists only after such a validation; past 30 days, or without the marker, the license is invalid until the app reaches Polar again.
- **Blocking**: an expired trial or an invalid key blocks the show hotkeys and opens the "Trial Expired" window.

Validation sends no `activation_id`: a Polar license-key benefit with an activation limit would answer 404 to every key, so the benefit must have no activation limit.
