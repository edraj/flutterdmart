import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dmart/dmart.dart';
import 'package:dmart/src/enums/content_type.dart' as DmartContentType;
import 'package:dmart/src/exceptions.dart';
import 'package:dmart/src/extensions/map_extension.dart';
import 'package:http_parser/http_parser.dart';

/// Dmart class that has all the methods to interact with the Dmart server.
class Dmart {
  /// The base url of the Dmart server.
  static String dmartServerUrl = "localhost:8282";

  /// The token that is used for authentication.
  static String? token;

  /// This device's id, sent as the `X-DeviceId` header on [login] when the
  /// [LoginRequest] carries no `deviceID` of its own (the body value wins).
  ///
  /// dmart >= 1.7.2 refuses a mobile account's sign-in without a device id
  /// (`INVALID_DATA`, [DmartErrorCode.invalidData]). Set it once, through
  /// [initDmart] or directly, with a value that stays the same for the
  /// install. dmart >= 1.7.3 reads the header; older servers only the body.
  static String? deviceId;

  /// The instance of the Dio class.
  static Dio? _dioInstance;

  /// The instance of the Dio class.
  static Dio get _dio {
    if (_dioInstance == null) {
      throw DmartException(
        DmartExceptionEnum.NOT_INITIALIZED,
        DmartExceptionMessages.messages[DmartExceptionEnum.NOT_INITIALIZED]!,
      );
    }
    return _dioInstance!;
  }

  static final Map<String, dynamic> headers = {"content-type": "application/json"};

  static Error _returnExceptionError(DioException e) {
    if (e.response?.data?["error"] != null) {
      return Error.fromJson(e.response?.data["error"]);
    }

    return Error(type: 'unknown', code: 0, info: [], message: e.message ?? e.error.toString());
  }

  static void _isTokenNull() {
    if (token == null) {
      throw DmartException(
        DmartExceptionEnum.NOT_VALID_TOKEN,
        DmartExceptionMessages.messages[DmartExceptionEnum.NOT_VALID_TOKEN]!,
      );
    }
  }

  static String getMediaTypeFromDmartContentType(DmartContentType.ContentType contentType) {
    switch (contentType) {
      case DmartContentType.ContentType.imageSVG:
        return "image/svg+xml";
      case DmartContentType.ContentType.imageJpeg:
        return "image/jpeg";
      case DmartContentType.ContentType.imagePng:
        return "image/png";
      case DmartContentType.ContentType.imageGif:
        return "image/gif";
      case DmartContentType.ContentType.imageWebp:
        return "image/webp";
      case DmartContentType.ContentType.image:
        return "image/*";
      case DmartContentType.ContentType.text:
        return "text/*";
      case DmartContentType.ContentType.html:
        return "text/html";
      case DmartContentType.ContentType.markdown:
        return "text/markdown";
      case DmartContentType.ContentType.json:
        return "application/json";
      case DmartContentType.ContentType.python:
        return "application/*";
      case DmartContentType.ContentType.pdf:
        return "application/pdf";
      case DmartContentType.ContentType.audio:
        return "audio/*";
      case DmartContentType.ContentType.video:
        return "video/*";
      case DmartContentType.ContentType.jsonl:
        return "application/octet-stream";
      case DmartContentType.ContentType.csv:
        return "text/csv";
      case DmartContentType.ContentType.sqlite:
        return "application/octet-stream";
      case DmartContentType.ContentType.parquet:
        return "application/octet-stream";
      case DmartContentType.ContentType.apk:
        return "application/vnd.android.package-archive";
      case DmartContentType.ContentType.comment:
      case DmartContentType.ContentType.reaction:
        return "application/json";
      case DmartContentType.ContentType.opaque:
        return "application/octet-stream";
      case DmartContentType.ContentType.binary:
        return "application/octet-stream";
    }
  }

  /// Initializes the Dmart class with the base url of the Dmart server.
  /// `dio` is used to override the default instance of Dio.
  /// `dioConfig` is used to override the default configuration of Dio.
  /// `interceptors` is used to override the default interceptors of Dio.
  /// `isDioVerbose` is used to enable the verbose mode of Dio.
  /// `deviceId` sets [Dmart.deviceId], sent as `X-DeviceId` on [login].
  static void initDmart({
    Dio? dio,
    BaseOptions? dioConfig,
    Iterable<Interceptor> interceptors = const [],
    bool isDioVerbose = false,
    String? deviceId,
  }) async {
    if (deviceId != null) Dmart.deviceId = deviceId;
    if (dio != null) {
      _dioInstance = dio;
      dmartServerUrl = dio.options.baseUrl;
      if (dioConfig != null) {
        print('[WARNING] setting dioConfig will be ignored as dio is provided!');
      }
    } else {
      dioConfig ??= BaseOptions(
        baseUrl: dmartServerUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
      );

      _dioInstance = Dio(dioConfig);
    }

    if (isDioVerbose) {
      _dioInstance?.interceptors.add(
        LogInterceptor(requestBody: true, requestHeader: true, responseBody: true, responseHeader: true),
      );
      _dioInstance?.interceptors.add(LogInterceptor(logPrint: (o) => print(o.toString())));
    }

    _dioInstance?.interceptors.addAll(interceptors);
  }

