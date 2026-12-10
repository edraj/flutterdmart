import 'package:dmart/src/models/translation.dart';

class Displayname {
  String? en;
  String? ar;
  String? ku;

  /// The other languages it holds (csdmart 1.9.0+), by code: `{'fr': 'Bonjour'}`.
  Map<String, String> others;

  Displayname({this.en, this.ar, this.ku, Map<String, String>? others}) : others = others ?? {};

  Displayname.fromJson(Map<String, dynamic> json) : others = Translation.othersIn(json) {
    en = json['en'];
    ar = json['ar'];
    ku = json['ku'];
  }

  /// Converts the Displayname object to a JSON object.
  Map<String, dynamic> toJson() {
    return {'ar': ar, 'en': en, 'ku': ku, ...others};
  }
}
