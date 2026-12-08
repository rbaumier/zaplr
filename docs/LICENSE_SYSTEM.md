# License System

Zaplr runs as a 15-day trial, then needs a Polar.sh license key. Code: `Zaplr/Core/LicenseManager.swift`.

- **Trial start**: creation date of `~/Library/Application Support/Zaplr/` (created on first launch). Deleting the folder resets the trial; this is accepted.
- **Key format**: `ZAPLR-` followed by an uppercase UUID, e.g. `ZAPLR-1234ABCD-5678-9ABC-DEF0-0123456789AB`.
- **Key storage**: Keychain, service `app.zaplr.license`, account `license-key`. Keys stored in UserDefaults (`license_key`) by older versions move to the Keychain on launch.
- **Validation**: on launch, `POST https://api.polar.sh/v1/customer-portal/license-keys/validate` with `{key, organization_id: "rbaumier"}`. 200 = valid; 401/403 = invalid.
- **Offline**: on network errors, 429 or 5xx, the app stays licensed if a validation ever succeeded. The last success is the modification date of `~/Library/Application Support/Zaplr/.do_not_remove`.
- **Blocking**: an expired trial or an invalid key blocks the show hotkeys and opens the "Trial Expired" window.

Users manage device activations in the Polar.sh customer portal.
