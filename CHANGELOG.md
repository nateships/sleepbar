# Changelog

All notable changes to SleepBar will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [1.7.0](https://github.com/nateships/sleepbar/compare/v1.6.0...v1.7.0) (2027-01-01)


### Features

* check for updates at every launch and show them quietly ([#82](https://github.com/nateships/sleepbar/issues/82)) ([f5d34e1](https://github.com/nateships/sleepbar/commit/f5d34e1b84d243e4b202b4836ed1b2aab274ab05))
* make analytics reliable and count versions in use ([#85](https://github.com/nateships/sleepbar/issues/85)) ([754eece](https://github.com/nateships/sleepbar/commit/754eece32c949724b735fc413ffbfd4f1d8b6963))
* show the changelog in the update window ([#83](https://github.com/nateships/sleepbar/issues/83)) ([2601336](https://github.com/nateships/sleepbar/commit/2601336f799f48a330fb879c073f003f3a9a3ef5))

## [1.6.0](https://github.com/nateships/sleepbar/compare/v1.5.1...v1.6.0) (2026-12-29)


### Features

* control the sleep timer with Shortcuts ([#74](https://github.com/nateships/sleepbar/issues/74)) ([3a7e0dc](https://github.com/nateships/sleepbar/commit/3a7e0dc6fdac4b7399d35ec0fefb13645543c563))
* start the sleep timer on a bedtime schedule ([#73](https://github.com/nateships/sleepbar/issues/73)) ([c156a6d](https://github.com/nateships/sleepbar/commit/c156a6df9b66912e8b05d0f57a7372c4a2d15ae5))


### Bug Fixes

* correct the privacy policy for update checks and analytics ([#78](https://github.com/nateships/sleepbar/issues/78)) ([c36c44f](https://github.com/nateships/sleepbar/commit/c36c44fdaa4ad5e13f2c9088521c7be96c7fb6c3))
* repair automatic updates, media timers and license handling ([#75](https://github.com/nateships/sleepbar/issues/75)) ([2b0332b](https://github.com/nateships/sleepbar/commit/2b0332b534bfa02b5f1febdd0a35845290a9ab63))

## [1.5.1](https://github.com/nateships/sleepbar/compare/v1.5.0...v1.5.1) (2026-12-29)


### Bug Fixes

* move the website to sleepbar.nateships.dev and read updates from GitHub ([#71](https://github.com/nateships/sleepbar/issues/71)) ([149ef1d](https://github.com/nateships/sleepbar/commit/149ef1db83fc60f75921607fd0257fcf3148f7cd))

## [1.5.0](https://github.com/nateships/sleepbar/compare/v1.4.0...v1.5.0) (2026-12-29)


### Features

* redesign SleepBar’s menu bar controls and website ([#58](https://github.com/nateships/sleepbar/issues/58)) ([75db9e4](https://github.com/nateships/sleepbar/commit/75db9e4964ccd7ccd8a951ee6d846b82eb98f152))


### Bug Fixes

* **deps:** update dependency sparkle-project/sparkle to v2.11.0 ([#49](https://github.com/nateships/sleepbar/issues/49)) ([d4e99c3](https://github.com/nateships/sleepbar/commit/d4e99c30a5f8d978e590618538b6d11c27caa19f))
* **deps:** update dependency sparkle-project/sparkle to v2.11.1 ([#56](https://github.com/nateships/sleepbar/issues/56)) ([b874c84](https://github.com/nateships/sleepbar/commit/b874c848027a4d012e42798b20a899af465c92cb))

## [1.4.0](https://github.com/nateships/sleepbar/compare/v1.3.1...v1.4.0) (2026-11-18)


### Features

* move license checks to Dodo Payments ([#36](https://github.com/nateships/sleepbar/issues/36)) ([b2a6296](https://github.com/nateships/sleepbar/commit/b2a62964b6ceb7f5dd55e31d8a6e3db4fcbae7b8))

## [1.3.1](https://github.com/nateships/sleepbar/compare/v1.3.0...v1.3.1) (2026-10-25)


### Bug Fixes

* end the trial after 7 days even if SleepBar is never restarted ([70618d6](https://github.com/nateships/sleepbar/commit/70618d6f37e7c64f593cc5c713b583acf6569087))

## [1.3.0](https://github.com/nateships/sleepbar/compare/v1.2.0...v1.3.0) (2026-09-20)


### Features

* sleep when the current media item ends ([95c788a](https://github.com/nateships/sleepbar/commit/95c788abc3ac431eb628d5d7190f0ba8fdb78764))


### Bug Fixes

* keep the provisioning profile off Swift package targets ([833deea](https://github.com/nateships/sleepbar/commit/833deeac36bcecb34470998fda56ad1f99ff61ad))

## [1.2.0] - 09-13-2026

#### Added
- **Open at Login**: New toggle in the menu to start SleepBar automatically when you log in

#### Bug Fixes
- Custom timer values are remembered as you type them

#### Updated
- Updated Sparkle auto-update framework to 2.9.6

#### Under the Hood
- The app is notarized and stapled on its own, so first launch and Sparkle updates verify offline

## [1.1.0] - 03-08-2026

#### Added
- **Anonymous Analytics**: Opt-out usage analytics via Apple's iCloud (CloudKit) to help improve SleepBar — no personal data collected
- **License Self-Service**: Manage your license directly from the About window — activate, deactivate, or purchase
- **Privacy Policy**: Published at [sleepbar.app/privacy](https://sleepbar.app/privacy)

#### Improved
- **About Window**: Now appears above other windows and dismisses the menu bar popover when opened
- **License Validation**: Improved reliability of license validation, especially on unreliable network connections
- **Drive Ejection**: Improved reliability of external drive ejection before system sleep

#### Bug Fixes
- Fixed extra spacing in the settings area of the main menu
- Fixed "Sleep Now" from the pre-sleep alert incorrectly logging as a timer cancellation

#### Under the Hood
- Added unit test suite covering timer logic, license management, and input validation
- General code quality and stability improvements

## [1.0.6] - 02-26-2026

#### Bug Fixes
- **License Validation**: Fixed an issue where a valid license could show as an expired trial after a few days if a background re-validation encountered a network error

#### Updated
- Updated Sparkle auto-update framework to 2.9.0

## [1.0.5] - 11-25-2025

#### Added
- **Sleep Now Button**: Bypass the countdown and sleep immediately from the pre-sleep alert
- **Movable Alert Window**: Drag the pre-sleep alert window anywhere on screen
- **Remember Last Settings**: App now remembers your last used timer settings, sleep mode, and custom timer inputs

#### Improved
- **Redesigned Pre-Sleep Alert**: Larger, more colorful buttons with icons for better visibility
- Blue snooze buttons, orange Sleep Now, and red Cancel for clear visual hierarchy

## [1.0.4] - 11-20-2025

#### Added
- **Configurable Pre-Sleep Alert**: Customize when you receive the warning before sleep
- **Toggle Alert On/Off**: Option to enable or disable pre-sleep alerts entirely

## [1.0.3] - 11-05-2025

#### Added
- Eject removable drives before sleeping when selecting system sleep. Thanks /u/snarky_one

## [1.0.2] - 11-04-2025

#### Bug Fixes
- Fix target time not updating properly

## [1.0.1] - 11-03-2025

### 🎉 Initial Release

#### Added
- Quick timer presets (15, 30, 60, 120 minutes)
- Custom duration timer with hours and minutes
- Schedule sleep at a specific time
- Choose between system sleep or display-only sleep
- Pre-sleep warning notification (1 minute before timer expires)
- Option to cancel or snooze timer from warning popup
- Beautiful liquid glass design following Apple's guidelines
- Menu bar integration with active timer display
- Automatic updates via Sparkle framework
- 7-day free trial
- License activation via Lemon Squeezy

---

## Future Releases

Have a feature request? [Open an issue](https://github.com/nateships/sleepbar/issues) or email [hi@nateships.dev](mailto:hi@nateships.dev)!

---

[1.0.0]: https://github.com/nateships/sleepbar/releases/tag/v1.0.0
