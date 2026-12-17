import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:http/http.dart' as http;

/// Routes browser stream requests through Fetch. Other requests use Dio's adapter.
class StreamingHttpAdapter implements HttpClientAdapter {
  StreamingHttpAdapter(this._defaultAdapter);

  final HttpClientAdapter _defaultAdapter;
  final http.Client _client = http.Client();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.responseType != ResponseType.stream) {
      return _defaultAdapter.fetch(options, requestStream, cancelFuture);
    }

    final request = http.AbortableRequest(
      options.method,
      options.uri,
      abortTrigger: cancelFuture,
    )..followRedirects = false;
    for (final entry in options.headers.entries) {
      if (entry.key.toLowerCase() != Headers.contentLengthHeader) {
        request.headers[entry.key] = entry.value.toString();
      }
    }
    if (requestStream != null) {
      final bytes = BytesBuilder(copy: false);
      await requestStream.forEach(bytes.add);
      request.bodyBytes = bytes.takeBytes();
    }

    try {
      final pending = _client.send(request);
      final timeout = options.connectTimeout;
      final response = timeout == null
          ? await pending
          : await pending.timeout(timeout);
      return ResponseBody(
        response.stream.map(Uint8List.fromList),
        response.statusCode,
        headers: response.headers.map((name, value) => MapEntry(name, [value])),
      );
    } on TimeoutException {
      throw DioException.connectionTimeout(
        timeout: options.connectTimeout!,
        requestOptions: options,
      );
    } on http.ClientException {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'Unable to connect to the server.',
      );
    }
  }

  @override
  void close({bool force = false}) {
    _client.close();
    _defaultAdapter.close(force: force);
  }
}