  static Future<(dynamic, Error?)> checkExisting(CheckExistingParams params) async {
    try {
      final response = await Dmart._dio.get(
        '/user/check-existing',
        queryParameters: params.toQueryParams().withoutNulls(),
        options: Options(headers: headers),
      );
      return (response.data, null);
    } on DioException catch (e) {
      return (null, Dmart._returnExceptionError(e));
    }
  }

  /// Logs in the user with the given [loginRequest].
  ///
  /// A failed sign-in comes back as an [Error] whose [Error.code] says what
  /// to do next (see [DmartErrorCode]):
  /// - [DmartErrorCode.otpNeeded] (115): the password was right but a code is
  ///   needed too. dmart has sent one; call [login] again with the same
  ///   identifier, password and device id plus the code, e.g.
  ///   [LoginRequest.withPasswordAndOTP]. Admins always sign in this way, and
  ///   since dmart 1.7.2 so does a mobile account's first sign-in from a
  ///   device.
  /// - [DmartErrorCode.userIsntVerified] (11): a password sign-in named an
  ///   email or phone the account has not proven (dmart >= 1.7.10). Offer a
  ///   code sign-in or a password reset to that address.
  /// - [DmartErrorCode.invalidData]: a mobile account signed in without a
  ///   device id. Set [LoginRequest.deviceID] or [Dmart.deviceId].
  static Future<(LoginResponse?, Error?)> login(LoginRequest loginRequest) async {
    try {
      final response = await _dio.post(
        '/user/login',
        data: loginRequest.toJson(),
        options: Options(
          headers: {
            ...headers,
            if (loginRequest.deviceID == null && deviceId != null) "X-DeviceId": deviceId,
          },
        ),
      );
      var loginResponse = LoginResponse.fromJson(response.data);
      token = loginResponse.token;
      return (loginResponse, null);
    } on DioException catch (e) {
      return (null, _returnExceptionError(e));
    }
  }

  /// Signs in an account whose second factor is a security key or passkey
  /// (dmart >= 1.8.1): the password, then the key's answer through [device]
  /// (the phone's own passkey API by default), with the password again. An account without a key
  /// signs in with the first step. Any other second step (an authenticator
  /// app's code) comes back as the [Error], whose [Error.secondFactor] says
  /// what it needs; finish it with [LoginRequest.withSecondFactor].
  static Future<(LoginResponse?, Error?)> loginWithSecurityKey(
    LoginRequest request, {
    PasskeyDevice? device,
  }) async {
    final (signedIn, error) = await login(request);
    final step = error?.secondFactor;
    if (signedIn != null || step == null || !step.wantsKey) return (signedIn, error);
    final (answer, keyError) = await _askKey(step.webauthn!, device);
    if (answer == null) return (null, keyError);
    return login(request..webauthn = answer);
  }

  /// Key-only sign-in's challenge for an account's name (dmart >= 1.8.1),
  /// before there is a session. Every name gets one; only an account that
  /// turned key-only sign-in on gets one its key answers.
  static Future<(KeyChallenge?, Error?)> keyOnlyChallenge({String? shortname, String? email, String? msisdn}) async {
    try {
      final response = await _dio.post(
        '/user/passkeys/login-options',
        data: {'shortname': ?shortname, 'email': ?email, 'msisdn': ?msisdn},
        options: Options(headers: headers),
      );
      return (KeyChallenge.fromJson(Map<String, dynamic>.from(response.data['attributes'] as Map)), null);
    } on DioException catch (e) {
      return (null, _returnExceptionError(e));
    }
  }

  /// Key-only sign-in (dmart >= 1.8.1): the key and its PIN through [device]
  /// (the phone's own passkey API by default), no password, for an account that turned it on
  /// ([setKeyOnly]). Every refusal is [DmartErrorCode.secondFactorInvalid].
  static Future<(LoginResponse?, Error?)> loginWithKeyAlone({
    String? shortname,
    String? email,
    String? msisdn,
    PasskeyDevice? device,
  }) async {
    final (challenge, error) = await keyOnlyChallenge(shortname: shortname, email: email, msisdn: msisdn);
    if (challenge == null) return (null, error);
    final (answer, keyError) = await _askKey(challenge, device);
    if (answer == null) return (null, keyError);
    return login(LoginRequest.withSecondFactor(
      shortname: shortname, email: email, msisdn: msisdn, password: null, webauthn: answer));
  }

  // The key's answer to [challenge], or the device's failure as an Error.
  static Future<(KeyAnswer?, Error?)> _askKey(KeyChallenge challenge, PasskeyDevice? device) async {
    try {
      final credential = await (device ?? PlatformPasskeys()).getCredential(challenge.options);
      return (KeyAnswer(challengeId: challenge.challengeId, credential: credential), null);
    } catch (e) {
      return (null, Error(type: 'client', code: 0, info: [], message: 'the security key did not answer: $e'));
    }
  }

