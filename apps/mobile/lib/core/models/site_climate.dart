/// Monthly sea-surface temperature for one dive site.
///
/// Values come from a public climatology (NOAA MUR, 2003-2014), written by the
/// `site-climate` ETL. They are model averages, so every screen that shows one
/// labels it as a model and never as a measurement.
class SiteClimateMonth {
  const SiteClimateMonth({required this.month, required this.meanSstC});

  final int month;
  final double meanSstC;

  factory SiteClimateMonth.fromJson(Map<String, dynamic> json) {
    return SiteClimateMonth(
      month: (json['month'] as num).toInt(),
      meanSstC: (json['mean_sst_c'] as num).toDouble(),
    );
  }
}

class SiteClimate {
  const SiteClimate(this.months);

  /// Sorted by month; at most twelve entries.
  final List<SiteClimateMonth> months;

  bool get isEmpty => months.isEmpty;
  bool get isNotEmpty => months.isNotEmpty;

  factory SiteClimate.fromRows(List<Map<String, dynamic>> rows) {
    final months = rows.map(SiteClimateMonth.fromJson).toList()
      ..sort((a, b) => a.month.compareTo(b.month));
    return SiteClimate(months);
  }

  SiteClimateMonth? forMonth(int month) {
    for (final entry in months) {
      if (entry.month == month) return entry;
    }
    return null;
  }

  SiteClimateMonth? get warmest {
    if (months.isEmpty) return null;
    return months.reduce((a, b) => b.meanSstC > a.meanSstC ? b : a);
  }

  SiteClimateMonth? get coldest {
    if (months.isEmpty) return null;
    return months.reduce((a, b) => b.meanSstC < a.meanSstC ? b : a);
  }

  static const monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static String monthName(int month) =>
      month >= 1 && month <= 12 ? monthNames[month - 1] : '';
}
