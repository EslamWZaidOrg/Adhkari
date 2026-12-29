import 'package:adhkari/core/settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('the suggestion to send a dhikr', () {
    test('comes at most once a day', () {
      const offer = SendOffer();
      expect(offer.mayShowOn('2026-03-10'), isTrue);
      final shown = offer.shownOn('2026-03-10');
      expect(shown.mayShowOn('2026-03-10'), isFalse);
      expect(shown.mayShowOn('2026-03-11'), isTrue);
    });

    test(
      'stops after three dismissals in a row, until something is shared',
      () {
        var offer = const SendOffer();
        for (var day = 1; day <= SendOffer.maxDismissals; day++) {
          expect(offer.mayShowOn('2026-03-0$day'), isTrue);
          offer = offer.shownOn('2026-03-0$day').dismissed();
        }
        expect(offer.mayShowOn('2026-03-09'), isFalse);
        expect(offer.shared().mayShowOn('2026-03-09'), isTrue);
      },
    );

    test('a share breaks the row', () {
      final offer = const SendOffer().dismissed().dismissed().shared();
      expect(offer.dismissed().mayShowOn('2026-03-10'), isTrue);
    });

    test('never comes once turned off', () {
      expect(
        const SendOffer(enabled: false).shared().mayShowOn('2026-03-10'),
        isFalse,
      );
    });

    test('is stored, and damaged values fall back', () {
      const offer = SendOffer(
        enabled: false,
        shownDay: '2026-03-10',
        dismissals: 2,
      );
      final back = AppSettings.fromJson(
        const AppSettings(sendOffer: offer).toJson(),
      ).sendOffer;
      expect(back.toJson(), offer.toJson());
      expect(
        SendOffer.fromJson(const {
          'enabled': 1,
          'shownDay': 2,
          'dismissals': -4,
        }).toJson(),
        const SendOffer().toJson(),
      );
      // Settings from before have neither.
      final old = const AppSettings().toJson()..remove('sendOffer');
      expect(AppSettings.fromJson(old).sendOffer.enabled, isTrue);
      expect(SharePrefs.fromJson(const {}).qr, isTrue);
      expect(
        SharePrefs.fromJson(const SharePrefs(qr: false).toJson()).qr,
        isFalse,
      );
    });
  });
}
