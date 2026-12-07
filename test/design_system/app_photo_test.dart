import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/design_system/theme/app_theme.dart';
import 'package:thanawia/design_system/widgets/app_listing_cards.dart';
import 'package:thanawia/design_system/widgets/app_photo.dart';

// AppPhoto: a photograph from a public address over the illustrated
// placeholder. The illustration must always be what the student falls back to.

Widget _host(Widget child) => MaterialApp(
  theme: AppTheme.light(),
  home: Scaffold(body: SizedBox(width: 300, height: 200, child: child)),
);

const _placeholder = AppPhotoPlaceholder(
  icon: Icons.person_outline,
  seed: 'Omar Nabil',
);

void main() {
  testWidgets('no address: the illustration', (tester) async {
    await tester.pumpWidget(_host(const AppPhoto(placeholder: _placeholder)));
    expect(find.byType(AppPhotoPlaceholder), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('a non-https address is never loaded', (tester) async {
    await tester.pumpWidget(
      _host(
        const AppPhoto(
          url: 'http://example.test/portrait.jpg',
          placeholder: _placeholder,
        ),
      ),
    );
    expect(find.byType(AppPhotoPlaceholder), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('an https address is requested, and the illustration stays '
      'while it loads and when it cannot be loaded', (tester) async {
    await tester.pumpWidget(
      _host(
        const AppPhoto(
          url: 'https://example.test/storage/teacher-photos/t/p.jpg',
          placeholder: _placeholder,
        ),
      ),
    );
    expect(find.byType(Image), findsOneWidget);
    // Loading: the placeholder is drawn.
    await tester.pump();
    expect(find.byType(AppPhotoPlaceholder), findsOneWidget);
    // The test environment has no network, so the load fails: still the
    // illustration, and no error is thrown into the layout.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    expect(find.byType(AppPhotoPlaceholder), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a center with only a logo shows it whole; a cover fills', (
    tester,
  ) async {
    // A page, not the fixed box: the card chooses its own height.
    Widget card({String? cover}) => MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: ListView(
          children: [
            AppCenterListCard(
              imageUrl: cover,
              logoUrl: 'https://example.test/logo.png',
              name: 'Test Center',
              areaLabel: 'Area',
              branchCountLabel: '1 branch',
              semanticLabel: 'Test Center',
              onTap: () {},
            ),
          ],
        ),
      ),
    );
    Image image() => tester.widget<Image>(find.byType(Image));
    // The provider is wrapped so a camera original is not decoded whole.
    String address() =>
        ((image().image as ResizeImage).imageProvider as NetworkImage).url;

    await tester.pumpWidget(card());
    expect(image().fit, BoxFit.contain);
    expect(address(), endsWith('logo.png'));
    expect((image().image as ResizeImage).width, AppPhoto.maxDecodedWidth);

    await tester.pumpWidget(card(cover: 'https://example.test/cover.jpg'));
    expect(image().fit, BoxFit.cover);
    expect(address(), endsWith('cover.jpg'));
  });

  testWidgets('a teacher photograph is cropped towards the face; other '
      'photographs from the middle', (tester) async {
    await tester.pumpWidget(
      _host(
        AppTeacherListCard(
          imageUrl: 'https://example.test/p.jpg',
          name: 'Omar Nabil',
          subject: 'Physics',
          semanticLabel: 'Omar Nabil, Physics',
          onTap: () {},
        ),
      ),
    );
    expect(
      tester.widget<Image>(find.byType(Image)).alignment,
      AppPhoto.portraitAlignment,
    );

    await tester.pumpWidget(
      _host(
        const AppPhoto(
          url: 'https://example.test/cover.jpg',
          placeholder: _placeholder,
        ),
      ),
    );
    expect(
      tester.widget<Image>(find.byType(Image)).alignment,
      Alignment.center,
    );
  });

  testWidgets('cards accept a photograph address and keep their layout', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        AppTeacherListCard(
          imageUrl: 'https://example.test/p.jpg',
          name: 'Omar Nabil',
          subject: 'Physics',
          semanticLabel: 'Omar Nabil, Physics',
          onTap: () {},
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Omar Nabil'), findsOneWidget);
    expect(find.byType(AppPhoto), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
