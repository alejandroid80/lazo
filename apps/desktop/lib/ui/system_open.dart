import 'dart:io';

class SystemOpen {
  static Future<bool> open(String target) async {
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
    final candidates = <List<String>>[
      ['flatpak-spawn', '--host', 'wl-copy', '--type', 'text/uri-list', uri],
      ['flatpak-spawn', '--host', 'bash', '-lc', 'printf %s "\$1" | xclip -selection clipboard -t text/uri-list', '_', uri],
      ['wl-copy', '--type', 'text/uri-list', uri],
      ['bash', '-lc', 'printf %s "\$1" | xclip -selection clipboard -t text/uri-list', '_', uri],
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
