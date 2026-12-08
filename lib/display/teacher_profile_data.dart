import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/listings/study_fit.dart';
import 'package:thanawia/data/models/class_details.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/data/models/teacher_link.dart';
import 'package:thanawia/display/contact_sheet.dart';
import 'package:thanawia/display/directions.dart';
import 'package:thanawia/display/display_formatters.dart';
import 'package:thanawia/display/selection.dart';
import 'package:thanawia/l10n/generated/app_localizations.dart';

// Everything the teacher profile shows (S07), already formatted. The View
// renders these values and decides nothing.
//
// FR-1: choosing a different teaching location updates the schedule, price,
// address, teaching mode, verification date and actions together. That is why
// all of them live in [SelectedLocationData], which is built by **one**
// function from **one** location ([buildSelectedLocation]). Nothing in it can
// belong to another location.

/// Which of the teacher's classes the profile is showing.
enum ClassTab { all, centers, privateGroups, online }

/// One tab above the classes.
final class ClassTabData with ValueEquality {
  const ClassTabData(this.tab, this.label);

  final ClassTab tab;
  final String label;

  @override
  List<Object?> get props => [tab, label];
}

/// An approved external link, with where it goes.
final class ProfileLink with ValueEquality {
  const ProfileLink({
    required this.kind,
    required this.label,
    required this.url,
    required this.semanticLabel,
  });

  final TeacherLinkKind kind;
  final String label;
  final Uri url;
  final String semanticLabel;

  /// The destination shown to the student.
  String get host => url.host;

  @override
  List<Object?> get props => [kind, label, url, semanticLabel];
}

/// [profile] with only the classes of [tab]; a place left with none is gone.
TeacherProfile classesFor(TeacherProfile profile, ClassTab tab) {
  if (tab == ClassTab.all) return profile;
  bool keeps(TeachingLocation place, OfferingInfo offering) => switch (tab) {
    ClassTab.all => true,
    ClassTab.centers => place is BranchLocation,
    ClassTab.privateGroups => place is PrivateGroupLocation,
    ClassTab.online => offering.modes.contains(TeachingMode.online),
  };
  return TeacherProfile(
    teacher: profile.teacher,
    mainSubject: profile.mainSubject,
    subjects: profile.subjects,
    locations: [
      for (final place in profile.locations)
        if (place.offerings.any((o) => keeps(place.location, o)))
          TeachingLocationDetails(
            location: place.location,
            branch: place.branch,
            offerings: [
              for (final o in place.offerings)
                if (keeps(place.location, o)) o,
            ],
          ),
    ],
  );
}

/// The tabs worth showing: none while every class is of one kind.
List<ClassTabData> _tabs(TeacherProfile profile, AppLocalizations l10n) {
  final kinds = [
    for (final tab in [
      ClassTab.centers,
      ClassTab.privateGroups,
      ClassTab.online,
    ])
      if (classesFor(profile, tab).locations.isNotEmpty) tab,
  ];
  if (kinds.length < 2) return const [];
  return [
    ClassTabData(ClassTab.all, l10n.classTabAll),
    for (final tab in kinds)
      ClassTabData(tab, switch (tab) {
        ClassTab.all => l10n.classTabAll,
        ClassTab.centers => l10n.classTabCenters,
        ClassTab.privateGroups => l10n.classTabPrivate,
        ClassTab.online => l10n.classTabOnline,
      }),
  ];
}

String _deliveryLabel(DeliveryMode mode, AppLocalizations l10n) =>
    switch (mode) {
      DeliveryMode.inPerson => l10n.deliveryInPerson,
      DeliveryMode.online => l10n.deliveryOnline,
      DeliveryMode.hybrid => l10n.deliveryHybrid,
    };

DeliveryMode _deliveryOf(Offering offering) =>
    offering.details?.delivery ??
    (offering.mode == TeachingMode.online
        ? DeliveryMode.online
        : DeliveryMode.inPerson);

/// What the teacher says they offer, plus what their listed classes show.
List<String> _modeLabels(TeacherProfile profile, AppLocalizations l10n) {
  final modes = {
    ...profile.teacher.deliveryModes,
    for (final place in profile.locations)
      for (final offering in place.offerings) _deliveryOf(offering.offering),
  };
  return [
    for (final mode in DeliveryMode.values)
      if (modes.contains(mode)) _deliveryLabel(mode, l10n),
  ];
}

