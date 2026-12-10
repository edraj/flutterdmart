## 3.5.0
**Compatibility:** for csdmart 1.9.0 and later. With an earlier server, a translation keeps only `en`, `ar` and `ku`, and `revision` is null.

### Added
- **Translations in every language csdmart knows.** `Translation`, `Displayname` and `Description` keep the languages other than `en`, `ar` and `ku` in `others`, by code, and write them back; `Translation['fr']` reads any of them. `languageCodes` lists the 28 codes csdmart 1.9.0 knows: `en`, `ar`, `ku`, `fr`, `tr`, `de`, `es`, `it`, `pt`, `nl`, `ru`, `uk`, `pl`, `el`, `sv`, `zh`, `ja`, `ko`, `hi`, `ur`, `bn`, `id`, `ms`, `fa`, `he`, `hy`, `az` and `syr`. csdmart 1.9.0 refuses any other key on `/managed/request`, `/user/create` and `/user/profile`.
- **`Language`** gains the 23 new ones, by name (`german`, `spanish`, ..., `syriac`). A profile whose language was one of them failed to parse before. An app that `switch`es over `Language` without a `default` needs cases for them.
- **`revision`** on `ResponseEntry` and `ResponseRecordAttributes`: the record's revision. Send it back as `attributes['revision']` on an update, patch or delete, and that record fails with `CONFLICT` (409, inside the request's 430) when it has changed since.

## 3.4.0
**Compatibility:** semantic search needs a csdmart with pgvector and an embedding provider set up; `SemanticSearchMode.hybrid` needs 1.7.14+, `search` and `facets` 1.8.8+. Nothing existing changes.

### Added
- **`Dmart.semanticSearch(SemanticSearchRequest)`** searches by meaning through `POST /managed/semantic-search`. The request takes `query`, and optionally `spaceName`, `subpath`, `resourceTypes`, `limit`, `mode` (`SemanticSearchMode.vector` or `.hybrid`), `search` (`@field:value` selectors every hit must meet) and `facets` (fields to count). `SemanticSearchResponse` carries the hits (`SemanticSearchHit`: `similarity`, `uri`, `spaceName`, `foundBy`, and the raw `attributes`), `returned`, `matched`, and `facets` as `{field: [FacetCount(value, count)]}`.

## 3.3.0
**Compatibility:** `kind` needs csdmart >= 1.8.2; the rest is unchanged, and calls without it work as before.

### Added
- **`Dmart.addSecurityKey(proof, kind:)`:** `kind` is `KeyKind.securityKey` or `KeyKind.passkey`, sent as dmart's `?kind=`: the kind of key the device offers first. Left out, nothing changes.

## 3.2.0
**Compatibility:** unchanged. `execute` calls the `excute` route, which both the Python server and csdmart answer.

### Added
- **`Dmart.execute(spaceName:, subpath:, shortname:, params:, limit:, offset:, scope:)`** runs a query saved in Dmart (a `query`, `report` or `api` entry) and answers its records as `query` does. The saved query keeps its filters and its order; `params` fill the `$name` placeholders in its search, and `limit` and `offset` replace its paging. `scope: "public"` runs it anonymously, where the server answers every failure with the same 404 "task not found"; `scope: "managed"` reports the real error.

## 3.1.0
**Compatibility:** `append` needs csdmart >= 1.8.3; the rest is unchanged.

### Added
- **`Dmart.append(spaceName:, subpath:, shortname:, resourceType:, lines: | rows:)`** adds lines (JSON values, one per line) to a jsonl attachment, or rows (lists of cells, as many as the header has columns) to a csv one, at its end. It answers the record's attributes: `appended`, the file's new `length` in bytes and its `checksum`. `RequestType.append` comes with it; an app that `switch`es over `RequestType` without a `default` needs a case for it.

## 3.0.1
**Compatibility:** a Flutter package now: it needs the Flutter SDK (>= 3.41, Dart >= 3.11), for the device's passkey API. The second-factor calls need csdmart >= 1.8.1; the rest is unchanged.