  // A second-factor call (`/user/passkeys/*`, `/user/totp/*`): its
  // `attributes`, or the error.
  static Future<(Map<String, dynamic>?, Error?)> _secondFactorCall(String path,
      {Map<String, dynamic>? body, Map<String, dynamic>? query}) async {
    _isTokenNull();
    try {
      final options = Options(headers: {...headers, "Authorization": "Bearer $token"});
      final response = body == null
          ? await _dio.get(path, options: options, queryParameters: query)
          : await _dio.post(path, data: body, options: options, queryParameters: query);
      final attributes = response.data['attributes'];
      return (attributes is Map ? Map<String, dynamic>.from(attributes) : <String, dynamic>{}, null);
    } on DioException catch (e) {
      return (null, _returnExceptionError(e));
    }
  }

  /// The signed-in account's second factors (dmart >= 1.8.1).
  static Future<(SecondFactors?, Error?)> getSecondFactors() async {
    final (attributes, error) = await _secondFactorCall('/user/passkeys');
    return (attributes == null ? null : SecondFactors.fromJson(attributes), error);
  }

  /// The proof a change needs from an account with a key: [password] (left
  /// out for a key-only account) and the key's answer to a proof challenge.
  static Future<(SecondFactorProof?, Error?)> securityKeyProof({
    String? password,
    PasskeyDevice? device,
  }) async {
    final (attributes, error) = await _secondFactorCall('/user/passkeys/proof-options', body: {});
    if (attributes == null) return (null, error);
    final (answer, keyError) = await _askKey(KeyChallenge.fromJson(attributes), device);
    if (answer == null) return (null, keyError);
    return (SecondFactorProof(password: password, webauthn: answer), null);
  }

  /// Adds a security key or passkey to the signed-in account through [device]
  /// (the phone's own passkey API by default). The account's first second factor comes with ten
  /// recovery codes, shown once; they are the first value. [kind] (csdmart >= 1.8.2) is the kind
  /// of key the device offers first; left out, it asks for neither in particular.
  static Future<(List<String>?, Error?)> addSecurityKey(
    SecondFactorProof proof, {
    String? name,
    PasskeyDevice? device,
    KeyKind? kind,
  }) async {
    final (begun, error) = await _secondFactorCall('/user/passkeys/register-options',
        body: proof.toJson(), query: kind == null ? null : {'kind': kind.wire});
    if (begun == null) return (null, error);
    final challenge = KeyChallenge.fromJson(begun);
    final Map<String, dynamic> credential;
    try {
      credential = await (device ?? PlatformPasskeys()).createCredential(challenge.options);
    } catch (e) {
      return (null, Error(type: 'client', code: 0, info: [], message: 'no new key was made: $e'));
    }
    final (done, doneError) = await _secondFactorCall('/user/passkeys/register', body: {
      'webauthn': KeyAnswer(challengeId: challenge.challengeId, credential: credential).toJson(),
      'name': ?name,
    });
    if (done == null) return (null, doneError);
    return ([for (final c in (done['recovery_codes'] as List? ?? [])) '$c'], null);
  }

  /// Removes one of the account's keys. Removing its last key ends its
  /// sessions, this one too.
  static Future<(Map<String, dynamic>?, Error?)> removeSecurityKey(String id, SecondFactorProof proof) =>
      _secondFactorCall('/user/passkeys/remove', body: {'id': id, ...proof.toJson()});

  /// Ten new recovery codes; the old set is void.
  static Future<(List<String>?, Error?)> newRecoveryCodes(SecondFactorProof proof) async {
    final (attributes, error) = await _secondFactorCall('/user/passkeys/recovery-codes', body: proof.toJson());
    return (attributes == null ? null : [for (final c in (attributes['recovery_codes'] as List? ?? [])) '$c'], error);
  }

  /// Key-only sign-in on or off for the signed-in account; it needs a key.
  static Future<(Map<String, dynamic>?, Error?)> setKeyOnly(bool enabled, SecondFactorProof proof) =>
      _secondFactorCall('/user/passkeys/key-only', body: {'enabled': enabled, ...proof.toJson()});

  /// An authenticator app's setup: show [TotpSetup.uri] as a QR code, or
  /// [TotpSetup.secret] to type in, then [totpConfirm] with a code from it.
  static Future<(TotpSetup?, Error?)> totpBegin(SecondFactorProof proof) async {
    final (attributes, error) = await _secondFactorCall('/user/totp/begin', body: proof.toJson());
    return (attributes == null ? null : TotpSetup.fromJson(attributes), error);
  }

  /// Confirms the app with a code from it. The recovery codes come back when
  /// it is the account's first second factor; otherwise an empty list.
  static Future<(List<String>?, Error?)> totpConfirm(String setupId, String code) async {
    final (attributes, error) = await _secondFactorCall('/user/totp/confirm', body: {'setup_id': setupId, 'code': code});
    return (attributes == null ? null : [for (final c in (attributes['recovery_codes'] as List? ?? [])) '$c'], error);
  }

