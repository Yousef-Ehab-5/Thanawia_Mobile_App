import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/core/value_equality.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/display/contact_sheet.dart';
import 'package:thanawia/display/directions.dart';
import 'package:thanawia/display/display_formatters.dart';
import 'package:thanawia/display/selection.dart';
import 'package:thanawia/display/teacher_profile_data.dart'
    show ActionState, ContactTarget, ProfileActions;
import 'package:thanawia/l10n/generated/app_localizations.dart';

// Everything the center profile shows (S08), already formatted. The View
// renders these values and decides nothing.
//
// FR-1: switching the branch updates the area, address, teachers, prices,
// weekly schedule, verification date, contact and directions together. All of
// them live in [SelectedBranchData], built by **one** function from **one**
// branch ([buildSelectedBranch]), so nothing on screen can describe another
// branch. A center-wide schedule is never built.

/// One teacher row at the selected branch (S08 §4.5): name, subject, the price
/// **at this branch** (verified prices only, T-4), and the teacher profile to
/// open with this branch pre-selected.
final class TeacherRowData with ValueEquality {
  const TeacherRowData({
    required this.id,
    required this.name,
    required this.subject,
    required this.isDemo,
    required this.semanticLabel,
    required this.route,
    this.price,
    this.photoUrl,
  });

  final TeacherId id;
  final String name;

  /// The teacher's photograph, or `null` for the illustration.
  final String? photoUrl;

  /// The teacher's main subject (shown in `primary`).
  final String subject;

  /// "EGP 200 / session" or "From EGP 200 / session"; `null` when no price at
  /// this branch is verified: the line is left out.
  final PriceDisplay? price;
  final bool isDemo;

  /// "Omar Nabil, Physics, 200 Egyptian pounds per session. Demo listing."
  final String semanticLabel;

  /// `/teachers/{id}?location={branch}`.
  final String route;

  @override
  List<Object?> get props => [
    id,
    name,
    subject,
    price,
    isDemo,
    semanticLabel,
    route,
    photoUrl,
  ];
}

/// One tile of the weekly schedule (S08 §4.6).
final class SlotTileData with ValueEquality {
  const SlotTileData({required this.title, required this.detail});

  /// "Sunday · 6:00–8:00 PM".
  final String title;

  /// "Physics · Omar Nabil", plus " · Regular group" when that teacher runs
  /// more than one group at this branch.
  final String detail;

  @override
  List<Object?> get props => [title, detail];
}

/// One class (offering) at the selected branch, as one card (F8 §4.2): teacher,
/// subject, grades, group, every current slot, the verified price, the verified
/// date, and the teacher profile to open with this branch pre-selected.
final class AvailableClassData with ValueEquality {
  const AvailableClassData({
    required this.id,
    required this.teacherName,
    required this.isDemo,
    required this.subject,
    required this.scheduleRows,
    required this.scheduleUnavailable,
    required this.priceUnavailable,
    required this.semanticLabel,
    required this.route,
    this.gradesLabel,
    this.groupLabel,
    this.price,
    this.verifiedLabel,
  });

  final OfferingId id;
  final String teacherName;
  final bool isDemo;

  /// The **offering's** subject, not the teacher's main subject.
  final String subject;

  /// "Secondary 3", "Secondary 2 & 3"; `null` leaves the line out.
  final String? gradesLabel;

  /// "Revision group"; `null` when the offering has none.
  final String? groupLabel;

  /// "Wednesday · 6:00–8:00 PM", Saturday first. Empty when there is no current
  /// slot: the card then shows [scheduleUnavailable] instead.
  final List<String> scheduleRows;

  /// No current slot: "Schedule not available", and no price line at all (T-4).
  final bool scheduleUnavailable;

  /// The exact price of this offering, only when it is verified.
  final PriceDisplay? price;

  /// A schedule is shown but its price is not verified: "Price not available".
  final bool priceUnavailable;

  /// "Schedule and price last verified 8 Nov 2026" or "Last verified 8 Nov
  /// 2026"; `null` hides the line.
  final String? verifiedLabel;

