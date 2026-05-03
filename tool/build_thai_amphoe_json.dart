// Generates assets/data/thai_amphoe.json from open geography JSON.
// Run from repo root: dart run tool/build_thai_amphoe_json.dart
//
// Output shape per province:
//   [ {"th": "<district Thai>", "en": "<district English>"}, ... ]
//
// Legal / attribution: see docs/THIRD_PARTY_NOTICES.md

import 'dart:convert';
import 'dart:io';

const String _provincesUrl =
    'https://raw.githubusercontent.com/thailand-geography-data/thailand-geography-json/main/src/provinces.json';
const String _districtsUrl =
    'https://raw.githubusercontent.com/thailand-geography-data/thailand-geography-json/main/src/districts.json';

Future<void> main() async {
  final HttpClient client = HttpClient();
  try {
    final dynamic provincesRaw = await _fetchJson(client, _provincesUrl);
    final dynamic districtsRaw = await _fetchJson(client, _districtsUrl);
    final List<dynamic> provinces = provincesRaw as List<dynamic>;
    final List<dynamic> districts = districtsRaw as List<dynamic>;

    final Map<int, String> codeToNameTh = <int, String>{};
    for (final dynamic p in provinces) {
      final Map<String, dynamic> m = p as Map<String, dynamic>;
      codeToNameTh[(m['provinceCode'] as num).toInt()] =
          m['provinceNameTh'] as String;
    }

    final Map<String, List<Map<String, String>>> byProvince =
        <String, List<Map<String, String>>>{};
    for (final dynamic d in districts) {
      final Map<String, dynamic> m = d as Map<String, dynamic>;
      final int code = (m['provinceCode'] as num).toInt();
      final String? provinceTh = codeToNameTh[code];
      if (provinceTh == null) continue;
      final String districtTh = m['districtNameTh'] as String;
      final String districtEn = m['districtNameEn'] as String;
      byProvince.putIfAbsent(provinceTh, () => <Map<String, String>>[]).add(
            <String, String>{'th': districtTh, 'en': districtEn},
          );
    }

    for (final List<Map<String, String>> list in byProvince.values) {
      list.sort(
        (Map<String, String> a, Map<String, String> b) =>
            a['th']!.compareTo(b['th']!),
      );
    }

    final Directory outDir = Directory('assets/data');
    if (!outDir.existsSync()) {
      outDir.createSync(recursive: true);
    }
    final File out = File('assets/data/thai_amphoe.json');
    const JsonEncoder enc = JsonEncoder.withIndent('  ');
    out.writeAsStringSync(enc.convert(byProvince));
    stderr.writeln('Wrote ${out.path} (${byProvince.length} provinces).');
  } finally {
    client.close(force: true);
  }
}

Future<dynamic> _fetchJson(HttpClient client, String url) async {
  final Uri uri = Uri.parse(url);
  final HttpClientRequest req = await client.getUrl(uri);
  final HttpClientResponse res = await req.close();
  if (res.statusCode != 200) {
    throw StateError('GET $url failed: ${res.statusCode}');
  }
  final String body = await utf8.decoder.bind(res).join();
  return json.decode(body);
}
