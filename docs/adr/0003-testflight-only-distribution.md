# TestFlight is the only distribution channel

Status: accepted

Playbox is distributed through TestFlight only. The `ios-testflight` Codemagic workflow and the local `tool/build_testflight.sh` path using `ios/ExportOptions.plist` are the only ways to produce a distributable IPA, promotion to the public App Store is done manually in App Store Connect, and there is no second Ad Hoc distribution channel, local Ad Hoc build script, Ad Hoc export-options file, or tag-triggered automatic distribution. A `vX.Y.Z` tag created by release-please now publishes a GitHub Release only.

An earlier, unrecorded decision kept a local Ad Hoc distribution path alongside TestFlight. That path existed because children under 13 cannot use TestFlight: a child Apple ID and Screen Time restrictions could block TestFlight installs, so Ad Hoc builds distributed through a third-party App Distribution service, with a service-account key fetched from 1Password in CI, were kept as a direct-install fallback for a family iPad. The reasoning was sound for the audience, but the channel was never justified by the app itself — Playbox has no SDK or service dependency for that channel, it only added a second signing configuration, a credential held in a password vault, a 1Password fetch step in CI, and a second install flow to document. No prior ADR recorded that decision, so this ADR supersedes it in practice rather than superseding a recorded ADR.

We are reversing that decision because the cost of a second channel, still pending manual deprovisioning, now outweighs the fallback it provided. Maintaining two signing paths and a service-account credential for one family device risks stale builds and leaked keys for little gain, and the fallback can be reintroduced deliberately if a real need for it returns, rather than kept by default. TestFlight internal testing already installs immediately for Apple-ID holders who can use it, and the public App Store release is the intended home for child devices once the App Store record is complete.

Consequences: tag pushes no longer auto-distribute, TestFlight builds remain manually triggered, and iPads whose Apple IDs cannot use TestFlight lose the direct-install path until the App Store release. The external remnants of the removed channel must be deprovisioned by hand; deleting the repository workflow does not revoke them:

- (a) Delete the Codemagic `one-password` environment group, including its `OP_SERVICE_ACCOUNT_TOKEN` variable.
- (b) Delete the 1Password item holding the `playbox-ajh` service-account key.
- (c) Revoke the service account's App Distribution Admin role.
- (d) Delete the `playbox-ajh` project itself, along with any device profiles registered only for Ad Hoc builds.

Keep the GitHub `OP_SERVICE_ACCOUNT_TOKEN` secret and its underlying 1Password service-account token untouched — that token may be the same underlying token copied into the Codemagic group, and release-please uses it to fetch the 1Password `release-please` item, so losing it would break releases.
Deleting the Codemagic variable does not require revoking the underlying token; whether a distinct token ever existed is left for the manual deprovisioning work to determine.
