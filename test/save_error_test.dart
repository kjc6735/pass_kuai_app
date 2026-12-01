import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pass_kuai/api/save_error.dart';
import 'package:pass_kuai/service/vocab_service.dart';

DioException _status(int code) => DioException(
  requestOptions: RequestOptions(path: '/vocab/words'),
  response: Response(
    requestOptions: RequestOptions(path: '/vocab/words'),
    statusCode: code,
  ),
  type: DioExceptionType.badResponse,
);

void main() {
  test('분석 결과가 만료돼 404가 오면 다시 분석하라고 안내한다', () {
    expect(
      friendlySaveErrorMessage(_status(404)),
      '분석한 지 오래돼서 저장할 수 없어요. 다시 분석해 주세요.',
    );
  });

  test('저장 출처가 없는 문장은 다시 분석하라고 안내한다', () {
    expect(
      friendlySaveErrorMessage(const VocabSourceMissingException()),
      '이 문장은 저장할 수 없어요. 다시 분석해 주세요.',
    );
  });

  test('네트워크 오류는 연결 문구를 보여 준다', () {
    final e = DioException(
      requestOptions: RequestOptions(path: '/x'),
      type: DioExceptionType.connectionError,
    );

    expect(friendlySaveErrorMessage(e), '인터넷 연결을 확인해 주세요.');
  });

  test('그 밖의 실패는 일반 저장 실패 문구', () {
    expect(
      friendlySaveErrorMessage(StateError('boom')),
      '저장하지 못했어요. 잠시 후 다시 시도해 주세요.',
    );
  });
}