ProfileLink _link(TeacherLink link, AppLocalizations l10n) {
  final label = switch (link.kind) {
    TeacherLinkKind.lms => link.label ?? l10n.linkLms,
    TeacherLinkKind.website => l10n.linkWebsite,
    TeacherLinkKind.facebook => l10n.linkFacebook,
    TeacherLinkKind.instagram => l10n.linkInstagram,
    TeacherLinkKind.youtube => l10n.linkYouTube,
    TeacherLinkKind.tiktok => l10n.linkTikTok,
    TeacherLinkKind.whatsapp => l10n.linkWhatsApp,
    TeacherLinkKind.other => link.label ?? l10n.linkOther,
  };
  return ProfileLink(
    kind: link.kind,
    label: label,
    url: link.url,
    semanticLabel: l10n.externalLinkA11y(label, link.host),
  );
}

/// The icon of a row on the location card; the View maps it to an icon.
enum LocationRowKind { branch, address, inPerson, online }

/// One meta row of the location card.
final class LocationCardRow with ValueEquality {
  const LocationCardRow(this.kind, this.text);

  final LocationRowKind kind;
  final String text;

  @override
  List<Object?> get props => [kind, text];
}

/// The location card (S07 §4.5): the selected location only.
final class LocationCardData with ValueEquality {
  const LocationCardData({
    required this.isOnline,
    required this.title,
    required this.rows,
    this.centerRoute,
    this.openCenterA11y,
  });

  final bool isOnline;

  /// The center's or private group's name, or "Online".
  final String title;

  /// Branch name, address (when known) and the mode line.
  final List<LocationCardRow> rows;

  /// The center profile on this branch; `null` for Online (no chevron).
  final String? centerRoute;

  /// "Open Horizon Learning Center, Shoubra branch".
  final String? openCenterA11y;

  @override
  List<Object?> get props => [
    isOnline,
    title,
    rows,
    centerRoute,
    openCenterA11y,
  ];
}

/// What a class block needs to describe a classification: the names of the
/// systems and tracks, and the student's studies (Phase 7A).
final class ClassDescriber {
  const ClassDescriber({required this.catalog, this.profile});

  final StudyCatalog catalog;
  final StudyProfile? profile;

  /// "Thanaweya Amma · Science, Mathematics · 2026–2027".
  String describe(OfferingClassification c, AppLocalizations l10n) {
    final tracks = switch (c.trackScope) {
      TrackScope.none => null,
      TrackScope.all => l10n.classAllTracks,
      TrackScope.listed => ([
        for (final id in c.trackIds) catalog.track(id)?.name ?? id.value,
      ]..sort()).join(', '),
    };
    return [
      catalog.system(c.systemId)?.name ?? c.systemId.value,
      ?tracks,
      c.academicYearId.replaceAll('-', '–'),
    ].join(' · ');
  }
}

/// One offering at the selected location (S07 §4.6, §4.7, T-5).
final class OfferingBlock with ValueEquality {
  const OfferingBlock({
    required this.slots,
    required this.hasSchedule,
    this.heading,
    this.price,
    this.classification,
    this.fitNote,
    this.fits = false,
    this.title,
    this.facts,
    this.description,
    this.platformLine,
  });

  /// The class's own title, when it has one.
  final String? title;

  /// "Physics · Secondary 3 · Hybrid".
  final String? facts;
  final String? description;

  /// "Held on Zoom".
  final String? platformLine;

  /// "For: Thanaweya Amma · Science · 2026–2027"; null while the class is not
  /// classified (nothing is shown then, as before).
  final String? classification;

  /// "Matches your studies" or "For another system, grade or track"; null
  /// when the student's studies or the class's classification are unknown.
  final String? fitNote;

  /// Whether [fitNote] says the class matches.
  final bool fits;

  /// "Revision group · Secondary 3"; `null` when the location has only one
  /// offering.
  final String? heading;

  /// "Sunday · 6:00–8:00 PM", Saturday first. Empty when there is no current
  /// schedule: the "Schedule not available" state shows and **no price**.
  final List<String> slots;

