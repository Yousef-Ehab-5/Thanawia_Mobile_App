import 'package:flutter/material.dart';

import 'package:thanawia/core/location_choices.dart';
import 'package:thanawia/core/search_text.dart';
import 'package:thanawia/design_system/theme/theme_context.dart';
import 'package:thanawia/design_system/tokens/app_spacing.dart';
import 'package:thanawia/design_system/widgets/app_buttons.dart';
import 'package:thanawia/design_system/widgets/app_pressable.dart';
import 'package:thanawia/design_system/widgets/app_search_field.dart';
import 'package:thanawia/design_system/widgets/app_sheet.dart';
import 'package:thanawia/design_system/widgets/app_state_view.dart';

/// The body of the location sheet: governorates, then the areas of the chosen
/// one, with one search over both levels (English and Arabic names).
///
/// It only reports what was chosen ([onSelected] with an area key, [onAll] for
/// "All areas"); what that choice changes is the caller's business. Open it in
/// a full-height sheet so the search field stays above the keyboard.
class AppLocationPicker extends StatefulWidget {
  const AppLocationPicker({
    required this.view,
    required this.labels,
    required this.onSelected,
    required this.onRetry,
    this.onAll,
    this.selectedKey,
    this.savedKey,
    super.key,
  });

  final LocationView view;
  final LocationPickerLabels labels;
  final ValueChanged<String> onSelected;
  final VoidCallback onRetry;

  /// Chosen "All areas"; shown only with [LocationPickerLabels.allAreas].
  final VoidCallback? onAll;

  /// The area in use now; `null` when none is chosen (or "All areas").
  final String? selectedKey;

  /// The student's saved area, offered as a way back while another is in use.
  final String? savedKey;

  @override
  State<AppLocationPicker> createState() => _AppLocationPickerState();
}

class _AppLocationPickerState extends State<AppLocationPicker> {
  final TextEditingController _query = TextEditingController();

  /// The governorate whose areas are listed; `null` at the first level.
  String? _group;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  LocationPlace? _place(String? key) =>
      widget.view.places.where((p) => p.key == key).firstOrNull;

  String _full(LocationPlace p) => '${p.name}, ${p.groupName}';