  /// The whole card as one spoken sentence (F8 §8).
  final String semanticLabel;

  /// `/teachers/{id}?location={branch}`.
  final String route;

  @override
  List<Object?> get props => [
    id,
    teacherName,
    isDemo,
    subject,
    gradesLabel,
    groupLabel,
    scheduleRows,
    scheduleUnavailable,
    price,
    priceUnavailable,
    verifiedLabel,
    semanticLabel,
    route,
  ];
}

/// Everything that changes together with the branch (FR-1, S08 §5).
final class SelectedBranchData with ValueEquality {
  const SelectedBranchData({
    required this.branchId,
    required this.name,
    required this.selectorSemanticLabel,
    required this.areaLabel,
    required this.teachers,
    required this.classes,
    required this.slots,
    required this.actions,
    required this.announcement,
    this.address,
    this.openingInformation,
    this.openingInformationSemanticLabel,
    this.lastVerifiedLabel,
  });

  final BranchId branchId;

  /// "Shoubra branch": the selector's value.
  final String name;

  /// "Branch: Shoubra branch. Double-tap to change."
  final String selectorSemanticLabel;

  /// The **branch's** area ("Shoubra, Cairo"), shown under the center name.
  final String areaLabel;

  /// `null` hides the address line and Directions.
  final String? address;

  /// The opening information, exactly as recorded: only when the branch has
  /// some **and** a verification record (F8 §3.1). `null` hides the row.
  final String? openingInformation;

  /// "Opening information: Open Saturday to Thursday, 4:00–9:00 PM".
  final String? openingInformationSemanticLabel;

  /// Most recently verified first, then by name. The View shows two and
  /// expands the rest in place (C-1).
  final List<TeacherRowData> teachers;

  /// One card per offering at this branch (F8 §4): most recently verified
  /// teacher first, then name, then group. The View shows three and expands the
  /// rest in place.
  final List<AvailableClassData> classes;

  /// Every current slot at this branch, Saturday first. Empty → "Schedule not
  /// available".
  final List<SlotTileData> slots;

  /// "Branch information last verified 9 Nov 2026"; `null` hides the line.
  final String? lastVerifiedLabel;
  final ProfileActions actions;

  /// "Showing classes, teachers and schedule for {branch}".
  final String announcement;

  @override
  List<Object?> get props => [
    branchId,
    name,
    selectorSemanticLabel,
    areaLabel,
    address,
    openingInformation,
    openingInformationSemanticLabel,
    teachers,
    classes,
    slots,
    lastVerifiedLabel,
    actions,
    announcement,
  ];
}

/// What replaces the branch-specific part of the profile when the branch that
/// was asked for is not listed any more (C-5). It never names that branch.
final class BranchUnavailable with ValueEquality {
  const BranchUnavailable({
    required this.notice,
    required this.placeholder,
    required this.selectorSemanticLabel,
  });

  /// "This branch is no longer available. Please choose another branch."
  final String notice;

  /// "Choose a branch": the selector's text and the notice's action.
  final String placeholder;

  /// "Branch: none selected. Double-tap to choose a branch."
  final String selectorSemanticLabel;

  @override
  List<Object?> get props => [notice, placeholder, selectorSemanticLabel];
}

/// One branch in the branch sheet.
final class BranchChoice with ValueEquality {
  const BranchChoice({
    required this.id,
    required this.name,
    required this.areaLabel,
  });

  final BranchId id;
  final String name;

  /// "Shoubra, Cairo".
  final String areaLabel;

  @override
  List<Object?> get props => [id, name, areaLabel];
}

/// The center profile, display-ready.
final class CenterProfileData with ValueEquality {
  const CenterProfileData({
    required this.centerId,
    required this.isDemo,
    required this.name,
    required this.coverA11y,
    required this.branches,
    required this.actions,
    this.description,
    this.coverUrl,
    this.logoUrl,
    this.selected,
    this.unavailable,
  });

  final CenterId centerId;
  final bool isDemo;
  final String name;

  /// `null` hides the description.
  final String? description;
  final String? coverUrl;
  final String? logoUrl;
  final String coverA11y;

