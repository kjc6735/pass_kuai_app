import 'package:dio/dio.dart';
import 'package:pass_kuai/api/api_error.dart';
import 'package:pass_kuai/service/vocab_service.dart';

String friendlySaveErrorMessage(Object error) {
  if (error is VocabSourceMissingException) {
    return '이 문장은 저장할 수 없어요. 다시 분석해 주세요.';
  }
  if (error is DioException && error.response?.statusCode == 404) {
    return '분석한 지 오래돼서 저장할 수 없어요. 다시 분석해 주세요.';
  }
  if (error is DioException) return friendlyErrorMessage(error);
  return '저장하지 못했어요. 잠시 후 다시 시도해 주세요.';
}
