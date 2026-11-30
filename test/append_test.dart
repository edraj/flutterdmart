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

  test('append sends lines as one append record', () async {
    final recorder = serve({
      'status': 'success',
      'records': [
        {
          'resource_type': 'data_asset',
          'uuid': 'u-1',
          'shortname': 'events',
          'subpath': '/logs',
          'attributes': {'appended': 2, 'length': 24, 'checksum': 'ab'},
        },
      ],
    });
    final (res, err) = await Dmart.append(
      spaceName: 'demo',
      subpath: '/logs',
      shortname: 'events',
      resourceType: ResourceType.dataAsset,
      lines: [
        {'a': 1},
        'two',
      ],
    );
    expect(err, isNull);
    expect(res, {'appended': 2, 'length': 24, 'checksum': 'ab'});
    expect(recorder.sent.single.$1, '/managed/request');
    expect(recorder.sent.single.$2, {
      'space_name': 'demo',
      'request_type': 'append',
      'records': [
        {
          'resource_type': 'data_asset',
          'shortname': 'events',
          'subpath': '/logs',
          'attributes': {
            'lines': [
              {'a': 1},
              'two',
            ],
          },
        },
      ],
    });
  });

  test('append sends csv rows as they are', () async {
    final recorder = serve({'status': 'success', 'records': []});
    await Dmart.append(
      spaceName: 'demo',
      subpath: '/people',
      shortname: 'list',
      resourceType: ResourceType.csv,
      rows: [
        ['sara', 2],
        ['omar', null],
      ],
    );
    final body = recorder.sent.single.$2 as Map<String, dynamic>;
    expect((body['records'] as List).single['attributes'], {
      'rows': [
        ['sara', 2],
        ['omar', null],
      ],
    });
  });

  test('append takes one of lines or rows', () {
    serve({'status': 'success', 'records': []});
    expect(
      () => Dmart.append(spaceName: 'demo', subpath: '/logs', shortname: 'e', resourceType: ResourceType.dataAsset),
      throwsArgumentError,
    );
  });
}