  final bool hasSchedule;

  /// The exact price of this offering here. `null` with a schedule means the
  /// price is not verified ("Price not available"); with no schedule nothing
  /// about price shows (T-4).
  final PriceDisplay? price;

  bool get priceUnavailable => hasSchedule && price == null;

  @override
  List<Object?> get props => [
    heading,
    slots,
    hasSchedule,
    price,
    classification,
    fitNote,
    fits,
    title,
    facts,
    description,
    platformLine,
  ];
}

/// Whether an action can be used.
enum ActionState { hidden, enabled, disabled }

/// Who "Contact" reaches (S07 §4.9, T-6).
enum ContactTarget { teacher, center, none }

/// The sticky bar's contents for the selected location.
final class ProfileActions with ValueEquality {
  const ProfileActions({
    required this.contactTarget,
    required this.contact,
    required this.directions,
    this.contactLabel,
    this.contactSemanticLabel,
    this.directionsLabel,
    this.directionsSemanticLabel,
    this.note,
    this.contactSheet,
    this.directionsDestination,
    this.directionsFailureMessage,
  });

  final ContactTarget contactTarget;

  /// [ActionState.hidden] when nobody can be contacted.
  final ActionState contact;
  final ActionState directions;

  /// "Contact teacher" or "Contact center".
  final String? contactLabel;

  /// Spoken label when the button is disabled (the reason is part of it).
  final String? contactSemanticLabel;
  final String? directionsLabel;
  final String? directionsSemanticLabel;

  /// The note above the buttons: the demo note, "Inquiries … are handled by
  /// {center}", or "Contact details … aren't available yet".
  final String? note;

  /// What the enabled Contact button opens: who is contacted and the verified
  /// channels (S07 §4.9). `null` unless [contact] is [ActionState.enabled];
  /// demo listings never have one, so nothing can be launched for them.
  final ContactSheetData? contactSheet;

  /// What the enabled Directions button asks the maps application for: the
  /// branch's verified address exactly as recorded (S07 §4.9, addendum §3).
  /// `null` unless [directions] is [ActionState.enabled]; demo listings never
  /// have one.
  final String? directionsDestination;

  /// "Couldn't open maps. Try another option."
  final String? directionsFailureMessage;

  /// Whether the bar has anything to show.
  bool get isEmpty =>
      contact == ActionState.hidden &&
      directions == ActionState.hidden &&
      note == null;

  @override
  List<Object?> get props => [
    contactTarget,
    contact,
    directions,
    contactLabel,
    contactSemanticLabel,
    directionsLabel,
    directionsSemanticLabel,
    note,
    contactSheet,
    directionsDestination,
    directionsFailureMessage,
  ];
}

/// Everything that changes together with the teaching location (FR-1).
final class SelectedLocationData with ValueEquality {
  const SelectedLocationData({
    required this.locationId,
    required this.selectorValue,
    required this.selectorSemanticLabel,
    required this.card,
    required this.offerings,
    required this.actions,
    required this.announcement,
    this.lastVerifiedLabel,
  });

  /// The branch ID, or [RoutePaths.onlineLocation].
  final String locationId;

  /// "Shoubra branch · Horizon Learning Center" or "Online".
  final String selectorValue;

  /// "Location: Horizon Learning Center, Shoubra branch. Double-tap to
  /// change."
  final String selectorSemanticLabel;
  final LocationCardData card;
  final List<OfferingBlock> offerings;

  /// "Schedule and price last verified 10 Nov 2026" or "Last verified …";
  /// `null` when the location has no current schedule (T-4).
  final String? lastVerifiedLabel;
  final ProfileActions actions;

  /// "Showing schedule and price for {location}", announced on a change.
  final String announcement;

  @override
  List<Object?> get props => [
    locationId,
    selectorValue,
    selectorSemanticLabel,
    card,
    offerings,
    lastVerifiedLabel,
    actions,
    announcement,
  ];
}

