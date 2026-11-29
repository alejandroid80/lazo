# Android Error Reporting Implementation Plan

> **For agentic workers:** implement this plan task-by-task, in order, checking off each step as it lands. Steps use checkbox (`- [ ]`) syntax for tracking. Dispatch a fresh subagent per task where the tasks are independent (see dispatching-parallel-agents), otherwise execute inline with a review checkpoint after each task.

**Goal:** Hide Flutter's debug ribbon and let Android users open a privacy-limited, prefilled GitHub issue for `alejandroid80/lazo`.

**Architecture:** Keep issue URL construction in a pure helper and put the form, platform metadata lookup, and external-browser launch in a small dialog widget. The user reviews the prefilled issue and submits it on GitHub; the APK contains no GitHub credentials and sends no report automatically.

**Tech Stack:** Flutter/Dart, `flutter_test`, `url_launcher`, `package_info_plus`, `device_info_plus`.

---

## Files and responsibilities

- Modify `apps/mobile/lib/main.dart`: disable Flutter's debug banner.
- Modify `apps/mobile/lib/ui/status_screen.dart`: change the bug icon action and tooltip to open the report dialog.
- Create `apps/mobile/lib/support/bug_report.dart`: build an encoded GitHub issue URL from user description and app/Android versions.
- Create `apps/mobile/lib/ui/bug_report_dialog.dart`: collect a required description, retrieve version metadata, launch GitHub, and show retryable errors.
- Modify `apps/mobile/pubspec.yaml` and `apps/mobile/pubspec.lock`: add the three direct platform dependencies used by the dialog.
- Create `apps/mobile/test/support/bug_report_test.dart`: verify issue target, title, URL encoding, and report body.
- Create `apps/mobile/test/ui/bug_report_dialog_test.dart`: verify required input, URL launch, and recoverable launch failure.
- Modify `apps/mobile/test/widget_test.dart`: replace the old diagnostic-dialog expectation with the report-dialog action.
- Create `apps/mobile/test/main_test.dart`: verify the production `FotoSyncApp` builds its `MaterialApp` with the debug banner disabled.

## Task 1: Build and test the privacy-limited issue URL

**Files:**
- Create: `apps/mobile/lib/support/bug_report.dart`
- Create: `apps/mobile/test/support/bug_report_test.dart`

- [x] **Step 1: Add a failing URL-construction test**

Create `apps/mobile/test/support/bug_report_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:foto_sync_mobile/support/bug_report.dart';

void main() {
  test('builds a prefilled issue URL with only the report and versions', () {
    final uri = buildBugReportUri(
      description: 'La subida se queda en la cola',
      appVersion: '1.2.3',
      androidVersion: '17',
    );

    expect(uri.scheme, 'https');
    expect(uri.host, 'github.com');
    expect(uri.path, '/alejandroid80/lazo/issues/new');
    expect(uri.queryParameters['title'], 'Error en Lazo Android');
    expect(
      uri.queryParameters['body'],
      contains('La subida se queda en la cola'),
    );
    expect(uri.queryParameters['body'], contains('Lazo: 1.2.3'));
    expect(uri.queryParameters['body'], contains('Android: 17'));
  });
}
```

- [x] **Step 2: Run the focused test and confirm it fails because the helper is missing**

Run:

```sh
cd apps/mobile
"$HOME/tools/flutter/bin/flutter" test test/support/bug_report_test.dart --no-pub
```

Expected: compilation fails because `support/bug_report.dart` and `buildBugReportUri` do not exist yet.

- [x] **Step 3: Implement the pure URL builder**

Create `apps/mobile/lib/support/bug_report.dart`:

```dart
Uri buildBugReportUri({
  required String description,
  required String appVersion,
  required String androidVersion,
}) {
  final body = [
    '## Descripción',
    '',
    description.trim(),
    '',
    '## Entorno',
    '- Lazo: $appVersion',
    '- Android: $androidVersion',
  ].join('\n');

  return Uri.https(
    'github.com',
    '/alejandroid80/lazo/issues/new',
    {'title': 'Error en Lazo Android', 'body': body},
  );
}
```

