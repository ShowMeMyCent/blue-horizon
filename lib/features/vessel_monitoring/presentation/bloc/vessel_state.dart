part of 'vessel_bloc.dart';

enum VesselLoadStatus { initial, loading, ready, failure }

class VesselState extends Equatable {
  const VesselState({
    this.loadStatus = VesselLoadStatus.initial,
    this.vessels = const {},
    this.selectedId,
    this.query = '',
    this.statusFilter,
    this.evaluatedAt,
    this.error,
  });

  final VesselLoadStatus loadStatus;
  final Map<String, TrackedVessel> vessels;
  final String? selectedId;
  final String query;
  final VesselStatus? statusFilter;
  final DateTime? evaluatedAt;
  final String? error;

  TrackedVessel? get selected =>
      selectedId == null ? null : vessels[selectedId];

  /// Filtered list, emergencies first, then by name.
  List<TrackedVessel> get visible {
    final q = query.trim().toLowerCase();
    return vessels.values
        .where((v) => statusFilter == null || v.status == statusFilter)
        .where((v) =>
            q.isEmpty ||
            v.name.toLowerCase().contains(q) ||
            v.id.toLowerCase().contains(q))
        .toList()
      ..sort((a, b) {
        final p = a.status.priority.compareTo(b.status.priority);
        return p != 0 ? p : a.name.compareTo(b.name);
      });
  }

  VesselState copyWith({
    VesselLoadStatus? loadStatus,
    Map<String, TrackedVessel>? vessels,
    String? Function()? selectedId,
    String? query,
    VesselStatus? Function()? statusFilter,
    DateTime? evaluatedAt,
    String? Function()? error,
  }) =>
      VesselState(
        loadStatus: loadStatus ?? this.loadStatus,
        vessels: vessels ?? this.vessels,
        selectedId: selectedId != null ? selectedId() : this.selectedId,
        query: query ?? this.query,
        statusFilter: statusFilter != null ? statusFilter() : this.statusFilter,
        evaluatedAt: evaluatedAt ?? this.evaluatedAt,
        error: error != null ? error() : this.error,
      );

  @override
  List<Object?> get props => [
        loadStatus,
        vessels,
        selectedId,
        query,
        statusFilter,
        evaluatedAt,
        error
      ];
}