/// What replaces the location-specific part of the profile when the location
/// that was asked for is not listed (any more): a notice, and a selector that
/// asks the student to choose. Nothing from another location is shown, and
/// there is no action bar, until the student picks one.
final class LocationUnavailable with ValueEquality {
  const LocationUnavailable({
    required this.notice,
    required this.placeholder,
    required this.selectorSemanticLabel,
  });

  /// "This location is no longer available. Please choose another location."
  final String notice;

  /// "Choose a location": the selector's text and the notice's action.
  final String placeholder;

  /// "Location: none selected. Double-tap to choose a location."
  final String selectorSemanticLabel;

  @override
  List<Object?> get props => [notice, placeholder, selectorSemanticLabel];
}

/// The teacher profile, display-ready.
final class TeacherProfileData with ValueEquality {
  const TeacherProfileData({
    required this.teacherId,
    required this.isDemo,
    required this.name,
    required this.subjectLabel,
    required this.photoA11y,
    required this.locations,
    required this.actions,
    this.gradesLabel,
    this.about,
    this.photoUrl,
    this.selected,
    this.unavailable,
    this.verifiedLabel,
    this.modeLabels = const [],
    this.subjectsLabel,
    this.experience,
    this.qualifications,
    this.links = const [],
    this.platform,
    this.tabs = const [],
    this.tab = ClassTab.all,
  });

  /// "Verified", only for a teacher Thanawia checked.
  final String? verifiedLabel;

  /// "In person", "Online", "Hybrid".
  final List<String> modeLabels;

  /// The approved subjects, when there are more than the main one.
  final String? subjectsLabel;
  final String? experience;
  final String? qualifications;

  /// Approved links other than the learning platform.
  final List<ProfileLink> links;

  /// The teacher's learning platform, if one is approved.
  final ProfileLink? platform;

  /// Empty while every class is of one kind.
  final List<ClassTabData> tabs;
  final ClassTab tab;

  final TeacherId teacherId;
  final bool isDemo;
  final String name;

  /// The main subject, shown in `primary`.
  final String subjectLabel;

  /// "Secondary 2 & 3"; `null` when grades are unknown.
  final String? gradesLabel;

  /// `null` hides the About section.
  final String? about;
  final String? photoUrl;
  final String photoA11y;

  /// The location sheet's rows; the selector shows when there are 2 or more.
  final List<LocationOption> locations;

  /// `null` when the teacher has no listed location, or when the location
  /// that was asked for is not listed ([unavailable]).
  final SelectedLocationData? selected;

  /// Set instead of [selected] when the location that was asked for is not
  /// listed: the notice and the "Choose a location" selector (never another
  /// location chosen for the student).
  final LocationUnavailable? unavailable;

  /// The sticky bar for the selected location (or the "not available" note
  /// when there is none).
  final ProfileActions actions;

  bool get hasSeveralLocations => locations.length > 1;

  /// The same profile on another location: only [selected] and the actions
  /// change (FR-1); the teacher-level values stay.
  TeacherProfileData withSelected(SelectedLocationData selected) =>
      TeacherProfileData(
        teacherId: teacherId,
        isDemo: isDemo,
        name: name,
        subjectLabel: subjectLabel,
        gradesLabel: gradesLabel,
        about: about,
        photoUrl: photoUrl,
        photoA11y: photoA11y,
        locations: locations,
        selected: selected,
        actions: selected.actions,
        verifiedLabel: verifiedLabel,
        modeLabels: modeLabels,
        subjectsLabel: subjectsLabel,
        experience: experience,
        qualifications: qualifications,
        links: links,
        platform: platform,
        tabs: tabs,
        tab: tab,
      );

  @override
  List<Object?> get props => [
    teacherId,
    isDemo,
    name,
    subjectLabel,
    gradesLabel,
    about,
    photoUrl,
    photoA11y,
    verifiedLabel,
    modeLabels,
    subjectsLabel,
    experience,
    qualifications,
    links,
    platform,
    tabs,
    tab,
    [for (final l in locations) (l.id, l.title, l.subtitle, l.isOnline)],
    selected,
    unavailable,
    actions,
  ];
}

