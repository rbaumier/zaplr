# License System Architecture

## Overview

ZAPLR uses a 15-day trial system backed by Polar.sh for license management.

## How It Works

### Trial Period
- Trial starts on first app launch
- Trial duration is determined by the creation date of `~/Library/Application Support/ZAPLR/`
- No server communication during trial
- After 15 days, the app enters locked mode

### License Validation
- Licenses are purchased through Polar.sh
- Users receive license keys via email (format: `ZAPLR_xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx`)
- License validation happens on app launch via Polar.sh API
- Offline grace period: unlimited (app works offline if previously validated)

### Data Storage
- **Trial start date**: Filesystem metadata (`~/Library/Application Support/ZAPLR/` creation date)
- **Last validation**: Filesystem metadata (`~/Library/Application Support/ZAPLR/.do_not_remove` modification date)
- **License key**: UserDefaults (`license_key`)

### Security Approach
- Filesystem metadata is harder to manipulate than UserDefaults
- Permissive error handling (network errors allow offline usage)
- Clock manipulation detection disabled (permissive approach)
- Accepts edge cases (e.g., folder deletion resets trial)

## Polar.sh Configuration

- Organization ID: `rbaumier`
- Checkout URL: `https://polar.sh/rbaumier/products/zaplr-license`
- API Validation: `POST https://api.polar.sh/v1/customer-portal/license-keys/validate`

## Device Management

Users can manage their license activations through Polar.sh customer portal:
- View active devices
- Deactivate devices
- See license expiration (if applicable)

## Edge Cases

See `docs/plans/2025-10-21-licensing-system.md` for complete edge case documentation.