  /// The published branches, in the center's order (the branch sheet's rows).
  /// With one branch the selector is a static row.
  final List<BranchChoice> branches;

  /// `null` while the branch that was asked for is unavailable and the student
  /// has not chosen another ([unavailable] is then set).
  final SelectedBranchData? selected;
  final BranchUnavailable? unavailable;

  /// The sticky bar for the selected branch; empty while none is selected.
  final ProfileActions actions;

  bool get hasSeveralBranches => branches.length > 1;

  /// The same profile on another branch: only [selected] and the actions
  /// change (FR-1); the center-level values stay.
  CenterProfileData withSelected(SelectedBranchData selected) =>
      CenterProfileData(
        centerId: centerId,
        isDemo: isDemo,
        name: name,
        description: description,
        coverUrl: coverUrl,
        logoUrl: logoUrl,
        coverA11y: coverA11y,
        branches: branches,
        selected: selected,
        actions: selected.actions,
      );

  @override
  List<Object?> get props => [
    centerId,
    isDemo,
    name,
    description,
    coverUrl,
    logoUrl,
    coverA11y,
    branches,
    selected,
    unavailable,
    actions,
  ];
}

/// Builds the profile, opening on the branch S08 §4.4 chooses: the one
/// [requested] by the screen that opened it, else the branch in [areaId], else
/// the first. A requested branch that is not listed is **never** replaced by
/// another (C-5).
///
/// `null` when the center has no published branch: "This center is no longer
/// listed".
CenterProfileData? buildCenterProfile(
  CenterProfile profile, {
  required DisplayFormatters formatters,
  required AppLocalizations l10n,
  BranchId? requested,
  AreaId? areaId,
}) {
  final selection = pickBranch(profile, requested: requested, areaId: areaId);
  if (selection is NoListedBranches) return null;
  final center = profile.center;
  final selected = switch (selection) {
    SelectedBranch(:final branch) => buildSelectedBranch(
      profile,
      branch,
      formatters,
      l10n,
    ),
    _ => null,
  };
  final unavailable = selection is RequestedBranchUnavailable
      ? BranchUnavailable(
          notice: l10n.branchUnavailableNotice,
          placeholder: l10n.chooseBranchPlaceholder,
          selectorSemanticLabel: l10n.branchNoneSelectedA11y,
        )
      : null;
  return CenterProfileData(
    centerId: center.id,
    isDemo: center.isDemo,
    name: center.name,
    description: center.description,
    coverUrl: center.coverUrl,
    logoUrl: center.logoUrl,
    coverA11y: l10n.centerPhotoA11y(center.name),
    branches: [
      for (final option in branchOptions(profile, formatters))
        BranchChoice(
          id: option.id,
          name: option.name,
          areaLabel: option.areaLabel,
        ),
    ],
    selected: selected,
    unavailable: unavailable,
    // No bar while the student has to choose a branch.
    actions:
        selected?.actions ??
        const ProfileActions(
          contactTarget: ContactTarget.none,
          contact: ActionState.hidden,
          directions: ActionState.hidden,
        ),
  );
}

/// The branch with [branchId], built the same way as the first one; `null` if
/// the center has no such published branch.
SelectedBranchData? selectBranchData(
  CenterProfile profile,
  BranchId branchId,
  DisplayFormatters formatters,
  AppLocalizations l10n,
) {
  for (final branch in profile.branches) {
    if (branch.info.branch.id == branchId) {
      return buildSelectedBranch(profile, branch, formatters, l10n);
    }
  }
  return null;
}