/// Builds the profile, opening on the location S07 §4.5 chooses: the one
/// [requested] by the screen that opened it, else the first branch in
/// [areaId], else the first location.
TeacherProfileData buildTeacherProfile(
  TeacherProfile profile, {
  required DisplayFormatters formatters,
  required AppLocalizations l10n,
  TeachingLocation? requested,
  AreaId? areaId,
  ClassDescriber? classes,
  ClassTab tab = ClassTab.all,
}) {
  final shown = classesFor(profile, tab);
  final options = locationOptions(shown, formatters);
  final selection = pickLocation(
    shown.locations,
    requested: requested,
    areaId: areaId,
  );
  final teacher = profile.teacher;
  final selected = switch (selection) {
    SelectedLocation(:final details) => buildSelectedLocation(
      profile,
      details,
      formatters,
      l10n,
      classes: classes,
    ),
    _ => null,
  };
  final unavailable = selection is RequestedLocationUnavailable
      ? LocationUnavailable(
          notice: l10n.locationUnavailableNotice,
          placeholder: l10n.chooseLocationTitle,
          selectorSemanticLabel: l10n.locationNoneSelectedA11y,
        )
      : null;
  return TeacherProfileData(
    teacherId: teacher.id,
    isDemo: teacher.isDemo,
    name: teacher.name,
    subjectLabel: profile.mainSubject.name,
    gradesLabel: formatters.gradesLabel(profile.grades),
    about: teacher.about,
    photoUrl: teacher.photoUrl,
    photoA11y: l10n.teacherPhotoA11y(teacher.name),
    verifiedLabel: teacher.verified ? l10n.teacherVerified : null,
    modeLabels: _modeLabels(profile, l10n),
    subjectsLabel: profile.subjects.any((s) => s.id != profile.mainSubject.id)
        ? [for (final s in profile.subjects) s.name].join(', ')
        : null,
    experience: teacher.experience,
    qualifications: teacher.qualifications,
    // A demo record has no outside links (DS-1…DS-9).
    links: [
      for (final link in teacher.links)
        if (!teacher.isDemo && link.kind != TeacherLinkKind.lms)
          _link(link, l10n),
    ],
    platform: [
      for (final link in teacher.links)
        if (!teacher.isDemo && link.kind == TeacherLinkKind.lms)
          _link(link, l10n),
    ].firstOrNull,
    tabs: _tabs(profile, l10n),
    tab: tab,
    locations: options,
    selected: selected,
    unavailable: unavailable,
    // No bar while the student has to choose a location; with no location at
    // all, only the "not available yet" note.
    actions: selected?.actions ?? _barlessOrNoLocation(unavailable, l10n),
  );
}

/// The location with [locationId] (see [locationIdOf]),
/// built the same way as the first one, or `null` if the teacher has no such
/// location.
SelectedLocationData? selectLocationData(
  TeacherProfile profile,
  String locationId,
  DisplayFormatters formatters,
  AppLocalizations l10n, {
  ClassDescriber? classes,
}) {
  for (final details in profile.locations) {
    if (locationIdOf(details.location) == locationId) {
      return buildSelectedLocation(
        profile,
        details,
        formatters,
        l10n,
        classes: classes,
      );
    }
  }
  return null;
}

