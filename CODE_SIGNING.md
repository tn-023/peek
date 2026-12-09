# Code signing policy

**Status:** peek has applied for free code signing through the open source program of the [SignPath Foundation](https://signpath.org). Until the application is approved, releases are not signed. Once approved, Windows releases will be signed as follows:

> Free code signing provided by [SignPath.io](https://about.signpath.io), certificate by [SignPath Foundation](https://signpath.org).

## What is signed

- Only `peek.exe`, built from the source code in this repository by the release workflow ([`.github/workflows/release.yml`](.github/workflows/release.yml)) on GitHub-hosted runners.
- The ZIP file and the SHA-256 checksum of a release are created from the signed `peek.exe`.
- No third-party binaries are signed. The libraries peek uses (SQLite, libwebp, libavif with dav1d, stb) are open source, built from source by vcpkg in the same workflow and linked statically. Their license notices are listed in `THIRD-PARTY.txt` in every release.
- Each signed release has the product name "peek" and the version of the release in its file properties.

## Team roles

| Role | Members |
| --- | --- |
| Committers and reviewers | [tn-023](https://github.com/tn-023) (sole maintainer) |
| Approvers | [tn-023](https://github.com/tn-023) |

- peek does not accept outside contributions (see the README). All changes are committed by the maintainer. Changes are developed with the help of an AI coding assistant (Claude by Anthropic) and reviewed by the maintainer before they are committed.
- Every signing request is approved manually by the approver.
- All team members use multi-factor authentication for GitHub and SignPath.

## Privacy policy

This program will not transfer any information to other networked systems unless specifically requested by the user or the person installing or operating it.

peek has no network functions of its own. It does not check for updates, send usage statistics or load online content. A web page is only opened in the browser when the user explicitly chooses to, for example when clicking the location of a photo with the setting "Open in OpenStreetMap".

## Changes to the system

- peek is portable: there is no installer. Settings, index and thumbnails are stored in `%LOCALAPPDATA%\peek`, or in `peek-data\` next to the EXE with an empty file `peek.portable`.
- peek writes to the registry only when the user registers image file types in the settings ("Default app for images", current user only). Unchecking all file types removes these entries again.
- The taskbar jump list (collections) is maintained through the Windows jump list API.

## Verifying a signed release

In PowerShell:

```powershell
Get-AuthenticodeSignature .\peek.exe | Format-List Status, SignerCertificate
```

The status should be `Valid` and the publisher `SignPath Foundation`.

---

## Deutsch (Kurzfassung)

peek hat sich beim Open-Source-Programm der SignPath Foundation um kostenloses Code-Signing beworben. Bis zur Zusage sind Releases nicht signiert. Danach wird nur die `peek.exe` signiert, die der Release-Workflow aus dem Quellcode dieses Repositorys auf Rechnern von GitHub baut; als Herausgeber steht dann „SignPath Foundation“ in der Signatur. Jede Signatur gibt der Maintainer [tn-023](https://github.com/tn-023) einzeln frei. peek überträgt keine Daten an andere Systeme, außer der Nutzer verlangt es ausdrücklich (z. B. Aufnahmeort in OpenStreetMap öffnen).