/// Builds everything that depends on [branch], the selected branch (S08 §5).
/// Nothing from another branch is used.
SelectedBranchData buildSelectedBranch(
  CenterProfile profile,
  BranchProfile branch,
  DisplayFormatters formatters,
  AppLocalizations l10n,
) {
  final info = branch.info;
  final branchName = formatters.branchLabel(info);

  // Teachers at this branch, with the price at this branch only.
  final teachers = [
    for (final teacher in branch.teachers)
      _teacherRow(teacher, info, formatters),
  ];

  // The weekly schedule: every current slot at this branch. A group label is
  // added only when that teacher runs more than one group here.
  final groupsPerTeacher = {
    for (final teacher in branch.teachers)
      teacher.teacher.id: teacher.offerings.length,
  };
  final slots = [
    for (final entry in branch.schedule)
      SlotTileData(
        title: formatters.slotLabel(entry.slot),
        detail: _slotDetail(
          entry,
          groupsPerTeacher[entry.teacher.id] ?? 1,
          l10n,
        ),
      ),
  ];

  // Opening information: as recorded, and only for a verified branch (FR-4).
  final recordedOpening = info.branch.openingInformation;
  final opening = recordedOpening != null && info.branch.verification != null
      ? recordedOpening
      : null;

  final verifiedOn = info.branch.verification?.verifiedOn;
  return SelectedBranchData(
    branchId: info.branch.id,
    name: branchName,
    selectorSemanticLabel: l10n.branchA11y(branchName),
    areaLabel: formatters.areaLabel(info.area),
    address: info.branch.address,
    openingInformation: opening,
    openingInformationSemanticLabel: opening == null
        ? null
        : l10n.openingInformationA11y(opening),
    teachers: teachers,
    classes: [
      for (final teacher in branch.teachers)
        for (final offering in _byGroup(teacher.offerings))
          _availableClass(teacher, offering, info, formatters, l10n),
    ],
    slots: slots,
    lastVerifiedLabel: verifiedOn == null
        ? null
        : l10n.branchLastVerified(formatters.date(verifiedOn)),
    actions: _actions(profile, info, branchName, l10n),
    announcement: l10n.branchChangedA11y(branchName),
  );
}

TeacherRowData _teacherRow(
  BranchTeacher teacher,
  BranchInfo info,
  DisplayFormatters formatters,
) {
  final summary = teacher.price;
  final price = summary == null ? null : formatters.price(summary);
  final subject = teacher.mainSubject.name;
  final spoken = [
    teacher.teacher.name,
    subject,
    ?price?.semanticLabel,
  ].join(', ');
  return TeacherRowData(
    id: teacher.teacher.id,
    name: teacher.teacher.name,
    subject: subject,
    price: price,
    photoUrl: teacher.teacher.photoUrl,
    isDemo: teacher.teacher.isDemo,
    semanticLabel: teacher.teacher.isDemo
        ? '$spoken. ${formatters.demoListingSpoken}'
        : spoken,
    route: RoutePaths.teacher(
      teacher.teacher.id.value,
      location: info.branch.id.value,
    ),
  );
}

/// A teacher's offerings at this branch ordered by group label ("Regular group"
/// before "Revision group"; no label first), so two groups of one teacher sit
/// next to each other in a fixed order (F8 §4.3).
List<OfferingInfo> _byGroup(List<OfferingInfo> offerings) {
  final sorted = [...offerings];
  sorted.sort((a, b) {
    final x = a.offering.groupLabel?.toLowerCase() ?? '';
    final y = b.offering.groupLabel?.toLowerCase() ?? '';
    return x.compareTo(y);
  });
  return sorted;
}