  /// Removes the account's app: [SecondFactorProof.password] and
  /// [SecondFactorProof.totp] (and the key's answer with a key).
  static Future<(Map<String, dynamic>?, Error?)> totpRemove(SecondFactorProof proof) =>
      _secondFactorCall('/user/totp/remove', body: proof.toJson());

  /// Registers a user with the given [createUserRequest] (`POST /user/create`).
  ///
  /// Open registration needs a code for each address given: request one with
  /// [otpRequest] and purpose [OtpPurpose.register], then pass it as
  /// [CreateUserAttributes.emailOTP] / [CreateUserAttributes.msisdnOTP]. Since
  /// dmart 1.7.10 a server that allows registration always requires them.
  /// [CreateUserRequest.shortname] picks the username (dmart >= 1.7.9; check
  /// it first with [checkExisting]); the default `"auto"` lets the server
  /// make one.
  static Future<(CreateUserResponse?, Error?)> createUser(CreateUserRequest createUserRequest) async {
    try {
      final response = await _dio.post(
        '/user/create',
        data: createUserRequest.toJson().withoutNulls(),
        options: Options(headers: headers),
      );
      return (CreateUserResponse.fromJson(response.data), null);
    } on DioException catch (e) {
      return (null, _returnExceptionError(e));
    }
  }

  /// Logs out the user.
  static Future<(ApiResponse?, Error?)> logout() async {
    _isTokenNull();
    try {
      final response = await _dio.post(
        '/user/logout',
        data: {},
        options: Options(headers: {...headers, "Authorization": "Bearer $token"}),
      );

      return (ApiResponse.fromJson(response.data), null);
    } on DioException catch (e) {
      return (null, _returnExceptionError(e));
    }
  }

  /// Deletes the user.
  static Future<(ApiResponse?, Error?)> deleteUser() async {
    _isTokenNull();
    try {
      final response = await _dio.post(
        '/user/delete',
        data: {},
        options: Options(headers: {...headers, "Authorization": "Bearer $token"}),
      );

      return (ApiResponse.fromJson(response.data), null);
    } on DioException catch (e) {
      return (null, _returnExceptionError(e));
    }
  }

  /// Requests an OTP for the given [SendOTPRequest].
  ///
  /// This is the single OTP issuing endpoint. [SendOTPRequest.purpose] (see
  /// [OtpPurpose]) decides what the code can be redeemed for. The server
  /// answers 200 with no body for every well-formed request, including when
  /// it sent nothing (unknown user, resend cooldown, daily cap).
  static Future<(ApiResponse?, Error?)> otpRequest(SendOTPRequest request) async {
    try {
      final response = await _dio.post(
        '/user/otp-request',
        data: request.toJson().withoutNulls(),
        options: Options(headers: _otpRequestHeaders(request.purpose)),
      );
      return (ApiResponse.fromJson(response.data), null);
    } on DioException catch (e) {
      return (null, _returnExceptionError(e));
    }
  }

  // verify-contact codes are only issued to a logged-in user, so send the
  // token when there is one. The other purposes are anonymous.
  static Map<String, dynamic> _otpRequestHeaders(String purpose) {
    if (purpose == OtpPurpose.verifyContact && token != null) {
      return {...headers, "Authorization": "Bearer $token"};
    }
    return headers;
  }

  /// Requests a login OTP. Sends [request] with its purpose set to
  /// [OtpPurpose.login], whatever it was.
  @Deprecated("Use otpRequest with purpose OtpPurpose.login. "
      "dmart >= 1.4.0 removed /user/otp-request-login.")
  static Future<(ApiResponse?, Error?)> otpRequestLogin(SendOTPRequest request) {
    return otpRequest(SendOTPRequest(
      shortname: request.shortname,
      msisdn: request.msisdn,
      email: request.email,
      purpose: OtpPurpose.login,
    ));
  }

  /// Requests a password-reset OTP. Redeem it with [passwordResetConfirm].
  @Deprecated("Use otpRequest with purpose OtpPurpose.reset. "
      "dmart >= 1.4.0 removed /user/password-reset-request.")
  static Future<(ApiResponse?, Error?)> passwordResetRequest(PasswordResetRequest request) {
    return otpRequest(SendOTPRequest(
      shortname: request.shortname,
      msisdn: request.msisdn,
      email: request.email,
      purpose: OtpPurpose.reset,
    ));
  }

  /// Sets a new password using an OTP issued with purpose [OtpPurpose.reset].
  /// Identify the user with exactly one of shortname, email or msisdn, the
  /// same one used to request the code.
  static Future<(ApiResponse?, Error?)> passwordResetConfirm(PasswordResetConfirmRequest request) async {
    try {
      final response = await _dio.post(
        '/user/password-reset-confirm',
        data: request.toJson().withoutNulls(),
        options: Options(headers: headers),
      );
      return (ApiResponse.fromJson(response.data), null);
    } on DioException catch (e) {
      return (null, _returnExceptionError(e));
    }
  }

