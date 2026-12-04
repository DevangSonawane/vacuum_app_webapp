import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../domain/plant.dart';

final plantsRepositoryProvider = Provider<PlantsRepository>((ref) {
  return PlantsRepository(dio: ref.read(dioProvider));
});

/// Plants of one client. Invalidate after create / update / delete.
final clientPlantsProvider = FutureProvider.autoDispose
    .family<List<Plant>, int>(
      (ref, clientId) =>
          ref.read(plantsRepositoryProvider).fetchPlants(clientId: clientId),
    );

class PlantsRepository {
  PlantsRepository({required Dio dio}) : _dio = dio;

  final Dio _dio;

  Future<List<Plant>> fetchPlants({int? clientId, String search = ''}) async {
    final res = await _dio.get(
      'plants',
      queryParameters: {
        'client_id': ?clientId,
        if (search.trim().isNotEmpty) 'search': search.trim(),
      },
    );
    final data = _asMap(res.data)['data'];
    if (data is! List) return const [];
    return data.whereType<Map>().map((e) => Plant.fromJson(_asMap(e))).toList();
  }

  Future<Plant> create(Map<String, dynamic> payload) async {
    final res = await _dio.post('plants', data: payload);
    return Plant.fromJson(_asMap(_asMap(res.data)['data']));
  }

  Future<void> update(int id, Map<String, dynamic> payload) =>
      _dio.put('plants/$id', data: payload);

  Future<void> delete(int id) => _dio.delete('plants/$id');

  static Map<String, dynamic> _asMap(dynamic v) {
    if (v is Map<String, dynamic>) return v;
    if (v is Map) return v.map((k, val) => MapEntry(k.toString(), val));
    return <String, dynamic>{};
  }
}