- [x] **Step 4: Run the focused URL test**

Run the same command from Step 2.

Expected: the URL points to the Lazo repository and the decoded query fields contain the user description and versions.

## Task 2: Add the report dialog and its interaction tests

**Files:**
- Modify: `apps/mobile/pubspec.yaml`
- Modify: `apps/mobile/pubspec.lock`
- Create: `apps/mobile/lib/ui/bug_report_dialog.dart`
- Create: `apps/mobile/test/ui/bug_report_dialog_test.dart`

- [x] **Step 1: Add focused dialog tests with injected platform callbacks**

Create `apps/mobile/test/ui/bug_report_dialog_test.dart` with these three cases:

```dart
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
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => dialog,
            ),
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

  testWidgets('opens the prefilled issue and closes on success', (tester) async {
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

    expect(openedUri?.queryParameters['body'], contains('La sincronización falla'));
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

    expect(find.text('No se pudo abrir GitHub. Inténtalo de nuevo.'), findsOneWidget);
    expect(
      tester.widget<TextFormField>(
        find.byKey(const Key('bug-report-description')),
      ).controller?.text,
      'La sincronización falla',
    );
  });
}
```

- [x] **Step 2: Run the focused dialog test and confirm it fails because the dialog does not exist**

Run:

```sh
cd apps/mobile
"$HOME/tools/flutter/bin/flutter" test test/ui/bug_report_dialog_test.dart --no-pub
```

Expected: compilation fails because `BugReportDialog` does not exist yet.

- [x] **Step 3: Add platform dependencies**

Run:

```sh
cd apps/mobile
"$HOME/tools/flutter/bin/flutter" pub add url_launcher package_info_plus device_info_plus
```

Expected: `pubspec.yaml` and `pubspec.lock` contain the direct dependencies; no unrelated packages are manually edited.

- [x] **Step 4: Implement the dialog with explicit retryable failure states**

Create `apps/mobile/lib/ui/bug_report_dialog.dart` as a stateful dialog that:

- Has optional `readAppVersion`, `readAndroidVersion`, and `openIssue` callbacks for deterministic tests.
- Defaults those callbacks to `PackageInfo.fromPlatform().version`, `DeviceInfoPlugin().androidInfo.version.release`, and `launchUrl(uri, mode: LaunchMode.externalApplication)`.
- Shows a `LazoAlertDialog` titled `Reportar un error`, a multiline `TextFormField` with key `bug-report-description`, and a validator rejecting empty or whitespace-only text with `Describe el error para continuar.`.
- Uses the actions `Cancelar` and `Abrir GitHub`; explains that GitHub opens for the user to review and submit the issue.
- On submit, reads both versions, calls `buildBugReportUri`, and invokes `openIssue`.
- Closes only when `openIssue` returns `true`.
- When launch returns `false`, displays `No se pudo abrir GitHub. Inténtalo de nuevo.` and leaves the text field intact. When a plugin `PlatformException` is thrown, display `No se pudo preparar el reporte. Inténtalo de nuevo.` and preserve the text.
- Sends only the user's description and the two version strings; never collects or attaches photos, paths, pairing data, PC addresses, or logs.

- [x] **Step 5: Run the focused dialog and URL tests**

Run:

```sh
cd apps/mobile
"$HOME/tools/flutter/bin/flutter" test test/ui/bug_report_dialog_test.dart test/support/bug_report_test.dart --no-pub
```

Expected: all dialog interaction and URL-construction cases pass.

## Task 3: Wire the report action and hide the debug banner

**Files:**
- Modify: `apps/mobile/lib/main.dart`
- Modify: `apps/mobile/lib/ui/status_screen.dart`
- Modify: `apps/mobile/test/widget_test.dart`
- Create: `apps/mobile/test/main_test.dart`

