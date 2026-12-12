import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/export_layout/layout_model.dart';
import 'package:flutter_education_app/features/certificates/studio/cert_engine_studio.dart';

void main() {
  setUp(() => AppConfig.lang = 'en');

  test('a layer with an empty stored name still gets a readable name', () {
    expect(certLayerName(LayoutElement(id: 'a', kind: 'text', name: '', value: 'Certificate of completion')), 'Certificate of completion');
    expect(certLayerName(LayoutElement(id: 'b', kind: 'line', name: '  ')), 'Line');
    expect(certLayerName(LayoutElement(id: 'c', kind: 'text', name: 'Title', value: 'x')), 'Title');
    expect(certLayerName(LayoutElement(id: 'd', kind: 'text', value: 'y' * 40)).length, 29);
  });
}
