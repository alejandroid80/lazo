import 'dart:io';

class SystemOpen {
  static Future<bool> open(String target) async {
    if (Platform.isWindows) {
      try {
        await Process.start('explorer.exe', [
          target,
        ], mode: ProcessStartMode.detached);
        return true;
      } on ProcessException {
        return false;
      }
    }

    // The desktop app runs inside a toolbox; host commands must go through
    // flatpak-spawn --host. Fall back to direct commands when available.
    final candidates = <List<String>>[
      ['flatpak-spawn', '--host', 'xdg-open', target],
      ['flatpak-spawn', '--host', 'gio', 'open', target],
      ['xdg-open', target],
      ['gio', 'open', target],
    ];
    for (final cmd in candidates) {
      try {
        final result = await Process.run(cmd.first, cmd.sublist(1));
        if (result.exitCode == 0) return true;
      } catch (_) {}
    }
    return false;
  }

  static Future<bool> openWith(String filePath) async {
    // xdg-open does not have a standard "open with" chooser; try common portals/pickers.
    final candidates = <List<String>>[
      ['flatpak-spawn', '--host', 'gio', 'open', '--ask', filePath],
      ['gio', 'open', '--ask', filePath],
    ];
    for (final cmd in candidates) {
      try {
        final result = await Process.run(cmd.first, cmd.sublist(1));
        if (result.exitCode == 0) return true;
      } catch (_) {}
    }
    return false;
  }

  static Future<bool> copyFileUri(String filePath) async {
    final uri = Uri.file(filePath).toString();
    final uriCrlf = '$uri\r\n';
    // Dolphin/KDE on Wayland expect text/uri-list; also set x-kde-cutselection
    // as copy so Dolphin pastes as copy, not move.
    final candidates = <List<String>>[
      [
        'flatpak-spawn',
        '--host',
        'bash',
        '-lc',
        'printf %s "\$1" | wl-copy --type text/uri-list && printf "0" | wl-copy --type application/x-kde-cutselection --foreground false',
        '_',
        uriCrlf,
      ],
      [
        'flatpak-spawn',
        '--host',
        'bash',
        '-lc',
        'printf %s "\$1" | xclip -selection clipboard -t text/uri-list -i',
        '_',
        uriCrlf,
      ],
      [
        'bash',
        '-lc',
        'printf %s "\$1" | wl-copy --type text/uri-list && printf "0" | wl-copy --type application/x-kde-cutselection --foreground false',
        '_',
        uriCrlf,
      ],
      [
        'bash',
        '-lc',
        'printf %s "\$1" | xclip -selection clipboard -t text/uri-list -i',
        '_',
        uriCrlf,
      ],
    ];
    for (final cmd in candidates) {
      try {
        final result = await Process.run(cmd.first, cmd.sublist(1));
        if (result.exitCode == 0) return true;
      } catch (_) {}
    }
    return false;
  }
}