  /// Confirms a contact with an OTP issued with purpose
  /// [OtpPurpose.verifyContact]. Sent to `/user/verify-contact`.
  @Deprecated("Use verifyContact. dmart >= 1.4.0 replaced /user/otp-confirm "
      "with /user/verify-contact.")
  static Future<(ApiResponse?, Error?)> confirmOTP(ConfirmOTPRequest request) {
    return verifyContact(VerifyContactRequest(
      msisdn: request.msisdn,
      email: request.email,
      code: request.otp,
    ));
  }

  /// Validates password for the authenticated user.
  static Future<(ApiResponse?, Error?)> validatePassword(String password) async {
    _isTokenNull();
    try {
      final response = await _dio.post(
        '/user/validate_password',
        data: {'password': password},
        options: Options(headers: {...headers, "Authorization": "Bearer $token"}),
      );
      return (ApiResponse.fromJson(response.data), null);
    } on DioException catch (e) {
      return (null, _returnExceptionError(e));
    }
  }

  /// Retrieves the profile of the user.
  static Future<(ProfileResponse?, Error?)> getProfile() async {
    _isTokenNull();
    try {
      final response = await _dio.get(
        '/user/profile',
        options: Options(headers: {...headers, "Authorization": "Bearer $token"}),
      );

      final profileResponse = ProfileResponse.fromJson(response.data);
      if (profileResponse.status == Status.success &&
          profileResponse.records != null &&
          profileResponse.records!.isNotEmpty) {
        return (profileResponse, null);
      }

      return (
        null,
        Error(
          type: 'unknown',
          code: 0,
          info: [profileResponse.error?.toJson() ?? {}],
          message: "Unable to retrieve the profile.",
        ),
      );
    } on DioException catch (e) {
      return (null, _returnExceptionError(e));
    }
  }

  /// Retrieves the caller's permission map from `/user/permissions`, keyed
  /// `"space:subpath:resource_type"`. dmart deprecates the copy in the
  /// profile for this route. A server without the route answers
  /// INVALID_ROUTE (230, with HTTP 422) and is answered from the profile.
  static Future<(Map<String, Permission>?, Error?)> getPermissions() async {
    _isTokenNull();
    try {
      final response = await _dio.get(
        '/user/permissions',
        options: Options(headers: {...headers, "Authorization": "Bearer $token"}),
      );
      final data = response.data;
      if (data is Map && data['status'] == 'success') {
        return (Permission.mapFromJson(data['attributes']?['permissions']), null);
      }
      return (
        null,
        Error(
          type: 'unknown',
          code: 0,
          info: [data is Map && data['error'] is Map ? Map<String, dynamic>.from(data['error']) : {}],
          message: "Unable to retrieve the permissions.",
        ),
      );
    } on DioException catch (e) {
      final data = e.response?.data;
      final code = data is Map && data['error'] is Map ? data['error']['code'] : null;
      if (code == DmartErrorCode.invalidRoute || e.response?.statusCode == 404) {
        final (profile, error) = await getProfile();
        if (profile == null) return (null, error);
        return (profile.records!.first.attributes.permissions, null);
      }
      return (null, _returnExceptionError(e));
    }
  }

  /// Update the profile of the user.
  ///
  /// Changing the password needs the current one: send `old_password` with
  /// `password` in the attributes. dmart refuses a change without it
  /// ([DmartErrorCode.passwordResetError]), even under
  /// `force_password_change`, and an account with no password sets its first
  /// one with [passwordResetConfirm]. Email and msisdn change through
  /// [verifyContact], not here.
  static Future<(bool?, Error?)> updateProfile(ActionRequestRecord profile) async {
    _isTokenNull();
    try {
      final response = await _dio.post(
        '/user/profile',
        options: Options(headers: {...headers, "Authorization": "Bearer $token"}),
        data: profile.toJson(),
      );

      final profileResponse = ProfileResponse.fromJson(response.data);
      if (profileResponse.status == Status.success) {
        return (true, null);
      }

      return (
        null,
        Error(
          type: 'unknown',
          code: 0,
          info: [profileResponse.error?.toJson() ?? {}],
          message: "Unable to retrieve the profile.",
        ),
      );
    } on DioException catch (e) {
      return (null, _returnExceptionError(e));
    }
  }

  /// Verifies a user contact with a code issued by [otpRequest] with purpose
  /// [OtpPurpose.verifyContact].
  ///
  /// Confirming the address already on the account needs only the code.
  /// Changing it to a new address also needs [VerifyContactRequest.password]
  /// on an account that has one (admins always), or, on a passwordless
  /// account, [VerifyContactRequest.currentCode]: a verify-contact code sent
  /// to the existing phone, else the existing email.
  static Future<(ApiResponse?, Error?)> verifyContact(VerifyContactRequest request) async {
    _isTokenNull();
    try {
      final response = await _dio.post(
        '/user/verify-contact',
        data: request.toJson().withoutNulls(),
        options: Options(headers: {...headers, "Authorization": "Bearer $token"}),
      );
      return (ApiResponse.fromJson(response.data), null);
    } on DioException catch (e) {
      return (null, _returnExceptionError(e));
    }
  }

