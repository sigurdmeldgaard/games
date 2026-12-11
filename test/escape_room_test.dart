import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:playbox/games/escape_room/escape_room_os_game.dart';

void main() {
  group('EscapeRoomOsGame', () {
    testWidgets('inactivity triggers Pirate Fish screensaver and tap wakes login',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const MaterialApp(
          home: EscapeRoomOsGame(
            screensaverTimeout: Duration(milliseconds: 250),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Kaptajn Fisk'), findsOneWidget);

      // Wait past inactivity timeout -> screensaver activates
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(const ValueKey('screensaver_wake_area')), findsOneWidget);

      // Tap wakes back to login screen
      await tester.tap(find.byKey(const ValueKey('screensaver_wake_area')));
      await tester.pump();
      expect(find.text('Kaptajn Fisk'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'rejects wrong password, accepts FISKEBASSE, opens desktop icons, and locks cleanly',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1024, 768));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          const MaterialApp(home: EscapeRoomOsGame()),
        );
        await tester.pump();

        // Wrong password rejected
        await tester.enterText(
          find.byKey(const ValueKey('os_password_field')),
          'FORKERT',
        );
        await tester.tap(find.byKey(const ValueKey('os_login_button')));
        await tester.pump();
        expect(find.text('Forkert adgangskode! Prøv igen...'), findsOneWidget);
        expect(find.text('PiratOS'), findsNothing);

        // Correct password unlocks desktop
        await tester.enterText(
          find.byKey(const ValueKey('os_password_field')),
          'FISKEBASSE',
        );
        await tester.tap(find.byKey(const ValueKey('os_login_button')));
        await tester.pumpAndSettle();

        expect(find.text('PiratOS'), findsOneWidget);
        expect(find.text('Skattekort'), findsOneWidget);
        expect(find.text('Hemmelig fil'), findsOneWidget);
        expect(find.text('Beskeder'), findsOneWidget);
        expect(find.text('Billeder'), findsOneWidget);
        expect(find.text('Pengeskab'), findsOneWidget);
        expect(find.text('Papirkurv'), findsOneWidget);

        // Open a placeholder desktop icon and close window
        await tester.tap(find.byKey(const ValueKey('desktop_icon_map')));
        await tester.pumpAndSettle();
        expect(find.text('Skattekort (pladsholder)'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('close_window_btn')));
        await tester.pumpAndSettle();
        expect(find.text('Skattekort (pladsholder)'), findsNothing);

        // Lock via Start menu returns to login screen
        await tester.tap(find.byKey(const ValueKey('os_start_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Lås computer (Log ud)'));
        await tester.pump();
        expect(find.text('Kaptajn Fisk'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
