/// The kinds of link a teacher may publish (migration 45).
enum TeacherLinkKind {
  lms,
  website,
  facebook,
  instagram,
  youtube,
  tiktok,
  whatsapp,
  telegram,
  other,
}

/// Which logo a link may carry. Decided here only: from the link type, the
/// platform chosen for a learning platform and, for links saved without one,
/// the address. A provider's logo is never given to another site's address.
enum LinkBrand {
  facebook,
  whatsapp,
  instagram,
  youtube,
  tiktok,
  telegram,
  website,
  googleClassroom,
  moodle,
  microsoftTeams,
  zoom,

  /// The teacher's own or an unrecognised learning platform.
  learningPlatform,
  other,
}

/// A link a teacher published and an administrator approved. It is only ever
/// an https address of a public host; anything else cannot be constructed.
final class TeacherLink {
  TeacherLink._(this.kind, this.url, this.label, this.platform);

  final TeacherLinkKind kind;
  final Uri url;

  /// The teacher's name for it (the learning platform's name).
  final String? label;

  /// Which learning platform it is, as the server names it (`zoom`,
  /// `own_platform`, ...), or null when nothing was chosen.
  final String? platform;

  /// Where the link goes, shown to the student before they follow it.
  String get host => url.host;

  LinkBrand get brand => switch (kind) {
    TeacherLinkKind.facebook => LinkBrand.facebook,
    TeacherLinkKind.instagram => LinkBrand.instagram,
    TeacherLinkKind.youtube => LinkBrand.youtube,
    TeacherLinkKind.tiktok => LinkBrand.tiktok,
    TeacherLinkKind.whatsapp => LinkBrand.whatsapp,
    TeacherLinkKind.telegram => LinkBrand.telegram,
    TeacherLinkKind.website => _knownSite ?? LinkBrand.website,
    TeacherLinkKind.other => _knownSite ?? LinkBrand.other,
    TeacherLinkKind.lms => _learningBrand,
  };

  /// A general link whose address is a known service.
  LinkBrand? get _knownSite {
    for (final MapEntry(key: kind, value: hosts) in _hosts.entries) {
      if (!hosts.contains(host.toLowerCase())) continue;
      return switch (kind) {
        TeacherLinkKind.facebook => LinkBrand.facebook,
        TeacherLinkKind.instagram => LinkBrand.instagram,
        TeacherLinkKind.youtube => LinkBrand.youtube,
        TeacherLinkKind.tiktok => LinkBrand.tiktok,
        TeacherLinkKind.whatsapp => LinkBrand.whatsapp,
        TeacherLinkKind.telegram => LinkBrand.telegram,
        _ => null,
      };
    }
    return null;
  }

  LinkBrand get _learningBrand {
    final h = host.toLowerCase();
    final isClassroom = h == 'classroom.google.com';
    final isTeams = _teamsHosts.contains(h);
    final isZoom = _zoomHost.hasMatch(h);
    return switch (platform) {
      'google_classroom' when isClassroom => LinkBrand.googleClassroom,
      'microsoft_teams' when isTeams => LinkBrand.microsoftTeams,
      'zoom' when isZoom => LinkBrand.zoom,
      // Moodle runs on anyone's server.
      'moodle' => LinkBrand.moodle,
      null when isClassroom => LinkBrand.googleClassroom,
      null when isTeams => LinkBrand.microsoftTeams,
      null when isZoom => LinkBrand.zoom,
      null when h.startsWith('moodle.') || h.endsWith('.moodlecloud.com') =>
        LinkBrand.moodle,
      _ => LinkBrand.learningPlatform,
    };
  }

  static const Set<String> _teamsHosts = {
    'teams.microsoft.com',
    'teams.live.com',
    'teams.cloud.microsoft',
  };

  static final RegExp _zoomHost = RegExp(r'^([a-z0-9-]+\.)*zoom\.(us|com)$');

  /// The link, or null when it is not safe to open. The server checks the same
  /// rules; the app does not rely on that.
  static TeacherLink? tryParse(
    TeacherLinkKind kind,
    String value, {
    String? label,
    String? platform,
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
    return TeacherLink._(
      kind,
      url,
      name == null || name.isEmpty ? null : name,
      kind == TeacherLinkKind.lms ? platform : null,
    );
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
    TeacherLinkKind.telegram: {'t.me', 'telegram.me'},
  };

  @override
  bool operator ==(Object other) =>
      other is TeacherLink &&
      other.kind == kind &&
      other.url == url &&
      other.label == label &&
      other.platform == platform;

  @override
  int get hashCode => Object.hash(kind, url, label, platform);

  @override
  String toString() => 'TeacherLink(${kind.name}, $host)';
}
