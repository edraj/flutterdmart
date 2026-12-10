import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dmart/dmart.dart';
import 'package:flutter_test/flutter_test.dart';

/// Keeps each request's path and body, and answers it with [answer].
class _Recorder implements HttpClientAdapter {
  _Recorder(this.answer);

  final Map<String, dynamic> answer;
  final sent = <(String, dynamic)>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    sent.add((options.path, options.data));
    return ResponseBody.fromString(
      jsonEncode(answer),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  _Recorder serve(Map<String, dynamic> answer) {
    final recorder = _Recorder(answer);
    Dmart.initDmart(dio: Dio(BaseOptions(baseUrl: 'http://dmart.test'))..httpClientAdapter = recorder);
    Dmart.token = 'tok';
    return recorder;
  }

  test('semanticSearch sends the request and reads hits and facets', () async {
    final recorder = serve({
      'status': 'success',
      'records': [
        {
          'resource_type': 'content',
          'shortname': 'iphone',
          'subpath': '/products',
          'attributes': {
            'similarity': 0.82,
            'uri': 'dmart://shop/products/iphone',
            'space_name': 'shop',
            'found_by': ['semantic', 'words'],
          },
        },
      ],
      'attributes': {
        'returned': 1,
        'matched': 3,
        'facets': {
          'payload.body.brand': [
            {'value': 'Apple', 'count': 2},
            {'value': 'Oppo', 'count': 1},
          ],
          'payload.body.in_stock': [
            {'value': true, 'count': 3},
          ],
        },
      },
    });
    final (res, err) = await Dmart.semanticSearch(SemanticSearchRequest(
      query: 'phone with a good camera',
      spaceName: 'shop',
      resourceTypes: [ResourceType.content, ResourceType.dataAsset],
      mode: SemanticSearchMode.hybrid,
      search: '@payload.body.price:[100 500]',
      facets: ['@payload.body.brand', '@payload.body.in_stock'],
      limit: 5,
    ));
    expect(err, isNull);
    expect(recorder.sent.single.$1, '/managed/semantic-search');
    expect(recorder.sent.single.$2, {
      'query': 'phone with a good camera',
      'space_name': 'shop',
      'resource_types': ['content', 'data_asset'],
      'limit': 5,
      'mode': 'hybrid',
      'search': '@payload.body.price:[100 500]',
      'facets': ['@payload.body.brand', '@payload.body.in_stock'],
    });
    expect(res!.status, Status.success);
    expect(res.matched, 3);
    expect(res.records.single.similarity, 0.82);
    expect(res.records.single.spaceName, 'shop');
    expect(res.records.single.foundBy, ['semantic', 'words']);
    expect(res.facets['payload.body.brand']!.first.value, 'Apple');
    expect(res.facets['payload.body.brand']!.first.count, 2);
    expect(res.facets['payload.body.in_stock']!.single.value, true);
  });

  test('semanticSearch sends only what was given', () async {
    final recorder = serve({'status': 'success', 'records': [], 'attributes': {'returned': 0, 'matched': 0}});
    final (res, _) = await Dmart.semanticSearch(SemanticSearchRequest(query: 'refunds'));
    expect(recorder.sent.single.$2, {'query': 'refunds'});
    expect(res!.facets, isEmpty);
  });
}
