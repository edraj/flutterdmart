# Dart client for Dmart

The Dmart client for Flutter apps, on dio. Security keys and passkeys go
through the device's own passkey API (the `passkeys` plugin).

## APIs

Properties:
* `String dmartServerUrl` - The base URL of the Dmart instance.
* `String token` - The token to be used for authentication.
* `String? deviceId` - This device's id (null until set), sent as `X-DeviceId` on `login` when the request has none. dmart >= 1.7.2 requires a device id for mobile sign-in.

Methods:
* `void initDmart({Dio? dio, BaseOptions? dioConfig, Iterable<Interceptor> interceptors = const [], bool isDioVerbose = false, String? deviceId})` - Initializes the Dio networking instance.
* * if `dio` is set:
* * * `dioConfig` will not take effect.
* * * `isDioVerbose` will still extend the interceptor.
* * * `interceptors` will still extend the interceptor.
* `Future<dynamic> getManifest()` - Retrieves the Dmart manifest.
* `Future<dynamic> getSettings()` - Retrieves the Dmart settings.
* `Future<(ClientConfig?, Error?)> getClientConfig()` - Reads `/public/client-config` (dmart >= 1.6.12): code length, resend wait, upload and query limits, password and username rules. No token needed.
* `Future<(LoginResponse?, Error?)> login(LoginRequest loginRequest)` - Authenticates a user and returns login information. An error with code `DmartErrorCode.otpNeeded` (115) means: send the same login again with the code dmart sent (`LoginRequest.withPasswordAndOTP`). `DmartErrorCode.userIsntVerified` (11) means the email or phone used is not proven yet.
* `Future<(CreateUserResponse?, Error?)> createUser(CreateUserRequest createUserRequest)` - Creates a new user.
* `Future<(ApiResponse?, Error?)> logout()` - Logs the user out.
* `Future<(ApiResponse?, Error?)> otpRequest(SendOTPRequest request)` - Requests an OTP. `purpose` (see `OtpPurpose`: `login`, `reset`, `register`, `verify-contact`) decides what the code can be redeemed for.
* `Future<(ApiResponse?, Error?)> passwordResetConfirm(PasswordResetConfirmRequest request)` - Sets a new password with an OTP requested for `OtpPurpose.reset`.
* `Future<(ApiResponse?, Error?)> verifyContact(VerifyContactRequest request)` - Confirms (or changes to) an email/msisdn with an OTP requested for `OtpPurpose.verifyContact`. Requires a token.
* Deprecated, kept for compatibility and routed to the endpoints above (dmart >= 1.4.0 removed the old routes):
* * `otpRequestLogin(SendOTPRequest request)` - same as `otpRequest` with `OtpPurpose.login`.
* * `passwordResetRequest(PasswordResetRequest request)` - same as `otpRequest` with `OtpPurpose.reset`.
* * `confirmOTP(ConfirmOTPRequest request)` - same as `verifyContact`.
* `Future<(ApiResponse?, Error?)> validatePassword(String password)` - Validates the user's password.
* `Future<(ProfileResponse?, Error?)> getProfile()` - Retrieves the current user's profile.
* `Future<(Map<String, Permission>?, Error?)> getPermissions()` - Retrieves the current user's permission map from `/user/permissions` (or the profile's copy on a server without that route).
* `Future<(ProfileResponse?, Error?)> updateProfile(ActionRequestRecord profile)` - Updates the user's profile.
* `Future<(ApiQueryResponse?, Error?)> query(QueryRequest query, {String scope = "managed"})` -  Executes a query against the Dmart backend.
* `Future<(SemanticSearchResponse?, Error?)> semanticSearch(SemanticSearchRequest request)` - Searches by meaning (`POST /managed/semantic-search`; the server needs pgvector and an embedding provider). `SemanticSearchMode.hybrid` (csdmart 1.7.14+) adds the word search and needs `spaceName`; `search` takes `@field:value` selectors every hit must meet, and `facets` up to 10 fields whose values are counted over the matched entries (both csdmart 1.8.8+).
* `Future<(ActionResponse?, Error?)> execute({required String spaceName, required String subpath, required String shortname, Map<String, dynamic> params = const {}, int? limit, int? offset, String scope = "managed"})` - Runs a query saved in Dmart; `params` fill its `$name` placeholders.
* `Future<(Map<String, dynamic>?, Error?)> append({required String spaceName, required String subpath, required String shortname, required ResourceType resourceType, List<dynamic>? lines, List<List<dynamic>>? rows})` - Adds lines to a jsonl attachment or rows to a csv one (csdmart 1.8.3+).
* `Future<(ActionResponse?, Error?)> request(ActionRequest action)` -  Performs an action on the Dmart system.
* `Future<(ResponseEntry?, Error?)> retrieveEntry(RetrieveEntryRequest request, {String scope = "managed"})` -  Fetches a specific entry from Dmart.
* `Future<(ApiQueryResponse?, Error?)> getSpaces()` - Retrieves a list of spaces.
* `Future<dynamic> getPayload(GetPayloadRequest request)` - Retrieves payload data.
* `Future<(ApiQueryResponse?, Error?)> progressTicket(ProgressTicketRequest request)` - Updates a progress ticket.
* `Future<(Response?, Error?)> createAttachment({required String shortname, required String entitySubpath, required File payloadFile, required String spaceName, bool isActive = true, String resourceType = "media"})` - Uploads an attachment.
* `Future<(ActionResponse?, Error?)> submit(String spaceName, String schemaShortname, String subpath, Map<String, dynamic> record)` - Submits a record (log/feedback) to Dmart.
* `String getAttachmentUrl(String resourceType, String spaceName, String subpath, String parentShortname, String shortname, String ext)` - Constructs an attachment URL.
* `String getMediaTypeFromDmartContentType(DmartContentType.ContentType contentType)` - Returns the media type from a Dmart content type.