### Added
- **Second factors at sign-in:** `LoginRequest.withSecondFactor` carries a security key's answer (`webauthn`), an authenticator app's code (`totp`) or a `recoveryCode`. `Error.secondFactor` reads the step an `otpNeeded` (115) or `secondFactorRequired` (116) answer asks for.
- **Keys through the device's own passkey API:** `PlatformPasskeys`, on the `passkeys` plugin, is Android's Credential Manager, iOS's and macOS's AuthenticationServices, Windows Hello, or the browser's WebAuthn, and offers security keys over USB and NFC as well as passkeys. It's the default; `PasskeyDevice` stands in for it in tests or for another plugin. `loginWithSecurityKey` does the password and the key; `loginWithKeyAlone` is key-only sign-in; `addSecurityKey` adds a key.
- **The account's factors:** `getSecondFactors`, `securityKeyProof`, `removeSecurityKey`, `newRecoveryCodes`, `setKeyOnly`, and an authenticator app's `totpBegin`, `totpConfirm` and `totpRemove`.
- **`DmartErrorCode`** gains `secondFactorRequired` (116) and `secondFactorInvalid` (117), as pydmart and tsdmart do.

## 3.0.0
**Compatibility:** works with csdmart 1.8.0 and earlier. The enums gain members, so an app that `switch`es over `ResourceType`, `ActionType` or `ContentType` without a `default` needs cases for them.

### Fixed
- A response no longer fails to parse when it holds a type this package doesn't know.
  - Resource types, actions and content types were read with `.values.byName`, which throws on an unfamiliar name. So one reply, lock, data asset or integration record failed a whole query, and one `assign`, `lock` or `unlock` grant failed a whole profile.
  - `ResourceType.fromWire` now reads a type this package doesn't know yet as `ResourceType.unknown`.
  - A permission leaves out an action it doesn't know.
  - `ContentType.get` reads an unknown content type as `binary`.
- Resource types go out under dmart's names. Requests and URLs used the Dart name, so `pluginWrapper` reached dmart as `pluginWrapper` instead of `plugin_wrapper`. `ResourceType.wire` carries dmart's name.

### Added
- `ResourceType`: `csv`, `jsonl`, `parquet`, `sqlite`, `dataAsset` (`data_asset`), `lock`, `log`, `reply`, `share` and `integration` (csdmart 1.8.0), plus `unknown`.
- `ActionType`: `assign`, `lock` and `unlock`, and `ActionType.tryParse`.
- `ContentType`: `comment`, `reaction` and `opaque`.

## 2.14.0
**Compatibility:** Requires csdmart ≥ 1.6.12 (getClientConfig needs it; getPermissions falls back to the profile and the rest works on older servers). Top-level `shortname` on sign-up and the username rule in client config need ≥ 1.7.9. Aligned with csdmart 1.7.10.

### Added
- `getClientConfig()` and `ClientConfig` read `GET /public/client-config`: code length and resend wait, upload and query limits, and the password and username rules with their hints. No sign-in is needed.
- `DmartErrorCode`: dmart's error codes as constants, the same 19 pydmart and tsdmart carry under the same name, among them `otpNeeded` (115), `otpInvalid` (307), `otpExpired` (308), `userIsntVerified` (11), `userAccountLocked` (110), `conflict` (409), `invalidTicketStatus` (300), `passwordResetError` (102), `invalidData` (402), `notAllowed` (401), `passwordHashingBusy` (503) and `requestTimeout` (504).
- `LoginRequest.withPasswordAndOTP` for the second step of a sign-in that answered `OTP_NEEDED` (115). Admins always sign in this way, and since dmart 1.7.2 so does a mobile account's first sign-in from a device.
- `Dmart.deviceId` (also `initDmart(deviceId:)`) is sent as `X-DeviceId` on `login` when the request has no `deviceID` of its own. dmart ≥ 1.7.2 refuses a mobile sign-in without a device id.
- `VerifyContactRequest.password` and `currentCode` (`current_code`). Changing an address needs one of them: the password on an account that has one, otherwise a code sent to the existing address.
- `UserType.admin` and `ContentType.binary`. Until now an admin's sign-in failed to parse.
- `ProfileResponseRecordAttributes.mailbox`, `mailAliases` and `services`.
- Query `attributes.totalIsLowerBound` (`total_is_lower_bound`), which is set when `total` is the server's cap rather than the exact count.

