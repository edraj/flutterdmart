import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dmart/dmart.dart';
import 'package:dmart/src/exceptions.dart';
import 'package:flutter_test/flutter_test.dart';

/// Keeps each request's path, body and headers, and answers it with [answer].
class _Recorder implements HttpClientAdapter {
  _Recorder(this.answer, [this.statusCode = 200]);

  final Map<String, dynamic> answer;
  final int statusCode;
  final sent = <(String, dynamic, Map<String, dynamic>)>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    sent.add((options.path, options.data, options.headers));
    return ResponseBody.fromString(
      jsonEncode(answer),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  _Recorder serve(Map<String, dynamic> answer, {int statusCode = 200, String? token = 'tok'}) {
    final recorder = _Recorder(answer, statusCode);
    Dmart.initDmart(dio: Dio(BaseOptions(baseUrl: 'http://dmart.test'))..httpClientAdapter = recorder);
    Dmart.token = token;
    return recorder;
  }

  final found = {
    'status': 'success',
    'records': [
      {
        'resource_type': 'content',
        'uuid': 'u-1',
        'shortname': 'pubg_60uc',
        'subpath': '/denominations',
        'attributes': {
          'is_active': true,
          'payload': {
            'content_type': 'json',
            'schema_shortname': 'denomination',
            'body': {'rank': 1},
          },
        },
      },
    ],
    'attributes': {'total': 1, 'returned': 1},
  };

  test('execute sends the saved query\'s address, its parameters and the paging', () async {
    final recorder = serve(found);
    final (res, err) = await Dmart.execute(
      spaceName: 'applications',
      subpath: '/configurations',
      shortname: 'app_denominations',
      params: {'denominations': 'pubg_60uc|pubg_325uc'},
      limit: 100,
      offset: 0,
    );
    expect(err, isNull);
    expect(res!.records!.single.shortname, 'pubg_60uc');
    expect(res.attributes!.total, 1);
    final (path, body, headers) = recorder.sent.single;
    expect(path, '/managed/excute/query/applications');
    expect(body, {
      'resource_type': 'content',
      'subpath': '/configurations',
      'shortname': 'app_denominations',
      'attributes': {'denominations': 'pubg_60uc|pubg_325uc', 'limit': 100, 'offset': 0},
    });
    expect(headers['Authorization'], 'Bearer tok');
  });

  test('execute leaves out the paging it was not given', () async {
    final recorder = serve(found);
    await Dmart.execute(spaceName: 'applications', subpath: '/configurations', shortname: 'app_epay_vouchers');
    expect((recorder.sent.single.$2 as Map<String, dynamic>)['attributes'], <String, dynamic>{});
  });

  test('execute runs on the public route without a token', () async {
    final recorder = serve(found, token: null);
    final (res, err) = await Dmart.execute(
      spaceName: 'applications',
      subpath: '/configurations',
      shortname: 'app_epay_vouchers',
      scope: 'public',
    );
    expect(err, isNull);
    expect(res!.records, hasLength(1));
    expect(recorder.sent.single.$1, '/public/excute/query/applications');
  });

  test('execute on the managed route needs a token', () {
    serve(found, token: null);
    expect(
      () => Dmart.execute(spaceName: 'applications', subpath: '/configurations', shortname: 'q'),
      throwsA(isA<DmartException>()),
    );
  });

  test('execute answers the server\'s error', () async {
    serve({
      'status': 'failed',
      'error': {'type': 'request', 'code': 404, 'message': 'task not found'},
    }, statusCode: 404);
    final (res, err) = await Dmart.execute(
      spaceName: 'applications',
      subpath: '/configurations',
      shortname: 'nope',
      scope: 'public',
    );
    expect(res, isNull);
    expect(err!.code, 404);
    expect(err.message, 'task not found');
  });
}