- [x] **Step 1: Replace the old diagnostic-button widget expectation**

In the existing `apps/mobile/test/widget_test.dart` case that taps the tooltip `Diagnóstico`, replace the assertions for “Estado de sincronización” and its local counters with an assertion that tapping the new tooltip `Reportar un error` opens the report dialog and shows its description field.

- [x] **Step 2: Run the focused widget test and confirm it fails**

Run:

```sh
cd apps/mobile
"$HOME/tools/flutter/bin/flutter" test test/widget_test.dart --plain-name 'lista la cola y recarga al pulsar sincronizar' --no-pub
```

Expected: failure because the status action still has the old `Diagnóstico` tooltip and does not open the report form.

- [x] **Step 3: Wire the dialog from the status screen and disable the banner**

In `apps/mobile/lib/ui/status_screen.dart`, change the existing action to:

```dart
IconButton(
  icon: const Icon(Icons.bug_report_outlined),
  tooltip: 'Reportar un error',
  onPressed: () => showDialog<void>(
    context: context,
    builder: (_) => const BugReportDialog(),
  ),
),
```

Import `bug_report_dialog.dart` and remove the obsolete `_showDebug` method and `_StatusInfoRow` widget.

In the `MaterialApp` in `apps/mobile/lib/main.dart`, add:

```dart
debugShowCheckedModeBanner: false,
```

- [x] **Step 4: Add a production-root banner test**

Create `apps/mobile/test/main_test.dart`:

```dart
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foto_sync_mobile/data/local_db.dart';
import 'package:foto_sync_mobile/data/synced_store.dart';
import 'package:foto_sync_mobile/data/upload_queue.dart';
import 'package:foto_sync_mobile/main.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  testWidgets('production MaterialApp hides the debug banner', (tester) async {
    late Directory directory;
    late Database database;

    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      directory = await Directory.systemTemp.createTemp('lazo_main_test_');
      database = await LocalDb(directory.path).open();
      await tester.pumpWidget(
        FotoSyncApp(
          queue: UploadQueue(database),
          syncedStore: SyncedStore(database),
          pairing: null,
          prefs: prefs,
        ),
      );
    });
    await tester.pump();

    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).debugShowCheckedModeBanner,
      isFalse,
    );

    await tester.runAsync(() async {
      await database.close();
      await directory.delete(recursive: true);
    });
  });
}
```

- [x] **Step 5: Run the status and app-root widget tests**

Run:

```sh
cd apps/mobile
"$HOME/tools/flutter/bin/flutter" test test/widget_test.dart test/main_test.dart --no-pub
```

Expected: the report action opens the dialog, the existing queue flow remains intact, and the production app root has no debug ribbon.

## Task 4: Full mobile verification

**Files:**
- Verify all changes in `apps/mobile/`

- [x] **Step 1: Run the complete mobile test suite**

Run:

```sh
cd apps/mobile
"$HOME/tools/flutter/bin/flutter" test --no-pub
```

Expected: all mobile tests pass.

- [x] **Step 2: Analyze the mobile package**

Run:

```sh
cd apps/mobile
"$HOME/tools/flutter/bin/flutter" analyze --no-pub --no-fatal-infos --no-fatal-warnings
```

Expected: analysis completes without errors. Existing project notices remain for legacy Material imports and an unrelated nullable check in `main.dart`.

- [x] **Step 3: Build the Android debug APK**

Run:

```sh
cd apps/mobile
"$HOME/tools/flutter/bin/flutter" build apk --debug --no-pub
```

Expected: build succeeds and writes `apps/mobile/build/app/outputs/flutter-apk/app-debug.apk`.

## Plan self-review

- The spec's two user-facing requirements are covered in Task 3.
- GitHub issue destination, user confirmation, and privacy boundaries are covered in Tasks 1 and 2.
- The browser failure/retry behavior and validation are tested in Task 2.
- No placeholder steps or undisclosed data collection are included.
- No commits are planned; the existing working-tree changes are preserved.