  void _open(String? group) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _group = group);
  }

  Future<bool> _back() async {
    if (_group == null || _query.text.isNotEmpty) return false;
    _open(null);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final body = _body(context);
    // System back leaves a governorate before it closes the sheet; the close
    // button and a tap outside still close it.
    return Router.maybeOf(context)?.backButtonDispatcher == null
        ? body
        : BackButtonListener(onBackButtonPressed: _back, child: body);
  }

  Widget _body(BuildContext context) {
    final labels = widget.labels;
    final view = widget.view;
    if (view.places.isEmpty) return _state(context);

    final groups = view.groups;
    final open = groups.where((g) => g.key == _group).firstOrNull;
    final needle = normalizeSearchText(_query.text);
    final selected = _place(widget.selectedKey);
    final saved = _place(widget.savedKey);
    final muted = context.appText.bodyMedium.copyWith(
      color: context.appColors.textSecondary,
    );

    return Padding(
      // The keyboard never hides the last rows.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSearchField(
            hintText: labels.searchHint,
            semanticLabel: labels.searchHint,
            controller: _query,
            clearLabel: labels.clearSearch,
            onChanged: (_) => setState(() {}),
          ),
          if (view.status == LocationListStatus.savedCopy) ...[
            const SizedBox(height: AppSpacing.s12),
            Row(
              children: [
                ExcludeSemantics(
                  child: Icon(
                    Icons.wifi_off_outlined,
                    size: 20,
                    color: context.appColors.textSecondary,
                  ),
                ),
                const SizedBox(width: AppSpacing.s8),
                Expanded(child: Text(labels.savedCopy, style: muted)),
                AppTextLink(label: labels.retry, onPressed: widget.onRetry),
              ],
            ),
          ],
          if (selected != null) ...[
            const SizedBox(height: AppSpacing.s12),
            Text(labels.selected(_full(selected)), style: muted),
          ],
          if (labels.savedArea != null &&
              saved != null &&
              saved.key != widget.selectedKey) ...[
            const SizedBox(height: AppSpacing.s4),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppTextLink(
                label: labels.savedArea!(_full(saved)),
                onPressed: () => widget.onSelected(saved.key),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.s8),
          if (needle.isNotEmpty)
            ..._results(context, groups, needle)
          else if (open != null)
            ..._areas(context, open)
          else
            ..._governorates(context, groups),
        ],
      ),
    );
  }

  Widget _state(BuildContext context) {
    final labels = widget.labels;
    return switch (widget.view.status) {
      LocationListStatus.loading => Padding(
        padding: const EdgeInsets.all(AppSpacing.s32),
        child: Center(
          child: CircularProgressIndicator(semanticsLabel: labels.loading),
        ),
      ),
      LocationListStatus.offline => AppStateView(
        compact: true,
        icon: Icons.wifi_off_outlined,
        title: labels.offlineTitle,
        message: labels.offlineMessage,
        actionLabel: labels.retry,
        onAction: widget.onRetry,
      ),
      LocationListStatus.failed => AppStateView(
        compact: true,
        tone: AppStateTone.error,
        icon: Icons.error_outline,
        title: labels.failedTitle,
        message: labels.failedMessage,
        actionLabel: labels.retry,
        onAction: widget.onRetry,
      ),
      LocationListStatus.ready || LocationListStatus.savedCopy => AppStateView(
        compact: true,
        icon: Icons.location_off_outlined,
        title: labels.emptyTitle,
        message: labels.emptyMessage,
        actionLabel: labels.retry,
        onAction: widget.onRetry,
      ),
    };
  }

  Widget _heading(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
    child: Semantics(
      header: true,
      child: Text(text, style: context.appText.labelLarge),
    ),
  );

  List<Widget> _governorates(BuildContext context, List<LocationGroup> groups) {
    final all = widget.labels.allAreas;
    return [
      if (all != null) ...[
        AppSheetOption(
          label: all,
          icon: Icons.public,
          selected: widget.selectedKey == null,
          onTap: () => widget.onAll?.call(),
        ),
        const Divider(),
      ],
      _heading(context, widget.labels.governorates),
      for (var i = 0; i < groups.length; i++) ...[
        if (i > 0) const Divider(),
        _groupRow(context, groups[i]),
      ],
    ];
  }

  Widget _groupRow(BuildContext context, LocationGroup group) {
    final muted = context.appText.bodyMedium.copyWith(
      color: context.appColors.textSecondary,
    );
    final holdsSelection = group.places.any((p) => p.key == widget.selectedKey);
    return AppPressable(
      onTap: () {
        _query.clear();
        _open(group.key);
      },
      expand: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s8),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Icon(
                  Icons.map_outlined,
                  size: 24,
                  color: context.appColors.textPrimary,
                ),
              ),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      group.name,
                      style: holdsSelection
                          ? context.appText.labelLarge
                          : context.appText.bodyLarge,
                    ),
                    Text(
                      [
                        ?_isolated(group.nameAr),
                        widget.labels.areaCount(group.places.length),
                      ].join(' · '),
                      style: muted,
                    ),
                  ],
                ),
              ),
              if (holdsSelection)
                ExcludeSemantics(
                  child: Icon(
                    Icons.check,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              const SizedBox(width: AppSpacing.s8),
              ExcludeSemantics(
                child: Icon(
                  Icons.chevron_right,
                  color: context.appColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _areaRow(LocationPlace place, {bool withGovernorate = false}) {
    final detail = [
      if (withGovernorate) place.groupName,
      ?_isolated(place.nameAr),
      ?place.note,
    ].join(' · ');
    return AppSheetOption(
      label: place.name,
      subtitle: detail.isEmpty ? null : detail,
      icon: Icons.location_on_outlined,
      selected: place.key == widget.selectedKey,
      onTap: () => widget.onSelected(place.key),
    );
  }

  List<Widget> _areas(BuildContext context, LocationGroup group) => [
    Align(
      alignment: AlignmentDirectional.centerStart,
      child: AppTonalButton(
        label: widget.labels.back,
        icon: Icons.arrow_back,
        onPressed: () => _open(null),
      ),
    ),
    _heading(context, [group.name, ?_isolated(group.nameAr)].join(' · ')),
    for (var i = 0; i < group.places.length; i++) ...[
      if (i > 0) const Divider(),
      _areaRow(group.places[i]),
    ],
  ];

  List<Widget> _results(
    BuildContext context,
    List<LocationGroup> groups,
    String needle,
  ) {
    bool matches(Iterable<String?> words) =>
        normalizeSearchText(words.nonNulls.join(' ')).contains(needle);
    final governorates = [
      for (final g in groups)
        if (matches([g.name, g.nameAr])) g,
    ];
    final areas = [
      for (final p in widget.view.places)
        if (matches([p.name, p.nameAr, p.groupName, p.groupNameAr])) p,
    ];
    if (governorates.isEmpty && areas.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.all(AppSpacing.s16),
          child: Text(
            widget.labels.noMatch,
            style: context.appText.bodyMedium.copyWith(
              color: context.appColors.textSecondary,
            ),
          ),
        ),
      ];
    }
    return [
      if (governorates.isNotEmpty) ...[
        _heading(context, widget.labels.governorates),
        for (var i = 0; i < governorates.length; i++) ...[
          if (i > 0) const Divider(),
          _groupRow(context, governorates[i]),
        ],
      ],
      if (areas.isNotEmpty) ...[
        _heading(context, widget.labels.areas),
        for (var i = 0; i < areas.length; i++) ...[
          if (i > 0) const Divider(),
          _areaRow(areas[i], withGovernorate: true),
        ],
      ],
    ];
  }
}

/// An Arabic name inside an English line. Isolated (U+2068, U+2069), so a
/// following number or separator is not drawn as part of the Arabic text.
String? _isolated(String? name) => name == null ? null : '\u2068$name\u2069';