  /// Retrieves the user with the given [QueryRequest].
  static Future<(ActionResponse?, Error?)> query(
    QueryRequest query, {
    String scope = "managed",
    Map<String, dynamic>? extra,
  }) async {
    if (token == null && scope == "managed") {
      throw DmartException(
        DmartExceptionEnum.NOT_VALID_TOKEN,
        DmartExceptionMessages.messages[DmartExceptionEnum.NOT_VALID_TOKEN]!,
      );
    }
    try {
      query.sortType = query.sortType ?? SortyType.ascending;
      query.sortBy = query.sortBy ?? 'created_at';
      query.subpath = query.subpath.replaceAll(RegExp(r'/+'), '/');

      final response = await _dio.post(
        '/$scope/query',
        data: query.toJson(),
        options: Options(headers: {...headers, "Authorization": "Bearer $token"}, extra: extra),
      );

      return (ActionResponse.fromJson(response.data), null);
    } on DioException catch (e) {
      print(e);
      return (null, _returnExceptionError(e));
    }
  }

  /// Natural-language search (`POST /managed/semantic-search`): the entries
  /// nearest the meaning of [SemanticSearchRequest.query] that the caller may
  /// read. The server needs pgvector and an embedding provider.
  /// [SemanticSearchRequest.search] narrows the hits with `@field:value`
  /// selectors, and [SemanticSearchRequest.facets] counts the values of up to
  /// 10 fields over them, into [SemanticSearchResponse.facets] (both
  /// csdmart >= 1.8.8).
  static Future<(SemanticSearchResponse?, Error?)> semanticSearch(SemanticSearchRequest request) async {
    _isTokenNull();
    try {
      final response = await _dio.post(
        '/managed/semantic-search',
        data: request.toJson(),
        options: Options(headers: {...headers, "Authorization": "Bearer $token"}),
      );
      return (SemanticSearchResponse.fromJson(response.data), null);
    } on DioException catch (e) {
      return (null, _returnExceptionError(e));
    }
  }

  /// Runs the query saved at [spaceName] / [subpath] / [shortname] and answers
  /// its records, as [query] does. The saved query decides its filters and its
  /// order; [params] fill the `$name` placeholders in its search, and [limit]
  /// and [offset] replace its paging. With `scope: "public"` it runs
  /// anonymously, and the server then answers every failure (no such query, a
  /// placeholder left empty, a value it refuses) with the same 404
  /// "task not found"; `scope: "managed"` reports the real error.
  static Future<(ActionResponse?, Error?)> execute({
    required String spaceName,
    required String subpath,
    required String shortname,
    Map<String, dynamic> params = const {},
    int? limit,
    int? offset,
    String scope = "managed",
    Map<String, dynamic>? extra,
  }) async {
    if (token == null && scope == "managed") {
      throw DmartException(
        DmartExceptionEnum.NOT_VALID_TOKEN,
        DmartExceptionMessages.messages[DmartExceptionEnum.NOT_VALID_TOKEN]!,
      );
    }
    try {
      // "excute" is the route's name on the Python server, and csdmart keeps it.
      final response = await _dio.post(
        '/$scope/excute/query/$spaceName',
        data: {
          'resource_type': 'content',
          'subpath': subpath,
          'shortname': shortname,
          'attributes': {
            ...params,
            'limit': ?limit,
            'offset': ?offset,
          },
        },
        options: Options(headers: {...headers, "Authorization": "Bearer $token"}, extra: extra),
      );

      return (ActionResponse.fromJson(response.data), null);
    } on DioException catch (e) {
      return (null, _returnExceptionError(e));
    }
  }

  /// Requests an action with the given [ActionRequest].
  static Future<(ActionResponse?, Error?)> request(ActionRequest action) async {
    _isTokenNull();
    try {
      final response = await _dio.post(
        '/managed/request',
        data: action.toJson(),
        options: Options(headers: {...headers, "Authorization": "Bearer $token"}),
      );
      if (action.requestType == RequestType.delete) {
        return (null, null);
      }
      return (ActionResponse.fromJson(response.data), null);
    } on DioException catch (e) {
      return (null, _returnExceptionError(e));
    }
  }

  /// Adds [lines] (JSON values, one per line) to a jsonl attachment, or [rows]
  /// (lists of cells, as many as the header has columns) to a csv one, at its
  /// end (csdmart 1.8.3+), for whoever may update it. Pass one of the two.
  /// Appends made at the same time are all kept. Answers the record's
  /// attributes: `appended` (how many), the file's new `length` in bytes and
  /// its `checksum`.
  static Future<(Map<String, dynamic>?, Error?)> append({
    required String spaceName,
    required String subpath,
    required String shortname,
    required ResourceType resourceType,
    List<dynamic>? lines,
    List<List<dynamic>>? rows,
  }) async {
    if ((lines == null) == (rows == null)) {
      throw ArgumentError('append takes one of lines or rows');
    }
    _isTokenNull();
    final action = ActionRequest(
      spaceName: spaceName,
      requestType: RequestType.append,
      records: [
        ActionRequestRecord(
          resourceType: resourceType,
          subpath: subpath,
          shortname: shortname,
          attributes: lines != null ? {'lines': lines} : {'rows': rows},
        ),
      ],
    );
    try {
      final response = await _dio.post(
        '/managed/request',
        data: action.toJson(),
        options: Options(headers: {...headers, "Authorization": "Bearer $token"}),
      );
      final records = response.data['records'];
      final attributes = records is List && records.isNotEmpty ? records.first['attributes'] : null;
      return (attributes is Map ? Map<String, dynamic>.from(attributes) : <String, dynamic>{}, null);
    } on DioException catch (e) {
      return (null, _returnExceptionError(e));
    }
  }

