import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foto_sync_mobile/ui/bug_report_dialog.dart';

Future<void> pumpReportDialog(
  WidgetTester tester,
  BugReportDialog dialog,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () =>
                showDialog<void>(context: context, builder: (_) => dialog),
            child: const Text('Open report'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open report'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('requires a non-empty error description', (tester) async {
    var launchCount = 0;
    await pumpReportDialog(
      tester,
      BugReportDialog(
        readAppVersion: () async => '1.2.3',
        readAndroidVersion: () async => '17',
        openIssue: (_) async {
          launchCount++;
          return true;
        },
      ),
    );

    await tester.tap(find.text('Abrir GitHub'));
    await tester.pumpAndSettle();

    expect(find.text('Describe el error para continuar.'), findsOneWidget);
    expect(launchCount, 0);
  });

  testWidgets('opens the prefilled issue and closes on success', (
    tester,
  ) async {
    Uri? openedUri;
    await pumpReportDialog(
      tester,
      BugReportDialog(
        readAppVersion: () async => '1.2.3',
        readAndroidVersion: () async => '17',
        openIssue: (uri) async {
          openedUri = uri;
          return true;
        },
      ),
    );
    await tester.enterText(
      find.byKey(const Key('bug-report-description')),
      'La sincronización falla',
    );
    await tester.tap(find.text('Abrir GitHub'));
    await tester.pumpAndSettle();

    expect(
      openedUri?.queryParameters['body'],
      contains('La sincronización falla'),
    );
    expect(openedUri?.queryParameters['body'], contains('Lazo: 1.2.3'));
    expect(openedUri?.queryParameters['body'], contains('Android: 17'));
    expect(find.byType(BugReportDialog), findsNothing);
  });

  testWidgets('keeps the description when GitHub cannot open', (tester) async {
    await pumpReportDialog(
      tester,
      BugReportDialog(
        readAppVersion: () async => '1.2.3',
        readAndroidVersion: () async => '17',
        openIssue: (_) async => false,
      ),
    );
    await tester.enterText(
      find.byKey(const Key('bug-report-description')),
      'La sincronización falla',
    );
    await tester.tap(find.text('Abrir GitHub'));
    await tester.pumpAndSettle();

    expect(
      find.text('No se pudo abrir GitHub. Inténtalo de nuevo.'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<TextFormField>(
            find.byKey(const Key('bug-report-description')),
          )
          .controller
          ?.text,
      'La sincronización falla',
    );
  });
}