/// Builds everything that depends on [details], the selected location
/// (S07 §5). Nothing from another location is used.
SelectedLocationData buildSelectedLocation(
  TeacherProfile profile,
  TeachingLocationDetails details,
  DisplayFormatters formatters,
  AppLocalizations l10n, {
  ClassDescriber? classes,
}) {
  final branch = details.branch;
  final offerings = details.offerings;

  // --- the card and the selector -------------------------------------------
  final LocationCardData card;
  final String selectorValue;
  final String selectorLabel;
  final modes = {for (final o in offerings) ...o.modes};
  final both = modes.length > 1;
  final onlineOnly = !modes.contains(TeachingMode.inPerson);
  final modeRow = LocationCardRow(
    onlineOnly ? LocationRowKind.online : LocationRowKind.inPerson,
    both
        ? l10n.hybridClasses
        : onlineOnly
        ? l10n.onlineClasses
        : l10n.inPersonClasses,
  );
  final place = details.location;
  if (place is PrivateGroupLocation) {
    final area = details.area == null
        ? l10n.privateGroup
        : formatters.areaLabel(details.area!);
    selectorValue = '${place.name} · $area';
    selectorLabel = l10n.locationA11y(place.name, area);
    card = LocationCardData(
      isOnline: false,
      title: place.name,
      rows: [
        LocationCardRow(LocationRowKind.branch, area),
        modeRow,
        if (!onlineOnly)
          LocationCardRow(
            LocationRowKind.address,
            l10n.privateGroupAddressNote,
          ),
      ],
    );
  } else if (branch == null) {
    selectorValue = formatters.onlineLabel;
    selectorLabel = l10n.locationOnlineA11y;
    card = LocationCardData(
      isOnline: true,
      title: formatters.onlineLabel,
      rows: [LocationCardRow(LocationRowKind.online, l10n.onlineClasses)],
    );
  } else {
    final center = branch.center.name;
    final branchName = formatters.branchLabel(branch);
    selectorValue = '$branchName · $center';
    selectorLabel = l10n.locationA11y(center, branchName);
    final address = branch.branch.address;
    card = LocationCardData(
      isOnline: false,
      title: center,
      centerRoute: RoutePaths.center(
        branch.center.id.value,
        branch: branch.branch.id.value,
      ),
      openCenterA11y: l10n.openCenterA11y(center, branchName),
      rows: [
        LocationCardRow(LocationRowKind.branch, branchName),
        if (address != null) LocationCardRow(LocationRowKind.address, address),
        modeRow,
      ],
    );
  }

  // --- schedule and price, one block per offering (T-5) --------------------
  final several = offerings.length > 1;
  final blocks = [
    for (final offering in offerings)
      OfferingBlock(
        heading: several ? _heading(offering, formatters, l10n) : null,
        hasSchedule: offering.hasCurrentSchedule,
        slots: [
          for (final slot in offering.currentSlots) formatters.slotLabel(slot),
        ],
        // `OfferingInfo.price` is already null when the schedule is gone or
        // the price is not verified (T-4).
        price: offering.price == null
            ? null
            : formatters.offeringPrice(offering.price!),
        classification: _classification(offering, classes, l10n),
        fitNote: _fitNote(offering, classes, l10n),
        fits: _fits(offering, classes),
        title: offering.offering.details?.title,
        facts: [
          offering.subject.name,
          ?formatters.gradesLabel(offering.grades),
          _deliveryLabel(_deliveryOf(offering.offering), l10n),
        ].join(' · '),
        description: offering.offering.details?.description,
        platformLine: offering.offering.details?.onlinePlatform == null
            ? null
            : l10n.onlinePlatformLine(
                offering.offering.details!.onlinePlatform!,
              ),
      ),
  ];

  // --- the verification line (T-4) -----------------------------------------
  final verifiedOn = details.verifiedOn;
  String? lastVerified;
  if (verifiedOn != null) {
    final scheduled = offerings.where((o) => o.hasCurrentSchedule);
    final everyPriceVerified = scheduled.every((o) => o.price != null);
    lastVerified = everyPriceVerified
        ? l10n.scheduleAndPriceVerified(formatters.date(verifiedOn))
        : formatters.lastVerified(verifiedOn);
  }

  return SelectedLocationData(
    locationId: locationIdOf(details.location),
    selectorValue: selectorValue,
    selectorSemanticLabel: selectorLabel,
    card: card,
    offerings: blocks,
    lastVerifiedLabel: lastVerified,
    actions: _actions(profile, details, l10n),
    announcement: l10n.locationChangedA11y(selectorValue),
  );
}

String? _classification(
  OfferingInfo offering,
  ClassDescriber? classes,
  AppLocalizations l10n,
) {
  final c = offering.offering.classification;
  if (c == null || classes == null) return null;
  return '${l10n.classForLabel}: ${classes.describe(c, l10n)}';
}

StudyFit? _fitOf(OfferingInfo offering, ClassDescriber? classes) {
  final profile = classes?.profile;
  if (profile == null || offering.offering.classification == null) return null;
  return studyFit(offering.offering, profile);
}

String? _fitNote(
  OfferingInfo offering,
  ClassDescriber? classes,
  AppLocalizations l10n,
) => switch (_fitOf(offering, classes)) {
  StudyFit.matches => l10n.classFitsStudies,
  StudyFit.other => l10n.classOtherStudies,
  _ => null,
};