  /// Retrieves the entry with the given [RetrieveEntryRequest].
  static Future<(ResponseEntry?, Error?)> retrieveEntry(
    RetrieveEntryRequest request, {
    String scope = "managed",
  }) async {
    if (token == null && scope == "managed") {
      throw DmartException(
        DmartExceptionEnum.NOT_VALID_TOKEN,
        DmartExceptionMessages.messages[DmartExceptionEnum.NOT_VALID_TOKEN]!,
      );
    }
    String? subpath = request.subpath;
    try {
      if (subpath == "/") subpath = "__root__";
      final response = await _dio.get(
        '/$scope/entry/${request.resourceType.wire}/${request.spaceName}/${request.subpath}/${request.shortname}?retrieve_json_payload=${request.retrieveJsonPayload}&retrieve_attachments=${request.retrieveAttachments}&validate_schema=${request.validateSchema}'
            .replaceAll(RegExp(r'/+'), '/'),
        options: Options(headers: {...headers, "Authorization": "Bearer $token"}),
      );

      return (ResponseEntry.fromJson(response.data), null);
    } on DioException catch (e) {
      return (null, _returnExceptionError(e));
    }
  }

  // /// Creates a space with the given [ActionRequest].
  // static Future<(ActionResponse?, Error?)> createSpace(
  //   ActionRequest action,
  // ) async {
  //   _isTokenNull();
  //   try {
  //     final response = await _dio.post(
  //       '/managed/space',
  //       data: action.toJson(),
  //       options: Options(
  //         headers: {...headers, "Authorization": "Bearer $token"},
  //       ),
  //     );
  //     return (ActionResponse.fromJson(response.data), null);
  //   } on DioException catch (e) {
  //     return (null, _returnExceptionError(e));
  //   }
  // }

  /// Retrieves the spaces.
  static Future<(ActionResponse?, Error?)> getSpaces() async {
    return await query(
      QueryRequest(queryType: QueryType.spaces, spaceName: "management", subpath: "/", search: "", limit: 100),
    );
  }

  /// Retrieves the space with the given [GetPayloadRequest].
  static Future<dynamic> getPayload(GetPayloadRequest request, {String scope = "managed"}) async {
    if (scope == 'managed') {
      _isTokenNull();
    }
    try {
      final response = await _dio.get(
        '/$scope/payload/${request.resourceType.wire}/${request.spaceName}/${request.subpath}/${request.shortname}${request.schemaShortname}${request.ext}',
        options: Options(headers: {...headers, "Authorization": "Bearer $token"}),
      );

      return (response.data?['attributes'], null);
    } on DioException catch (e) {
      return (null, _returnExceptionError(e));
    }
  }

  /// Progresses the ticket with the given [ProgressTicketRequest].
  static Future<(ApiQueryResponse?, Error?)> progressTicket(ProgressTicketRequest request) async {
    _isTokenNull();
    try {
      final response = await _dio.put(
        '/managed/progress-ticket/${request.spaceName}/${request.subpath}/${request.shortname}/${request.action}',
        data: {'resolution': request.resolution, 'comment': request.comment},
        options: Options(headers: {...headers, "Authorization": "Bearer $token"}),
      );

      return (ApiQueryResponse.fromJson(response.data), null);
    } on DioException catch (e) {
      return (null, _returnExceptionError(e));
    }
  }

  /// Creates an attachment
  /// providing [spaceName], [entitySubpath], [entityShortname], [attachmentShortname], [attachmentBinary], [resourceType] and [isActive].
  static Future<(dynamic, Error?)> createAttachment({
    required String spaceName,
    required String entitySubpath,
    required String entityShortname,
    required String attachmentShortname,
    required File attachmentBinary,
    DmartContentType.ContentType contentType = DmartContentType.ContentType.image,
    String resourceType = "media",
    bool isActive = true,
    String scope = "managed",
  }) async {
    if (scope == 'managed') {
      _isTokenNull();
    }

    Map<String, dynamic> payloadData = {
      'resource_type': resourceType,
      'shortname': attachmentShortname,
      'subpath': "$entitySubpath/$entityShortname",
      'attributes': {
        'is_active': isActive,
        "payload": {'content_type': contentType.name, 'body': {}},
      },
    };
    var payloadJson = json.encode(payloadData);

    FormData formData = FormData();
    formData.files.add(
      MapEntry(
        'payload_file',
        await MultipartFile.fromFile(
          attachmentBinary.path,
          contentType: MediaType.parse(getMediaTypeFromDmartContentType(contentType)),
        ),
      ),
    );
    formData.files.add(
      MapEntry('request_record', MultipartFile.fromBytes(utf8.encode(payloadJson), filename: 'payload.json')),
    );
    formData.fields.add(MapEntry('space_name', spaceName));

    try {
      Response? response = await _dio.post(
        '/$scope/resource_with_payload',
        data: formData,
        options: Options(contentType: 'multipart/form-data', headers: {...headers, "Authorization": "Bearer $token"}),
      );

      return (ResponseEntry.fromJson(response.data), null);
    } on DioException catch (e) {
      return (null, _returnExceptionError(e));
    }
  }