## Basic Usage

* Always initialize the Dmart instance before using it.

```dart
Dmart.initDmart();
// Or with dio verbose for debugging purposes
Dmart.initDmart(isDioVerbose: true);
```

* Getting manifests and settings

```dart
// Get manifests
var (respManifests, _) = await Dmart.getManifest();
// Get settings
var (respSettings, _) = await Dmart.getSettings();
```

* User creation

```dart
final CreateUserAttributes createUserAttributes = CreateUserAttributes(
    displayname: Displayname(en: 'test'),
    email: 'jimmy@example.com',
    // The code sent by Dmart.otpRequest(SendOTPRequest(email: ..., purpose: OtpPurpose.register)).
    emailOTP: '123456',
    password: '@Jimmy123_',
);
var (responseCreateUser, error) = await Dmart.createUser(CreateUserRequest(
    shortname: 'jimmy',
    attributes: createUserAttributes,
));
```

* User login

```dart
// By using shortname and password
var (responseLogin, _) = await Dmart.login(
  LoginRequest(shortname: 'jimmy', password: '@Jimmy123_'),
);

// By using email or msisdn instead of shortname
LoginRequest.withEmail
LoginRequest.withMsisdn

// By passing directly a token
Dmart.token = 'xxx.yyy.zzz';
```

* Security keys, passkeys and authenticator apps (dmart >= 1.8.1)

An account with a security key or an authenticator app answers its password
with `DmartErrorCode.otpNeeded` (115), and `error.secondFactor` says what it
needs. Keys go through the device's own passkey API, `PlatformPasskeys` (the
`passkeys` plugin): Android's Credential Manager, iOS's and macOS's
AuthenticationServices, Windows Hello, or the browser's WebAuthn. It offers
security keys over USB and NFC as well as the device's passkeys. A
`PasskeyDevice` passed as `device:` stands in for it, in tests or for another
plugin.

```dart
// The password, then the key.
var (signedIn, error) = await Dmart.loginWithSecurityKey(
  LoginRequest(shortname: 'jimmy', password: '@Jimmy123_'));

// An authenticator app's code.
if (error?.secondFactor?.wantsAppCode ?? false) {
  (signedIn, error) = await Dmart.login(LoginRequest.withSecondFactor(
    shortname: 'jimmy', password: '@Jimmy123_', totp: codeFromTheApp));
}

// Key-only sign-in, for an account that turned it on.
(signedIn, error) = await Dmart.loginWithKeyAlone(shortname: 'jimmy');
```

A phone offers an app the keys of a domain only when the domain names the
app: list it in the server's `WEBAUTHN_ANDROID_APPS` (package and signing
certificate's SHA-256) or `WEBAUTHN_IOS_APPS` (`TEAMID.bundle.id`), and give
the iOS app the `webcredentials:` associated domain. The `passkeys` plugin's
README has the rest of each platform's setup (Android's minimum SDK, iOS's
entitlement). The signed-in account's
factors: `getSecondFactors`, `securityKeyProof`, `addSecurityKey`,
`removeSecurityKey`, `newRecoveryCodes`, `setKeyOnly`, `totpBegin`,
`totpConfirm`, `totpRemove`.

* Get user profile

```dart
var (respProfile, _) = await Dmart.getProfile();
```

* Update user profile