### Changed
- `createUser` sends only fields dmart's `/user/create` reads: the top-level `shortname` plus `displayname`, `email`, `msisdn`, `password`, `language`, `email_otp` and `msisdn_otp`. (dmart also accepts `description`, `tags` and a `payload` on sign-up, which `CreateUserAttributes` does not carry yet.) The `subpath` and `resource_type` wrapper fields are gone. On the attributes, `invitation`, `profilePicUrl`, `roles`, `groups`, `firebaseToken`, `deviceID`, `isEmailVerified`, `isMsisdnVerified` and `forcePasswordChange` are deprecated and no longer sent, and `is_active` is no longer sent either. dmart never applied any of them on self-registration. `invitation` is now optional.
- Documented, on `login`, `createUser`, `updateProfile` and `verifyContact`: the `OTP_NEEDED` two-step; `USER_ISNT_VERIFIED` (11) for a password sign-in naming an unproven address (dmart ≥ 1.7.10); the registration codes, which dmart ≥ 1.7.10 always requires when registration is open; and `old_password` for a password change.
- `QueryRequest.validateSchema` is deprecated, because dmart ≥ 1.5.0 ignores it. A null `limit` gets the server's default.

### Fixed
- `attach` posted to `/attach/{space}`, a route dmart doesn't have. It now posts to `/public/attach/{space}`, and it no longer requires a token, since the route is anonymous.

### Removed
- `userReset`. dmart dropped `/user/reset`, so the call always failed against csdmart.

## 2.13.0
- Add `getPermissions`, which reads the caller's permission map from `/user/permissions`. dmart deprecates the copy in `/user/profile`, the heaviest part of that response, in favour of this route. A server without the route answers `INVALID_ROUTE` (230, HTTP 422); that answer, or a bare 404, is answered from the profile's map.
- `getProfile` no longer fails on a profile without `permissions`; `ProfileResponseRecordAttributes.permissions` is then empty. Until now a server that left the map out made every `getProfile` call throw.
- Add `Permission.mapFromJson`.

## 2.12.0
- Use the OTP routes of dmart >= 1.4.0, which removed `/user/otp-request-login`, `/user/password-reset-request` and `/user/otp-confirm`:
  - `otpRequestLogin` and `passwordResetRequest` now call `/user/otp-request` with purpose `login` / `reset`.
  - `confirmOTP` now calls `/user/verify-contact`.
  - All three are deprecated in favour of `otpRequest` and `verifyContact`.
- Add `passwordResetConfirm` (`/user/password-reset-confirm`) and `PasswordResetConfirmRequest`.
- Add `OtpPurpose` constants.
- Export `VerifyContactRequest`, which `verifyContact` takes but the package did not export.
- `otpRequest` sends the token for `verify-contact`; `verifyContact` no longer sends null fields.

## 2.8.0
- Relicense under LGPL-3.0-or-later
- Upgrade dependencies to latest (dio 5.11, lints 6, test 1.31) to pick up CVE fixes
- Raise minimum Dart SDK to ^3.8.0 (required by lints 6)

## 1.1.0
- add update profile

## 1.0.10+2
- formated code
- upgrading deps

## 1.0.9
- Implementing dmart features up to dmart@1.3.5+
- Extending ResourceType: +reaction
- Extending QueryType: +update, +delete
- Extending dmart init to allow dio configuration.
- remove deprecated feature `branch`.

## 1.0.7

- Implementing dmart features up to dmart@1.1.12

## 1.0.0

- Initial version.