  /// Submits a record with the given [spaceName], [schemaShortname], [subpath], and [record].
  static Future<(ActionResponse?, Error?)> submit(
    String spaceName,
    String schemaShortname,
    String subpath,
    String? resourceType,
    String? workflowShortname,
    Map<String, dynamic> record,
  ) async {
    try {
      var url = '/public/submit/$spaceName';
      if (resourceType != null) {
        url += '/$resourceType';
      }
      if (workflowShortname != null) {
        url += '/$workflowShortname';
      }
      url += '/$schemaShortname/$subpath';

      final response = await _dio.post(
        url,
        data: record,
        options: Options(headers: headers),
      );
      return (ActionResponse.fromJson(response.data), null);
    } on DioException catch (e) {
      return (null, _returnExceptionError(e));
    }
  }

  /// Constructs the attachment url with the given [resourceType], [spaceName], [entitySubpath], [entityShortname], [attachmentShortname], and [ext].
  static String getAttachmentUrl(
    String resourceType,
    String spaceName,
    String entitySubpath,
    String entityShortname,
    String attachmentShortname,
    String ext, {
    String scope = 'managed',
  }) {
    return '$dmartServerUrl/$scope/payload/$resourceType/$spaceName/${entitySubpath.replaceAll(RegExp(r'/+$'), '')}/$entityShortname/$attachmentShortname.$ext'
        .replaceAll('..', '.');
  }

  /// Reads the server's client settings from `GET /public/client-config`
  /// (dmart >= 1.6.12): code length and resend wait, upload and query limits,
  /// and whether custom password and username rules apply. No sign-in needed.
  static Future<(ClientConfig?, Error?)> getClientConfig() async {
    try {
      final response = await _dio.get('/public/client-config', options: Options(headers: headers));
      final data = response.data;
      if (data is Map && data['status'] == 'success') {
        return (ClientConfig.fromJson(Map<String, dynamic>.from(data['attributes'] ?? {})), null);
      }
      return (
        null,
        Error(
          type: 'unknown',
          code: 0,
          info: [data is Map && data['error'] is Map ? Map<String, dynamic>.from(data['error']) : {}],
          message: "Unable to retrieve the client config.",
        ),
      );
    } on DioException catch (e) {
      return (null, _returnExceptionError(e));
    }
  }

  /// Retrieves the manifest.
  static Future<dynamic> getManifest() async {
    try {
      final response = await _dio.get(
        '/info/manifest',
        options: Options(headers: {...headers, "Authorization": "Bearer $token"}),
      );
      return (response.data, null);
    } on DioException catch (e) {
      return (null, _returnExceptionError(e));
    }
  }

  /// Retrieves the settings.
  static Future<dynamic> getSettings() async {
    try {
      final response = await _dio.get(
        '/info/settings',
        options: Options(headers: {...headers, "Authorization": "Bearer $token"}),
      );
      return (response.data, null);
    } on DioException catch (e) {
      return (null, _returnExceptionError(e));
    }
  }

  /// Attaches a record to a space through `POST /public/attach/{spaceName}`,
  /// with the given [record] and optional [payloadFile].
  ///
  /// The [record] is sent as a JSON-encoded form field, and [payloadFile] is sent as
  /// a multipart file upload if provided. This is dmart's anonymous upload
  /// route: the space must be in the server's `ALLOWED_SUBMIT_MODELS`, and
  /// the attachment is created inactive. No sign-in is needed; the token is
  /// sent when there is one.
  static Future<(ActionResponse?, Error?)> attach({
    required String spaceName,
    required Record record,
    File? payloadFile,
  }) async {
    try {
      final formData = FormData();
      formData.fields.add(MapEntry('record', json.encode(record.toJson())));

      if (payloadFile != null) {
        formData.files.add(MapEntry('payload_file', await MultipartFile.fromFile(payloadFile.path)));
      }

      final response = await _dio.post(
        '/public/attach/$spaceName',
        data: formData,
        options: Options(
          contentType: 'multipart/form-data',
          headers: {...headers, if (token != null) "Authorization": "Bearer $token"},
        ),
      );
      return (ActionResponse.fromJson(response.data), null);
    } on DioException catch (e) {
      return (null, _returnExceptionError(e));
    }
  }
}
