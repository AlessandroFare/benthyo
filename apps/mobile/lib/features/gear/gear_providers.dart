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
    this.tankSizeL,
    this.cylinderMaterial,
    this.lastHydroDate,
    this.lastVipDate,
  });

  final String id;
  final String name;
  final String gearType;
  final int divesSinceService;
  final String? brand;
  final DateTime? lastServiceDate;
  final int? serviceIntervalMonths;

  /// Cylinder (tank) facts, null on every other kind of gear.
  final double? tankSizeL;
  final String? cylinderMaterial;
  final DateTime? lastHydroDate;
  final DateTime? lastVipDate;

  /// Next service date, when the item carries both a last service and an
  /// interval.
  DateTime? get dueDate {
    final last = lastServiceDate;
    final months = serviceIntervalMonths;
    if (last == null || months == null || months <= 0) return null;
    return DateTime(last.year, last.month + months, last.day);
  }

  /// A cylinder's hydrostatic test is due 5 years after the last one and its
  /// visual inspection 12 months after; past either date it must not be filled.
  DateTime? get hydroDueDate => _plusYears(lastHydroDate, 5);
  DateTime? get vipDueDate => _plusYears(lastVipDate, 1);

  bool get isDue {
    final today = DateTime.now();
    final today0 = DateTime(today.year, today.month, today.day);
    final due = dueDate;
    if (due != null) {
      if (!due.isAfter(today0)) return true;
    } else if (divesSinceService >= 50) {
      return true;
    }
    final hydro = hydroDueDate;
    if (hydro != null && !hydro.isAfter(today0)) return true;
    final vip = vipDueDate;
    return vip != null && !vip.isAfter(today0);
  }

  factory GearItem.fromJson(Map<String, dynamic> json) => GearItem(
        id: json['id'] as String,
        name: json['name'] as String,
        gearType: json['gear_type'] as String? ?? 'other',
        divesSinceService:
            (json['dives_since_service'] as num?)?.toInt() ?? 0,
        brand: json['brand'] as String?,
        lastServiceDate: _parseDate(json['last_service_date']),
        serviceIntervalMonths:
            (json['service_interval_months'] as num?)?.toInt(),
        tankSizeL: (json['tank_size_l'] as num?)?.toDouble(),
        cylinderMaterial: json['cylinder_material'] as String?,
        lastHydroDate: _parseDate(json['last_hydro_date']),
        lastVipDate: _parseDate(json['last_vip_date']),
      );
}

DateTime? _parseDate(Object? raw) =>
    raw is String ? DateTime.tryParse(raw) : null;

DateTime? _plusYears(DateTime? date, int years) =>
    date == null ? null : DateTime(date.year + years, date.month, date.day);
