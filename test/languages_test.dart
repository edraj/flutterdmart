import 'package:dmart/dmart.dart';
import 'package:flutter_test/flutter_test.dart' hide Description;

void main() {
  test('a translation reads and writes the other languages csdmart 1.9.0 keeps', () {
    final t = Translation.fromJson({'en': 'Hello', 'fr': 'Bonjour', 'syr': 'ܫܠܡܐ', 'cn': 'not a code', 'de': 3});
    expect(t.en, 'Hello');
    expect(t.others, {'fr': 'Bonjour', 'syr': 'ܫܠܡܐ'});
    expect(t['fr'], 'Bonjour');
    expect(t['en'], 'Hello');
    expect(t['de'], isNull);
    expect(t.toJson(), {'ar': null, 'en': 'Hello', 'ku': null, 'fr': 'Bonjour', 'syr': 'ܫܠܡܐ'});
  });

  test('displayname and description keep the other languages too', () {
    final d = Displayname.fromJson({'ar': 'مرحبا', 'es': 'Hola'});
    expect(d.others, {'es': 'Hola'});
    expect(d.toJson(), {'ar': 'مرحبا', 'en': null, 'ku': null, 'es': 'Hola'});
    final desc = Description(en: 'x', others: {'ja': 'エックス'});
    expect(desc.toJson()['ja'], 'エックス');
  });

  test('28 language codes, and a language for each', () {
    expect(languageCodes.length, 28);
    expect(languageCodes.take(3), ['en', 'ar', 'ku']);
    expect(Language.values.length, 28);
    expect(Language.values.byName('german'), Language.german);
    expect(Language.values.byName('syriac'), Language.syriac);
  });

  test("a record's revision is read", () {
    final entry = ResponseEntry.fromJson({
      'uuid': 'u1',
      'shortname': 'a',
      'subpath': '/docs',
      'is_active': true,
      'created_at': null,
      'updated_at': null,
      'owner_shortname': 'me',
      'revision': 7,
    });
    expect(entry.revision, 7);
    expect(ResponseRecordAttributes.fromJson({'revision': 3}).revision, 3);
    expect(ResponseRecordAttributes.fromJson({}).revision, isNull);
  });
}