bool _fits(OfferingInfo offering, ClassDescriber? classes) =>
    _fitOf(offering, classes) == StudyFit.matches;

String? _heading(
  OfferingInfo offering,
  DisplayFormatters formatters,
  AppLocalizations l10n,
) {
  final group = offering.offering.groupLabel;
  final grades = formatters.gradesLabel(offering.grades);
  if (group != null && grades != null) {
    return l10n.offeringHeading(group, grades);
  }
  return group ?? grades;
}

/// The sticky bar for one location (S07 §4.9, T-6).
ProfileActions _actions(
  TeacherProfile profile,
  TeachingLocationDetails details,
  AppLocalizations l10n,
) {
  final teacher = profile.teacher;
  final branch = details.branch;
  // Directions need the branch's address AND its verification record.
  final destination = branch == null
      ? null
      : directionsDestination(branch.branch);
  final hasDirections = destination != null;
  final demo = teacher.isDemo || (branch?.branch.isDemo ?? false);

  // Demo listings: both buttons stay visible but disabled, nothing can open
  // (DS-1…DS-9).
  if (demo) {
    return ProfileActions(
      contactTarget: ContactTarget.teacher,
      contact: ActionState.disabled,
      contactLabel: l10n.contactTeacher,
      contactSemanticLabel: l10n.contactDisabledA11y,
      directions: hasDirections ? ActionState.disabled : ActionState.hidden,
      directionsLabel: hasDirections ? l10n.directions : null,
      directionsSemanticLabel: hasDirections
          ? l10n.directionsDisabledA11y
          : null,
      note: hasDirections
          ? l10n.demoNoteContactDirections
          : l10n.demoNoteContact,
    );
  }

  final directions = hasDirections ? ActionState.enabled : ActionState.hidden;
  final directionsLabel = hasDirections ? l10n.directions : null;
  final directionsFailure = hasDirections
      ? l10n.couldntOpenApp(l10n.appNameMaps)
      : null;

  // 1. The teacher's own verified channels.
  if (teacher.contactChannels.isNotEmpty) {
    return ProfileActions(
      contactTarget: ContactTarget.teacher,
      contact: ActionState.enabled,
      contactLabel: l10n.contactTeacher,
      directions: directions,
      directionsLabel: directionsLabel,
      directionsDestination: destination,
      directionsFailureMessage: directionsFailure,
      contactSheet: buildContactSheet(
        title: l10n.contactSheetTitle(teacher.name),
        channels: teacher.contactChannels,
        l10n: l10n,
      ),
    );
  }

  // 2. The center, only where it is authorized to handle inquiries for this
  //    teacher and has verified channels. Never labelled "Contact teacher".
  final authorized = details.offerings.any(
    (o) => o.offering.centerHandlesInquiries,
  );
  if (branch != null &&
      authorized &&
      branch.branch.contactChannels.isNotEmpty) {
    return ProfileActions(
      contactTarget: ContactTarget.center,
      contact: ActionState.enabled,
      contactLabel: l10n.contactCenter,
      directions: directions,
      directionsLabel: directionsLabel,
      directionsDestination: destination,
      directionsFailureMessage: directionsFailure,
      note: l10n.centerHandlesInquiries(branch.center.name),
      // The branch's channels, never presented as the teacher's own.
      contactSheet: buildContactSheet(
        title: l10n.contactCenterSheetTitle(branch.center.name),
        channels: branch.branch.contactChannels,
        l10n: l10n,
      ),
    );
  }

  // 3. Nobody to contact.
  return ProfileActions(
    contactTarget: ContactTarget.none,
    contact: ActionState.hidden,
    directions: directions,
    directionsLabel: directionsLabel,
    note: l10n.contactUnavailable,
    directionsDestination: destination,
    directionsFailureMessage: directionsFailure,
  );
}

ProfileActions _barlessOrNoLocation(
  LocationUnavailable? unavailable,
  AppLocalizations l10n,
) => ProfileActions(
  contactTarget: ContactTarget.none,
  contact: ActionState.hidden,
  directions: ActionState.hidden,
  note: unavailable == null ? l10n.contactUnavailable : null,
);
