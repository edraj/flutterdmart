import 'package:dmart/src/enums/resource_type.dart';
import 'package:dmart/src/extensions/map_extension.dart';
import 'package:dmart/src/models/error.dart';
import 'package:dmart/src/models/status.dart';

/// How [Dmart.semanticSearch] matches: [vector] (the default) by meaning
/// alone, or [hybrid] (csdmart >= 1.7.14), which also runs the word search on
/// each typed word, so it finds misspellings, parts of words and codes. Hybrid
/// needs a space.
enum SemanticSearchMode { vector, hybrid }

/// What [Dmart.semanticSearch] asks `POST /managed/semantic-search`. The
/// server needs pgvector and an embedding provider.
class SemanticSearchRequest {
  SemanticSearchRequest({
    required this.query,
    this.spaceName,
    this.subpath,
    this.resourceTypes,
    this.limit,
    this.mode,
    this.search,
    this.facets,
  });

  /// What to look for, in plain words.
  final String query;
  final String? spaceName;

  /// A folder prefix.
  final String? subpath;
  final List<ResourceType>? resourceTypes;

  /// 1 to 100; the server's default is 10.
  final int? limit;
  final SemanticSearchMode? mode;

  /// `@field:value` selectors every hit must meet, written as in a listing's
  /// search (`@payload.body.brand:Apple @payload.body.price:[100 500]`); no
  /// plain words (csdmart >= 1.8.8).
  final String? search;

  /// Up to 10 fields whose values are counted over the matched entries:
  /// `@payload.body.brand`, `tags` (csdmart >= 1.8.8). The counts come back in
  /// [SemanticSearchResponse.facets].
  final List<String>? facets;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'query': query,
        'space_name': spaceName,
        'subpath': subpath,
        'resource_types': resourceTypes?.map((t) => t.wire).toList(),
        'limit': limit,
        'mode': mode?.name,
        'search': search,
        'facets': facets,
      }.withoutNulls();
}

/// One entry [Dmart.semanticSearch] found. [attributes] holds what the server
/// sends: `similarity` (0 to 1), `uri`, `displayname`, `space_name`, and in
/// hybrid mode `found_by`.
class SemanticSearchHit {
  SemanticSearchHit({
    required this.resourceType,
    required this.shortname,
    required this.subpath,
    required this.attributes,
  });

  final ResourceType resourceType;
  final String shortname;
  final String subpath;
  final Map<String, dynamic> attributes;

  /// How near the query the entry is, 0 to 1; null for one only the word
  /// search found.
  double? get similarity => (attributes['similarity'] as num?)?.toDouble();
  String? get uri => attributes['uri'] as String?;
  String? get spaceName => attributes['space_name'] as String?;

  /// In hybrid mode, which sides found it: `semantic`, `words`.
  List<String> get foundBy => (attributes['found_by'] as List<dynamic>? ?? const []).cast<String>();

  factory SemanticSearchHit.fromJson(Map<String, dynamic> json) => SemanticSearchHit(
        resourceType: ResourceType.fromWire(json['resource_type']),
        shortname: json['shortname'] as String? ?? '',
        subpath: json['subpath'] as String? ?? '',
        attributes: Map<String, dynamic>.from(json['attributes'] as Map? ?? const {}),
      );
}

/// One value of a facet and how many matched entries have it. [value] keeps
/// its JSON type (a string, a number or a bool).
class FacetCount {
  FacetCount({required this.value, required this.count});

  final Object? value;
  final int count;

  factory FacetCount.fromJson(Map<String, dynamic> json) =>
      FacetCount(value: json['value'], count: (json['count'] as num?)?.toInt() ?? 0);
}

/// What `POST /managed/semantic-search` answers.
class SemanticSearchResponse {
  SemanticSearchResponse({
    required this.status,
    this.error,
    required this.records,
    required this.returned,
    required this.matched,
    required this.facets,
  });

  final Status status;
  final Error? error;
  final List<SemanticSearchHit> records;
  final int returned;

  /// The entries the search read that the caller may read.
  final int matched;

  /// Each field asked for in [SemanticSearchRequest.facets], without its `@`,
  /// to its values, most frequent first, at most 50. A field with nothing to
  /// count is left out.
  final Map<String, List<FacetCount>> facets;

  factory SemanticSearchResponse.fromJson(Map<String, dynamic> json) {
    final attributes = json['attributes'] as Map? ?? const {};
    final facets = <String, List<FacetCount>>{};
    (attributes['facets'] as Map? ?? const {}).forEach((field, values) {
      facets[field as String] = (values as List<dynamic>)
          .map((v) => FacetCount.fromJson(Map<String, dynamic>.from(v as Map)))
          .toList();
    });
    return SemanticSearchResponse(
      status: json['status'] == 'success' ? Status.success : Status.failed,
      error: json['error'] != null ? Error.fromJson(json['error']) : null,
      records: (json['records'] as List<dynamic>? ?? const [])
          .map((r) => SemanticSearchHit.fromJson(Map<String, dynamic>.from(r as Map)))
          .toList(),
      returned: (attributes['returned'] as num?)?.toInt() ?? 0,
      matched: (attributes['matched'] as num?)?.toInt() ?? 0,
      facets: facets,
    );
  }
}