/// One offering as a card (F8 §4.2). Everything in it belongs to this offering:
/// its subject, grades, group, current slots and price.
AvailableClassData _availableClass(
  BranchTeacher teacher,
  OfferingInfo offering,
  BranchInfo info,
  DisplayFormatters formatters,
  AppLocalizations l10n,
) {
  final hasSchedule = offering.hasCurrentSchedule;
  // `OfferingInfo.price` is already null when there is no current schedule or
  // the price is not verified (T-4).
  final priceValue = offering.price;
  final price = priceValue == null
      ? null
      : formatters.offeringPrice(priceValue);
  final priceUnavailable = hasSchedule && price == null;

  // The verified line follows S07 §4.10: no current schedule, no line.
  final verifiedOn = offering.verifiedOn;
  final String? verified;
  if (!hasSchedule || verifiedOn == null) {
    verified = null;
  } else if (price != null) {
    verified = l10n.scheduleAndPriceVerified(formatters.date(verifiedOn));
  } else {
    verified = formatters.lastVerified(verifiedOn);
  }

  final grades = formatters.gradesLabel(offering.grades);
  final group = offering.offering.groupLabel;
  final spoken = [
    teacher.teacher.name,
    offering.subject.name,
    ?grades,
    ?group,
    if (hasSchedule)
      for (final slot in offering.currentSlots) formatters.slotSpoken(slot)
    else
      l10n.branchScheduleUnavailableTitle,
    ?price?.semanticLabel,
    if (priceUnavailable) l10n.priceUnavailable,
    ?verified,
  ].join(', ');
  return AvailableClassData(
    id: offering.id,
    teacherName: teacher.teacher.name,
    isDemo: teacher.teacher.isDemo,
    subject: offering.subject.name,
    gradesLabel: grades,
    groupLabel: group,
    scheduleRows: [
      for (final slot in offering.currentSlots) formatters.slotLabel(slot),
    ],
    scheduleUnavailable: !hasSchedule,
    price: price,
    priceUnavailable: priceUnavailable,
    verifiedLabel: verified,
    semanticLabel: teacher.teacher.isDemo
        ? '$spoken. ${formatters.demoListingSpoken}'
        : spoken,
    route: RoutePaths.teacher(
      teacher.teacher.id.value,
      location: info.branch.id.value,
    ),
  );
}

String _slotDetail(
  BranchScheduleEntry entry,
  int groupsOfTeacher,
  AppLocalizations l10n,
) {
  final subject = entry.offering.subject.name;
  final teacher = entry.teacher.name;
  final group = entry.offering.offering.groupLabel;
  return groupsOfTeacher > 1 && group != null
      ? l10n.slotDetailGroup(subject, teacher, group)
      : l10n.slotDetail(subject, teacher);
}

/// The sticky bar for one branch (S08 §4.7, C-4).
ProfileActions _actions(
  CenterProfile profile,
  BranchInfo info,
  String branchName,
  AppLocalizations l10n,
) {
  final branch = info.branch;
  final center = profile.center;
  // Directions need the branch's address AND its verification record.
  final destination = directionsDestination(branch);
  final hasDirections = destination != null;
  final demo = center.isDemo || branch.isDemo;

  // Demo listings: both buttons stay visible but disabled (DS-1…DS-9).
  if (demo) {
    return ProfileActions(
      contactTarget: ContactTarget.center,
      contact: ActionState.disabled,
      contactLabel: l10n.contactCenter,
      contactSemanticLabel: l10n.contactCenterDisabledA11y(branchName),
      directions: hasDirections ? ActionState.disabled : ActionState.hidden,
      directionsLabel: hasDirections ? l10n.directions : null,
      directionsSemanticLabel: hasDirections
          ? l10n.branchDirectionsDisabledA11y(branchName)
          : null,
      note: hasDirections
          ? l10n.demoNoteContactDirections
          : l10n.demoNoteContact,
    );
  }

  // The branch's own verified channels, else the center's main channels
  // (C-4). The sheet title names who is contacted: the branch, or the center
  // when its main channels are used, so the two are never confused.
  final sheet = branch.contactChannels.isNotEmpty
      ? buildContactSheet(
          title: l10n.contactBranchSheetTitle(center.name, branchName),
          channels: branch.contactChannels,
          l10n: l10n,
        )
      : buildContactSheet(
          title: l10n.contactCenterSheetTitle(center.name),
          channels: center.contactChannels,
          l10n: l10n,
        );
  final reachable = sheet != null;
  return ProfileActions(
    contactTarget: reachable ? ContactTarget.center : ContactTarget.none,
    contact: reachable ? ActionState.enabled : ActionState.hidden,
    contactLabel: reachable ? l10n.contactCenter : null,
    directions: hasDirections ? ActionState.enabled : ActionState.hidden,
    directionsLabel: hasDirections ? l10n.directions : null,
    note: reachable ? null : l10n.branchContactUnavailable,
    contactSheet: sheet,
    directionsDestination: destination,
    directionsFailureMessage: hasDirections
        ? l10n.couldntOpenApp(l10n.appNameMaps)
        : null,
  );
}