```dart
var (respProfile, _) = await Dmart.updateProfile(
    ActionRequestRecord(
        shortname: 'dmart',
        resourceType: ResourceType.user,
        subpath: 'users',
        attributes: {'language': 'kurdish'},
    ),
);
```

* Get all spaces

```dart
var (respSpaces, _) = await Dmart.getSpaces();
```

* Create a space

```dart
ActionRequest createSpaceActionRequest = ActionRequest(
    spaceName: 'my_space',
    requestType: RequestType.create,
    records: [
      ActionRequestRecord(
        resourceType: ResourceType.space,
        shortname: 'my_space',
        subpath: '/',
        attributes: {
          'displayname': {'en': 'Space'},
          'shortname': 'space',
        },
      ),
    ]);

var (respCreateSpace, _) = await Dmart.createSpace(createSpaceActionRequest);
```

* Querying a subpath

```dart
var (respQuery, _) = await Dmart.query(
    QueryRequest(
        queryType: QueryType.subpath,
        spaceName: 'management',
        subpath: 'users',
        retrieveJsonPayload: true,
    ),
);
for (var record in respQuery?.records ?? []) {
  print(record.shortname);
}
```

*Retrieve entry
```dart
var (respEntry, _) = await Dmart.retrieveEntry(
  RetrieveEntryRequest(
      resourceType: ResourceType.user,
      spaceName: 'management',
      subpath: 'users',
      shortname: 'jimmy',
      retrieveJsonPayload: true,
  )
);
```

* Get entry payload

```dart
var (respEntryPayload, _) = await Dmart.getPayload(GetPayloadRequest(
  resourceType: ResourceType.content,
  spaceName: 'myspace',
  subpath: 'mysubpath',
  shortname: 'myentry'
));
```

* Content creation

```dart
// folder creation
ActionRequestRecord actionRequestRecord = ActionRequestRecord(
  resourceType: ResourceType.folder,
  subpath: '/',
  shortname: 'my_subpath',
  attributes: subpathAttributes,
);
ActionRequest action = ActionRequest(
  spaceName: 'my_space',
  requestType: RequestType.create,
  records: [actionRequestRecord],
);
var (respRequestFolder, err) = await Dmart.request(action);

// content creation
ActionRequestRecord actionRequestRecord = ActionRequestRecord(
    resourceType: ResourceType.content,
    subpath: 'my_subpath',
    shortname: 'my_content',
    attributes: {
        "is_active": true,
        "relationships": [],
        "payload": {
            "content_type": "json",
            "schema_shortname": null,
            "body": {
              "isAlive": true
            }
        }
    },
);
ActionRequest action = ActionRequest(
    spaceName: 'my_space',
    requestType: RequestType.create,
    records: [actionRequestRecord],
);
var (respRequestContent, err) = await Dmart.request(action);

// attachment creation
ActionRequestRecord actionRequestRecord = ActionRequestRecord(
    resourceType: ResourceType.json,
    subpath: 'my_subpath/my_content',
    shortname: 'auto',
    attributes: {
        "is_active": true,
        "payload": {
            "content_type": "json",
            "schema_shortname": null,
            "body": {
                "attachmentName": "my attachment",
                "isImportant": "very important"
            }
        }
    },
);
ActionRequest action = ActionRequest(
    spaceName: 'my_space',
    requestType: RequestType.create,
    records: [actionRequestRecord],
);
var (respRequestAttachment, err) = await Dmart.request(action);
```

* Progress a ticket

```dart
var (respProgression, _) = await Dmart.progressTicket(
  ProgressTicketRequest(
    spaceName: "myspace",
    subpath: "test",
    shortname: "myticket",
    action: "rejected",
  )
);
```

* Create attachment

```dart
File img = File("/path/to/myimg.jpg");
var (respAttachmentCreation, _) = await Dmart.createAttachment(
    spaceName: "myspace",
    entitySubpath: "mysubpath",
    entityShortname: "myshortname",
    attachmentShortname: "auto",
    attachmentBinary: img,
);
```

* Get attachment url
```dart
String attachmentURL = await Dmart.getAttachmentUrl(
    spaceName: "myspace",
    entitySubpath: "mysubpath",
    entityShortname: "myshortname",
    attachmentShortname: "myAttachment",
);
```

* Submit an entry
```dart
var (respSubmitEntry, _) = await Dmart.submit(
    "applications",
    "log",
    "logs",
    {
      "shortname": "myentry",
      "resource_type": ResourceType.content.name,
      "state": "awesome entry it is !"
    },
);
```

* Logout

```dart
var (respLogout, _) = await Dmart.logout();
```

