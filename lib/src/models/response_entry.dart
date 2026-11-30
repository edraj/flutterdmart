import 'package:dmart/src/models/meta_extended.dart';
import 'package:dmart/src/models/payload.dart';
import 'package:dmart/src/models/translation.dart';

class ResponseEntry extends MetaExtended {
  final String? uuid;
  final String? shortname;
  final String? subpath;
  final bool? isActive;
  Translation? displayname;
  Translation? description;
  final Set<String>? tags;
  final String? createdAt;
  final String? updatedAt;
  final String? ownerShortname;
  final Payload? payload;
  final List<dynamic>? acl;
  final Map<String, dynamic>? attachments;

  /// csdmart 1.9.0+: the record's revision. Send it back as
  /// `attributes['revision']` on an update, patch or delete, and the request
  /// is refused with CONFLICT (409) when the record has changed since.
  final int? revision;

  ResponseEntry({
    String? email,
    String? msisdn,
    bool? isEmailVerified,
    bool? isMsisdnVerified,
    bool? forcePasswordChange,
    String? password,
    bool? isOpen,
    String? workflowShortname,
    String? state,
    required this.uuid,
    required this.shortname,
    required this.subpath,
    required this.isActive,
    this.displayname,
    this.description,
    this.tags,
    required this.createdAt,
    required this.updatedAt,
    required this.ownerShortname,
    this.payload,
    this.acl,
    this.attachments,
    this.revision,
  }) : super(
         email: email,
         msisdn: msisdn,
         isEmailVerified: isEmailVerified,
         isMsisdnVerified: isMsisdnVerified,
         forcePasswordChange: forcePasswordChange,
         password: password,
         workflowShortname: workflowShortname,
         state: state,
         isOpen: isOpen,
       );

  factory ResponseEntry.fromJson(Map<String, dynamic> json) {
    print(json);
    ResponseEntry responseEntry = ResponseEntry(
      email: json['email'],
      msisdn: json['msisdn'],
      isEmailVerified: json['is_email_verified'],
      isMsisdnVerified: json['is_msisdn_verified'],
      forcePasswordChange: json['force_password_change'],
      password: json['password'],
      workflowShortname: json['workflow_shortname'],
      state: json['state'],
      isOpen: json['is_open'],
      uuid: json['uuid'],
      shortname: json['shortname'],
      subpath: json['subpath'],
      isActive: json['is_active'],
      tags: Set<String>.from(json['tags'] ?? []),
      createdAt: json['created_at'],
      updatedAt: json['updated_at'],
      ownerShortname: json['owner_shortname'],
      payload:
          json['payload'] != null
              ? Payload.fromJson(Map<String, dynamic>.from(json['payload']))
              : null,
      acl: json['acl'] != null ? (json['acl'] as List<dynamic>) : null,
      attachments:
          json['attachments'] != null
              ? Map<String, dynamic>.from(json['attachments'])
              : null,
      revision: json['revision'],
    );

    if (json['displayname'] != null) {
      responseEntry.displayname = Translation.fromJson(
        Map<String, dynamic>.from(json['displayname']),
      );
    }
    if (json['description'] != null) {
      responseEntry.description = Translation.fromJson(
        Map<String, dynamic>.from(json['description']),
      );
    }

    return responseEntry;
  }

  /// Converts the ResponseEntry object to a JSON object.
  Map<String, dynamic> toJson() {
    return {
      'email': email,
      'msisdn': msisdn,
      'is_email_verified': isEmailVerified,
      'is_msisdn_verified': isMsisdnVerified,
      'force_password_change': forcePasswordChange,
      'password': password,
      'workflow_shortname': workflowShortname,
      'state': state,
      'is_open': isOpen,
      'uuid': uuid,
      'shortname': shortname,
      'subpath': subpath,
      'is_active': isActive,
      'tags': tags?.toList(),
      'created_at': createdAt,
      'updated_at': updatedAt,
      'owner_shortname': ownerShortname,
      'payload': payload?.toJson(),
      'acl': acl,
      'attachments': attachments,
      'displayname': displayname?.toJson(),
      'description': description?.toJson(),
      if (revision != null) 'revision': revision,
    };
  }
}
