import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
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

  /// The center's name, or "Online".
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

/// One offering at the selected location (S07 §4.6, §4.7, T-5).
final class OfferingBlock with ValueEquality {
  const OfferingBlock({
    required this.slots,
    required this.hasSchedule,
    this.heading,
    this.price,
  });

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
  List<Object?> get props => [heading, slots, hasSchedule, price];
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
  });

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

  /// `null` only when the teacher has no listed location.
  final SelectedLocationData? selected;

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
    [for (final l in locations) (l.id, l.title, l.subtitle, l.isOnline)],
    selected,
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
}) {
  final options = locationOptions(profile, formatters);
  final details = pickLocation(
    profile.locations,
    requested: requested,
    areaId: areaId,
  );
  final teacher = profile.teacher;
  final selected = details == null
      ? null
      : buildSelectedLocation(profile, details, formatters, l10n);
  return TeacherProfileData(
    teacherId: teacher.id,
    isDemo: teacher.isDemo,
    name: teacher.name,
    subjectLabel: profile.mainSubject.name,
    gradesLabel: formatters.gradesLabel(profile.grades),
    about: teacher.about,
    photoUrl: teacher.photoUrl,
    photoA11y: l10n.teacherPhotoA11y(teacher.name),
    locations: options,
    selected: selected,
    actions: selected?.actions ?? _noLocationActions(l10n),
  );
}

/// The location with [locationId] (a branch ID or [RoutePaths.onlineLocation]),
/// built the same way as the first one, or `null` if the teacher has no such
/// location.
SelectedLocationData? selectLocationData(
  TeacherProfile profile,
  String locationId,
  DisplayFormatters formatters,
  AppLocalizations l10n,
) {
  for (final details in profile.locations) {
    if (_idOf(details) == locationId) {
      return buildSelectedLocation(profile, details, formatters, l10n);
    }
  }
  return null;
}

String _idOf(TeachingLocationDetails details) => switch (details.branch) {
  final BranchInfo branch => branch.branch.id.value,
  null => RoutePaths.onlineLocation,
};

/// Builds everything that depends on [details], the selected location
/// (S07 §5). Nothing from another location is used.
SelectedLocationData buildSelectedLocation(
  TeacherProfile profile,
  TeachingLocationDetails details,
  DisplayFormatters formatters,
  AppLocalizations l10n,
) {
  final branch = details.branch;
  final offerings = details.offerings;

  // --- the card and the selector -------------------------------------------
  final LocationCardData card;
  final String selectorValue;
  final String selectorLabel;
  if (branch == null) {
    selectorValue = formatters.onlineLabel;
    selectorLabel = l10n.locationOnlineA11y;
    card = LocationCardData(
      isOnline: true,
      title: formatters.onlineLabel,
      rows: [LocationCardRow(LocationRowKind.online, l10n.onlineClasses)],
    );
  } else {
    final center = branch.center.name;
    final branchName = branch.branch.name;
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
        LocationCardRow(LocationRowKind.inPerson, l10n.inPersonClasses),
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
    locationId: _idOf(details),
    selectorValue: selectorValue,
    selectorSemanticLabel: selectorLabel,
    card: card,
    offerings: blocks,
    lastVerifiedLabel: lastVerified,
    actions: _actions(profile, details, l10n),
    announcement: l10n.locationChangedA11y(selectorValue),
  );
}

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
  final hasAddress = branch?.branch.address != null;
  final hasDirections = branch != null && hasAddress;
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

  // 1. The teacher's own verified channels.
  if (teacher.contactChannels.isNotEmpty) {
    return ProfileActions(
      contactTarget: ContactTarget.teacher,
      contact: ActionState.enabled,
      contactLabel: l10n.contactTeacher,
      directions: directions,
      directionsLabel: directionsLabel,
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
      note: l10n.centerHandlesInquiries(branch.center.name),
    );
  }

  // 3. Nobody to contact.
  return ProfileActions(
    contactTarget: ContactTarget.none,
    contact: ActionState.hidden,
    directions: directions,
    directionsLabel: directionsLabel,
    note: l10n.contactUnavailable,
  );
}

ProfileActions _noLocationActions(AppLocalizations l10n) => ProfileActions(
  contactTarget: ContactTarget.none,
  contact: ActionState.hidden,
  directions: ActionState.hidden,
  note: l10n.contactUnavailable,
);
