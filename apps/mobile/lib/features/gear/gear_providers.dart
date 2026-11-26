import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase/supabase_client.dart';

/// Gear rows are personal and RLS-scoped by user, so the app reads and writes
/// `gear_items` directly (same as dive logs) instead of going through the API.
final gearItemsProvider = FutureProvider<List<GearItem>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final user = ref.watch(currentUserProvider);
  if (user == null) return const [];
  final data = await client
      .from('gear_items')
      .select()
      .eq('user_id', user.id)
      .order('name');
  return (data as List)
      .map((e) => GearItem.fromJson(e as Map<String, dynamic>))
      .toList();
});

/// Items whose service interval has passed, or that have done 50 dives since
/// the last service.
final gearServiceDueProvider = FutureProvider<List<GearItem>>((ref) async {
  final items = await ref.watch(gearItemsProvider.future);
  return items.where((g) => g.isDue).toList();
});

class GearItem {
  const GearItem({
    required this.id,
    required this.name,
    required this.gearType,
    required this.divesSinceService,
    this.brand,
    this.lastServiceDate,
    this.serviceIntervalMonths,
  });

  final String id;
  final String name;
  final String gearType;
  final int divesSinceService;
  final String? brand;
  final DateTime? lastServiceDate;
  final int? serviceIntervalMonths;

  /// Next service date, when the item carries both a last service and an
  /// interval.
  DateTime? get dueDate {
    final last = lastServiceDate;
    final months = serviceIntervalMonths;
    if (last == null || months == null || months <= 0) return null;
    return DateTime(last.year, last.month + months, last.day);
  }

  bool get isDue {
    final due = dueDate;
    if (due != null) {
      final today = DateTime.now();
      return !due.isAfter(DateTime(today.year, today.month, today.day));
    }
    return divesSinceService >= 50;
  }

  factory GearItem.fromJson(Map<String, dynamic> json) => GearItem(
        id: json['id'] as String,
        name: json['name'] as String,
        gearType: json['gear_type'] as String? ?? 'other',
        divesSinceService:
            (json['dives_since_service'] as num?)?.toInt() ?? 0,
        brand: json['brand'] as String?,
        lastServiceDate: json['last_service_date'] != null
            ? DateTime.tryParse(json['last_service_date'] as String)
            : null,
        serviceIntervalMonths:
            (json['service_interval_months'] as num?)?.toInt(),
      );
}
