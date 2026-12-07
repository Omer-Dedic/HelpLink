import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:helplink_sms/helplink_sms.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('ba.helplink/sms');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  Future<SmsResult> sendWith(Object? Function(MethodCall) handler) {
    messenger.setMockMethodCallHandler(channel, (call) async => handler(call));
    return HelplinkSms.send('+38761000000', 'SOS');
  }

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('Šalje broj, poruku i timeout nativnoj strani', () async {
    MethodCall? seen;
    await sendWith((c) {
      seen = c;
      return 'sent';
    });
    expect(seen!.method, 'send');
    expect(seen!.arguments, {'phone': '+38761000000', 'message': 'SOS', 'timeoutMs': 20000});
  });

  test('Mapira rezultate nativne strane', () async {
    expect(await sendWith((_) => 'sent'), SmsResult.sent);
    expect(await sendWith((_) => 'queued'), SmsResult.queued);
    expect(await sendWith((_) => 'no_permission'), SmsResult.noPermission);
    expect(await sendWith((_) => 'failed'), SmsResult.failed);
    expect(await sendWith((_) => throw PlatformException(code: 'X')), SmsResult.failed);
  });

  test('Bez registrovanog plugina vraća failed umjesto izuzetka', () async {
    expect(await HelplinkSms.send('+38761000000', 'SOS'), SmsResult.failed);
  });
}
