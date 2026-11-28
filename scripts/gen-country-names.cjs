// Generates apps/mobile/lib/core/utils/country_names.dart from the landing's
// explore catalogue, so the app and the landing read the same country names.
const fs = require('fs');
const c = require('C:/Users/alefare/scuba/oceanlog/apps/landing/assets/explore/countries.json');
const m = {};
for (const r of c) m[r[0]] = r[2];
const keys = Object.keys(m).sort();
const lines = keys.map((k) => `  '${k}': ${JSON.stringify(m[k])},`).join('\n');

const out = `// GENERATED from apps/landing/assets/explore/countries.json — do not edit by
// hand. Regenerate with scripts/gen-country-names.cjs after an ETL refresh.
//
// ISO 3166-1 alpha-2 code -> English short name, the same names the landing's
// Explore chart shows. A code missing here falls back to the code itself.
const Map<String, String> kCountryNames = {
${lines}
};

/// English short name for an ISO alpha-2 [code]. Returns the code unchanged
/// when it is not in the catalogue, and an em dash for an empty value, so
/// callers never render a bare "AQ - AQ".
String countryName(String? code) {
  if (code == null || code.trim().isEmpty) return '—';
  final upper = code.trim().toUpperCase();
  return kCountryNames[upper] ?? upper;
}
`;
fs.writeFileSync('C:/Users/alefare/scuba/oceanlog/apps/mobile/lib/core/utils/country_names.dart', out);
console.log('wrote', keys.length, 'countries');
