import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/utils/error_message.dart';
import '../../auth/application/auth_notifier.dart';
import '../../auth/domain/user.dart';
import '../data/jobs_repository.dart';
import '../domain/job.dart';

final jobsRepositoryProvider = Provider<JobsRepository>((ref) {
  return JobsRepository(dio: ref.read(dioProvider));
});

class JobsState {
  const JobsState({
    required this.items,
    required this.allItems,
    this.statusFilter = 'All',
    this.visitStatusFilter = 'All',
    this.search = '',
  });

  final List<Job> items;
  final List<Job> allItems;
  final String statusFilter;

  /// 'All' or a `visit_status` (Planned / Pending / Rescheduled / Completed).
  final String visitStatusFilter;
  final String search;

  JobsState copyWith({
    List<Job>? items,
    List<Job>? allItems,
    String? statusFilter,
    String? visitStatusFilter,
    String? search,
  }) {
    return JobsState(
      items: items ?? this.items,
      allItems: allItems ?? this.allItems,
      statusFilter: statusFilter ?? this.statusFilter,
      visitStatusFilter: visitStatusFilter ?? this.visitStatusFilter,
      search: search ?? this.search,
    );
  }
}

final jobsProvider = AsyncNotifierProvider<JobsNotifier, JobsState>(
  JobsNotifier.new,
);

class JobsNotifier extends AsyncNotifier<JobsState> {
  JobsRepository get _repo => ref.read(jobsRepositoryProvider);

  /// User-facing message of the last failed action (create, advance, …).
  String? lastError;

  bool _fail(Object e) {
    lastError = friendlyErrorMessage(e);
    return false;
  }

  int? _scopedUserId([User? user]) {
    final auth = user ?? ref.read(authProvider).valueOrNull?.user;
    if (auth == null) return null;
    final role = auth.role.toLowerCase();
    if (role == 'technician' && auth.id != 0) return auth.id;
    return null;
  }

  @override
  Future<JobsState> build() async {
    final authState = ref.watch(authProvider);
    final user = authState.valueOrNull?.user;
    if (user == null) {
      return const JobsState(items: [], allItems: []);
    }

    final items = _sorted(await _repo.fetchJobs(userId: _scopedUserId(user)));
    return JobsState(items: items, allItems: items);
  }

  Future<void> setFilter(String status) => _reload(status: status);

  Future<void> setVisitStatusFilter(String visitStatus) =>
      _reload(visitStatus: visitStatus);

  Future<void> search(String query) async {
    final prev = state.valueOrNull;
    if (prev == null) return;
    final nextQuery = query.trim();
    state = AsyncData(_applySearch(prev.copyWith(search: nextQuery)));
  }

  Future<void> refresh() => _reload();

  /// Refetches with the current filters, overriding any given here.
  Future<void> _reload({String? status, String? visitStatus}) async {
    final current = state.valueOrNull;
    final jobStatus = status ?? current?.statusFilter ?? 'All';
    final visit = visitStatus ?? current?.visitStatusFilter ?? 'All';
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final items = _sorted(
        await _repo.fetchJobs(
          status: jobStatus,
          visitStatus: visit == 'All' ? null : visit,
          userId: _scopedUserId(),
        ),
      );
      return _applySearch(
        JobsState(
          items: items,
          allItems: items,
          statusFilter: jobStatus,
          visitStatusFilter: visit,
          search: current?.search ?? '',
        ),
      );
    });
  }

  Future<bool> create(Map<String, dynamic> payload) async {
    try {
      await _repo.create(payload);
      await refresh();
      return true;
    } catch (e) {
      return _fail(e);
    }
  }

  Future<bool> advanceStatus(String id, String next) async {
    try {
      await _repo.advanceStatus(id, next);
      await refresh();
      return true;
    } catch (e) {
      return _fail(e);
    }
  }

  Future<bool> cancelJob(String id, {String? reason}) async {
    try {
      await _repo.cancel(id, reason: reason);
      await refresh();
      return true;
    } catch (e) {
      return _fail(e);
    }
  }

  Future<bool> deleteJob(String id) async {
    try {
      await _repo.delete(id);
      await refresh();
      return true;
    } catch (e) {
      return _fail(e);
    }
  }

  Future<Job?> fetchDetail(String id) async {
    try {
      return await _repo.fetchById(id);
    } catch (e) {
      _fail(e);
      return null;
    }
  }

  /// Closes a visit, recording [pumpIds] as serviced (see [JobsRepository.close]).
  Future<bool> closeJob(String id, {List<int>? pumpIds}) async {
    try {
      await _repo.close(id, pumpIds: pumpIds);
      await refresh();
      return true;
    } catch (e) {
      return _fail(e);
    }
  }

  /// Edits a visit (PUT /jobs/:id). Send only the fields that change.
  Future<bool> updateJob(String id, Map<String, dynamic> payload) async {
    try {
      await _repo.update(id, payload);
      await refresh();
      return true;
    } catch (e) {
      return _fail(e);
    }
  }

  Future<bool> updateServicedPumps(
    String id, {
    required List<int> pumpIds,
    String? servicedOn,
  }) async {
    try {
      await _repo.updateServicedPumps(
        id,
        pumpIds: pumpIds,
        servicedOn: servicedOn,
      );
      return true;
    } catch (e) {
      return _fail(e);
    }
  }

  Future<bool> uploadAndLinkImages(
    String jobId,
    List<({String path, String name})> files,
  ) async {
    try {
      for (final f in files) {
        final meta = await _repo.uploadImage(jobId, f.path, f.name);
        if (meta == null) continue;
        await _repo.linkImage(jobId, {
          'file_name': (meta['original_name'] ?? f.name).toString(),
          'file_url': meta['file_url'].toString(),
          'mime_type': ?meta['mime_type'],
          'file_size_bytes': ?meta['file_size_bytes'],
        });
      }
      return true;
    } catch (e) {
      return _fail(e);
    }
  }

  /// Technicians see their visits by visit date (soonest first, undated
  /// last); the office list keeps the server order.
  List<Job> _sorted(List<Job> jobs) {
    if (_scopedUserId() == null) return jobs;
    final list = [...jobs];
    list.sort((a, b) {
      final da = a.visitDay;
      final db = b.visitDay;
      if (da == null && db == null) return 0;
      if (da == null) return 1;
      if (db == null) return -1;
      return da.compareTo(db);
    });
    return list;
  }

  /// Applies the search text and the visit-status filter. The visit status
  /// is also filtered here because the technician endpoint
  /// (jobs/by-user) may ignore the `visit_status` query parameter.
  JobsState _applySearch(JobsState state) {
    final query = state.search.trim().toLowerCase();
    final visit = state.visitStatusFilter;
    final filtered = state.allItems.where((job) {
      if (visit != 'All' && job.visitStatus != visit) return false;
      if (query.isEmpty) return true;
      return [
        job.id,
        job.title,
        job.status,
        job.priority,
        job.category,
        job.visitStatus,
        job.clientName,
        job.displayPlantName,
        job.plantLocation ?? '',
        job.contactPerson ?? '',
        job.remarks ?? '',
        job.amcId ?? '',
        job.technicianDisplayName,
        job.description,
      ].any((value) => value.toLowerCase().contains(query));
    }).toList();
    return state.copyWith(items: filtered);
  }
}
