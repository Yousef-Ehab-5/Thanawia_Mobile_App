/// The kinds of link a teacher may publish (migration 45).
enum TeacherLinkKind {
  lms,
  website,
  facebook,
  instagram,
  youtube,
  tiktok,
  whatsapp,
  other,
}

/// A link a teacher published and an administrator approved. It is only ever
/// an https address of a public host; anything else cannot be constructed.
final class TeacherLink {
  TeacherLink._(this.kind, this.url, this.label);

  final TeacherLinkKind kind;
  final Uri url;

  /// The teacher's name for it (the learning platform's name).
  final String? label;

  /// Where the link goes, shown to the student before they follow it.
  String get host => url.host;

  /// The link, or null when it is not safe to open. The server checks the same
  /// rules; the app does not rely on that.
  static TeacherLink? tryParse(
    TeacherLinkKind kind,
    String value, {
    String? label,
  }) {
    if (value.length > 300 || value.contains(RegExp(r'[\s\\<>"`{}|^]'))) {
      return null;
    }
    final url = Uri.tryParse(value);
    if (url == null ||
        url.scheme != 'https' ||
        url.userInfo.isNotEmpty ||
        url.hasPort && url.port != 443) {
      return null;
    }
    final host = url.host.toLowerCase();
    if (!_publicHost.hasMatch(host) || _privateEnding.hasMatch(host)) {
      return null;
    }
    final allowed = _hosts[kind];
    if (allowed != null && !allowed.contains(host)) return null;
    final name = label?.trim();
    return TeacherLink._(kind, url, name == null || name.isEmpty ? null : name);
  }

  static final RegExp _publicHost = RegExp(
    r'^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z][a-z0-9-]{1,23}$',
  );

  static final RegExp _privateEnding = RegExp(
    r'\.(local|internal|localhost|test|invalid|example)$',
  );

  static const Map<TeacherLinkKind, Set<String>> _hosts = {
    TeacherLinkKind.facebook: {
      'facebook.com',
      'www.facebook.com',
      'm.facebook.com',
      'fb.com',
      'www.fb.com',
      'm.fb.com',
      'fb.me',
    },
    TeacherLinkKind.instagram: {'instagram.com', 'www.instagram.com'},
    TeacherLinkKind.youtube: {
      'youtube.com',
      'www.youtube.com',
      'm.youtube.com',
      'youtu.be',
    },
    TeacherLinkKind.tiktok: {'tiktok.com', 'www.tiktok.com', 'vm.tiktok.com'},
    TeacherLinkKind.whatsapp: {
      'wa.me',
      'api.whatsapp.com',
      'chat.whatsapp.com',
    },
  };

  @override
  bool operator ==(Object other) =>
      other is TeacherLink &&
      other.kind == kind &&
      other.url == url &&
      other.label == label;

  @override
  int get hashCode => Object.hash(kind, url, label);

  @override
  String toString() => 'TeacherLink(${kind.name}, $host)';
}
