/// The language codes a translation may hold: csdmart 1.9.0+ keeps them all
/// and refuses any other key; an earlier server keeps en, ar and ku.
const List<String> languageCodes = [
  'en', 'ar', 'ku', 'fr', 'tr', 'de', 'es', 'it', 'pt', 'nl', 'ru', 'uk', 'pl',
  'el', 'sv', 'zh', 'ja', 'ko', 'hi', 'ur', 'bn', 'id', 'ms', 'fa', 'he', 'hy',
  'az', 'syr',
];

class Translation {
  final String? ar;
  final String? en;
  final String? ku;

  /// The other languages it holds (csdmart 1.9.0+), by code: `{'fr': 'Bonjour'}`.
  final Map<String, String> others;

  Translation({this.ar, this.en, this.ku, Map<String, String>? others}) : others = others ?? const {};

  factory Translation.fromJson(Map<String, dynamic> json) {
    return Translation(ar: json['ar'], en: json['en'], ku: json['ku'], others: othersIn(json));
  }

  /// The texts of [json] in the languages other than en, ar and ku.
  static Map<String, String> othersIn(Map<String, dynamic> json) => {
    for (final code in languageCodes.skip(3))
      if (json[code] is String) code: json[code] as String,
  };

  /// The text in the language [code], or null.
  String? operator [](String code) => switch (code) {
    'en' => en,
    'ar' => ar,
    'ku' => ku,
    _ => others[code],
  };

  /// Converts the request to a JSON object.
  Map<String, dynamic> toJson() {
    return {'ar': ar, 'en': en, 'ku': ku, ...others};
  }
}
