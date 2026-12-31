import 'package:flutter/material.dart';

import '../../../core/design_system/tokens/app_shell_tokens.dart';
import '../widgets/leads_ui/leads_tokens.dart';
import '../widgets/leads_ui/leads_widgets.dart';

/// Full lead page matching `lead-view.html`.
class LeadViewPage extends StatefulWidget {
  const LeadViewPage({
    super.key,
    required this.clientName,
    required this.leadCode,
    required this.statusLabel,
    required this.phone,
    required this.ownerName,
    required this.source,
    required this.addedOn,
    required this.email,
    required this.addedBy,
    required this.lookingFor,
    required this.propertyType,
    required this.propertyTypeMissing,
    required this.budget,
    this.budgetLabel = 'Budget / month',
    required this.areas,
    required this.furnishing,
    required this.moveIn,
    required this.activity,
    required this.followups,
    required this.visits,
    required this.matches,
    required this.statusControl,
    required this.assignControl,
    required this.onBack,
    required this.onCall,
    required this.onWhatsApp,
    required this.onMatches,
    required this.onSaveNote,
    this.onUpdate,
    this.onDelete,
    this.onScheduleFollowup,
    this.readOnly = false,
  });

  final String clientName;
  final String leadCode;
  final String statusLabel;
  final String phone;
  final String ownerName;
  final String source;
  final String addedOn;
  final String email;
  final String addedBy;
  final String lookingFor;
  final String propertyType;
  final bool propertyTypeMissing;
  final String budget;
  final String budgetLabel;
  final String areas;
  final String furnishing;
  final String moveIn;
  final List<LeadsTimelineEntry> activity;
  final List<LeadViewRow> followups;
  final List<LeadViewRow> visits;
  final List<LeadViewMatch> matches;
  final Widget statusControl;
  final Widget assignControl;
  final VoidCallback onBack;
  final VoidCallback onCall;
  final VoidCallback onWhatsApp;
  final VoidCallback onMatches;
  final Future<void> Function(String type, String text) onSaveNote;
  final VoidCallback? onUpdate;
  final VoidCallback? onDelete;
  final VoidCallback? onScheduleFollowup;
  final bool readOnly;

  @override
  State<LeadViewPage> createState() => _LeadViewPageState();
}

class LeadViewRow {
  const LeadViewRow({required this.title, required this.subtitle});
  final String title;
  final String subtitle;
}

class LeadViewMatch {
  const LeadViewMatch({
    required this.title,
    required this.subtitle,
    this.priceLine = '',
    required this.score,
  });
  final String title;
  final String subtitle;
  final String priceLine;
  final int score;
}

class _LeadViewPageState extends State<LeadViewPage> {
  static const _steps = [
    'Not started',
    'Assigned to sales',
    'Follow-up',
    'Interested',
    'Site visit',
    'Won',
    'Rejected',
  ];

  String _tab = 'activity';
  String _noteType = 'Note';
  final TextEditingController _note = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  int get _stepIndex {
    final s = widget.statusLabel.toLowerCase();
    if (s.contains('reject') || s.contains('not interested')) return 6;
    if (s.contains('won') || s.contains('closed') || s.contains('deal')) return 5;
    if (s.contains('site') || s.contains('visit')) return 4;
    if (s.contains('interest') || s == 'live' || s == 'active') return 3;
    if (s.contains('follow')) return 2;
    if (s.contains('assign') || s.contains('allocat')) return 1;
    return 0;
  }

  Future<void> _save() async {
    final text = _note.text.trim();
    if (text.isEmpty || _saving) return;
    setState(() => _saving = true);
    try {
      await widget.onSaveNote(_noteType, text);
      if (mounted) _note.clear();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 980;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _crumb(),
        const SizedBox(height: 14),
        _hero(),
        const SizedBox(height: 14),
        _stepsBar(),
        const SizedBox(height: 16),
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _mainColumn()),
              const SizedBox(width: 18),
              SizedBox(width: 340, child: _sideColumn()),
            ],
          )
        else ...[
          _mainColumn(),
          const SizedBox(height: 16),
          _sideColumn(),
        ],
      ],
    );
  }

  Widget _crumb() {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        InkWell(
          onTap: widget.onBack,
          child: Text('Leads', style: AppShellTokens.inter(fontSize: 12.5, fontWeight: FontWeight.w600, color: LeadsTokens.green)),
        ),
        Text(' / ', style: AppShellTokens.inter(fontSize: 12.5, color: LeadsTokens.muted(context))),
        Text(
          '${widget.clientName} · ${widget.leadCode}',
          style: AppShellTokens.inter(fontSize: 12.5, color: LeadsTokens.muted(context)),
        ),
      ],
    );
  }

  Widget _hero() {
    final initial = widget.clientName.trim().isEmpty ? 'L' : widget.clientName.trim()[0].toUpperCase();
    final rejected = widget.statusLabel.toLowerCase().contains('reject');
    final won = _stepIndex == 6;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: LeadsTokens.panelBg(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: LeadsTokens.line(context)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final actions = Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _action('Call', widget.onCall, primary: true),
              _action('WhatsApp', widget.onWhatsApp),
              if (!widget.readOnly)
                _action(
                  'Run matches',
                  widget.onMatches,
                  icon: Icons.bolt_rounded,
                  iconColor: const Color(0xFFF59E0B),
                ),
              if (!widget.readOnly && widget.onUpdate != null)
                _action('Update', widget.onUpdate!, icon: Icons.edit_outlined),
              if (!widget.readOnly && widget.onDelete != null)
                _action(
                  'Delete',
                  widget.onDelete!,
                  danger: true,
                  icon: Icons.delete_outline_rounded,
                ),
            ],
          );
          final identity = Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 60,
                height: 60,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: LeadsTokens.avatarBg(widget.clientName, dark: LeadsTokens.isDark(context)), shape: BoxShape.circle),
                child: Text(initial, style: AppShellTokens.inter(fontSize: 24, fontWeight: FontWeight.w700, color: LeadsTokens.avatarFg(widget.clientName, dark: LeadsTokens.isDark(context)))),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(widget.clientName, style: AppShellTokens.inter(fontSize: 24, fontWeight: FontWeight.w700, color: LeadsTokens.ink(context))),
                        _pill(widget.leadCode, LeadsTokens.softBg(context), LeadsTokens.ink2(context)),
                        _pill(
                          widget.statusLabel,
                          rejected ? LeadsTokens.redBg : won ? LeadsTokens.greenBadgeBg : LeadsTokens.blueBg,
                          rejected ? LeadsTokens.red : won ? LeadsTokens.green : LeadsTokens.blueDark,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 14,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _meta(widget.phone, icon: Icons.phone_outlined),
                        _meta('Owner: ${widget.ownerName}', icon: Icons.person_outline_rounded),
                        _meta('Source: ${widget.source}', icon: Icons.source_outlined),
                      ],
                    ),
                    const SizedBox(height: 4),
                    _meta('Added ${widget.addedOn}', icon: Icons.schedule_rounded),
                  ],
                ),
              ),
            ],
          );
          if (constraints.maxWidth < 860) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                identity,
                const SizedBox(height: 12),
                actions,
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: identity),
              const SizedBox(width: 16),
              actions,
            ],
          );
        },
      ),
    );
  }

  Widget _stepsBar() {
    final index = _stepIndex;
    if (index < 0) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: LeadsTokens.isDark(context) ? LeadsTokens.redBgDark : LeadsTokens.redBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: LeadsTokens.redBorder),
        ),
        child: Text(widget.statusLabel, style: AppShellTokens.inter(fontSize: 13, fontWeight: FontWeight.w700, color: LeadsTokens.red)),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: LeadsTokens.panelBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: LeadsTokens.line(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final step = SizedBox(
            width: constraints.maxWidth >= 860 ? constraints.maxWidth / _steps.length : 140,
            child: const SizedBox.shrink(),
          );
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < _steps.length; i++)
                  _StepCell(
                    label: _steps[i],
                    width: step.width!,
                    done: index != 6 && i < index,
                    current: i == index,
                    last: i == _steps.length - 1,
                    isRejected: _steps[i] == 'Rejected',
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _mainColumn() {
    return Column(
      children: [
        _card(
          title: 'Requirement',
          trailing: (widget.readOnly || widget.onUpdate == null) ? null : _action('Edit', widget.onUpdate!, small: true),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 720 ? 3 : 1;
              final fields = [
                _kv('Looking for', widget.lookingFor, false),
                _kv('Property type', widget.propertyType, widget.propertyTypeMissing),
                _kv(widget.budgetLabel, widget.budget, false),
                _kv('Preferred areas', widget.areas, false),
                _kv('Furnishing', widget.furnishing, false),
                _kv('Facing', widget.moveIn, false),
              ];
              if (cols == 1) {
                return Column(children: [for (final f in fields) Padding(padding: const EdgeInsets.only(bottom: 10), child: f)]);
              }
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [for (final f in fields) SizedBox(width: (constraints.maxWidth - 20) / 3, child: f)],
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        _card(
          title: null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _tabs(),
              const SizedBox(height: 14),
              if (_tab == 'activity') _activity(),
              if (_tab == 'matches') _matches(),
              if (_tab == 'followups') _rows(widget.followups, 'No follow-up scheduled.', widget.onScheduleFollowup, '+ Schedule follow-up'),
              if (_tab == 'visits') _rows(widget.visits, 'No site visits yet.', null, null),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sideColumn() {
    return Column(
      children: [
        _card(
          title: 'Contact',
          child: Column(
            children: [
              _sideRow('Mobile', widget.phone),
              _sideRow('WhatsApp', widget.phone),
              _sideRow('Email', widget.email),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _card(
          title: 'Assignment',
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Assigned to', style: AppShellTokens.inter(fontSize: 11, color: LeadsTokens.muted(context))),
                    const SizedBox(height: 6),
                    widget.assignControl,
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Status', style: AppShellTokens.inter(fontSize: 11, color: LeadsTokens.muted(context))),
                    const SizedBox(height: 6),
                    widget.statusControl,
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _card(
          title: 'Lead details',
          child: Column(
            children: [
              _sideRow('Lead ID', widget.leadCode),
              _sideRow('Source', widget.source),
              _sideRow('Added by', widget.addedBy),
              _sideRow('Added on', widget.addedOn),
              _sideRow('Status', widget.statusLabel),
            ],
          ),
        ),
      ],
    );
  }

  Widget _tabs() {
    final items = [
      ('activity', 'Activity', widget.activity.length),
      ('matches', 'Matching properties', widget.matches.length),
      ('followups', 'Follow-ups', widget.followups.length),
      ('visits', 'Site visits', widget.visits.length),
    ];
    return Container(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: LeadsTokens.line(context)))),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final item in items)
              InkWell(
                onTap: () => setState(() => _tab = item.$1),
                child: Container(
                  margin: const EdgeInsets.only(right: 24),
                  padding: const EdgeInsets.only(top: 4, bottom: 11),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: _tab == item.$1 ? LeadsTokens.green : Colors.transparent, width: 2)),
                  ),
                  child: Row(
                    children: [
                      Text(
                        item.$2,
                        style: AppShellTokens.inter(
                          fontSize: 13.5,
                          fontWeight: _tab == item.$1 ? FontWeight.w600 : FontWeight.w500,
                          color: _tab == item.$1 ? LeadsTokens.green : LeadsTokens.muted(context),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7),
                        decoration: BoxDecoration(color: LeadsTokens.softBg(context), borderRadius: BorderRadius.circular(999)),
                        child: Text('${item.$3}', style: AppShellTokens.inter(fontSize: 11, color: LeadsTokens.muted(context))),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _activity() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.readOnly) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              LeadsFilterSelect<String>(
                value: _noteType,
                width: 114,
                height: 38,
                minMenuWidth: 132,
                options: const [
                  LeadsSelectOption(value: 'Note', label: 'Note'),
                  LeadsSelectOption(value: 'Call log', label: 'Call log'),
                  LeadsSelectOption(value: 'Remark', label: 'Remark'),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _noteType = value);
                },
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 38,
                  child: TextField(
                    controller: _note,
                    style: AppShellTokens.inter(fontSize: 13, color: LeadsTokens.ink(context)),
                    decoration: InputDecoration(
                      hintText: 'Add a note, call summary or remark…',
                      hintStyle: AppShellTokens.inter(fontSize: 13, color: LeadsTokens.muted(context)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: BorderSide(color: LeadsTokens.line(context))),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: BorderSide(color: LeadsTokens.line(context))),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _action(_saving ? 'Saving' : 'Save', _saving ? () {} : _save, primary: true),
            ],
          ),
          const SizedBox(height: 16),
        ],
        if (widget.activity.isEmpty)
          Text('No activity yet.', style: AppShellTokens.inter(fontSize: 12.5, color: LeadsTokens.muted(context)))
        else
          for (final entry in widget.activity)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    margin: const EdgeInsets.only(top: 4),
                    decoration: BoxDecoration(color: entry.dotColor, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(entry.meta, style: AppShellTokens.inter(fontSize: 11.5, color: LeadsTokens.muted(context))),
                        Text(entry.text, style: AppShellTokens.inter(fontSize: 13, height: 1.45, color: LeadsTokens.ink(context))),
                      ],
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }

  Widget _matches() {
    if (widget.matches.isEmpty) {
      return Text('No matching properties right now.', style: AppShellTokens.inter(fontSize: 12.5, color: LeadsTokens.muted(context)));
    }
    const tintBgs = [
      Color(0xFFECFDF5),
      Color(0xFFFEF3C7),
      Color(0xFFEFF6FF),
      Color(0xFFF5F3FF),
    ];
    const tintFgs = [
      Color(0xFF047857),
      Color(0xFFD97706),
      Color(0xFF2563EB),
      Color(0xFF7C3AED),
    ];
    final isDark = LeadsTokens.isDark(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${widget.matches.length} available properties match BHK, budget and area',
                style: AppShellTokens.inter(fontSize: 13, color: LeadsTokens.muted(context)),
              ),
            ),
            if (!widget.readOnly) ...[
              const SizedBox(width: 12),
              Material(
                color: const Color(0xFF2563EB),
                borderRadius: BorderRadius.circular(9),
                child: InkWell(
                  onTap: widget.onMatches,
                  borderRadius: BorderRadius.circular(9),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    child: Text(
                      'Select & share',
                      style: AppShellTokens.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final twoCol = constraints.maxWidth >= 600;
            final cardWidth = twoCol ? (constraints.maxWidth - 12) / 2 : constraints.maxWidth;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (var i = 0; i < widget.matches.length; i++)
                  Builder(
                    builder: (context) {
                      final match = widget.matches[i];
                      final bg = isDark
                          ? tintFgs[i % tintFgs.length].withValues(alpha: 0.16)
                          : tintBgs[i % tintBgs.length];
                      final fg = tintFgs[i % tintFgs.length];
                      return Container(
                        width: cardWidth,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: LeadsTokens.panelBg(context),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: LeadsTokens.line(context)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: bg,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(Icons.home_rounded, size: 20, color: fg),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    match.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppShellTokens.inter(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: LeadsTokens.ink(context),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    match.subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppShellTokens.inter(
                                      fontSize: 12,
                                      color: LeadsTokens.muted(context),
                                    ),
                                  ),
                                  if (match.priceLine.isNotEmpty) ...[
                                    const SizedBox(height: 1),
                                    Text(
                                      match.priceLine,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppShellTokens.inter(
                                        fontSize: 12,
                                        color: LeadsTokens.muted(context),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${match.score}%',
                                  style: AppShellTokens.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: LeadsTokens.green,
                                  ),
                                ),
                                Text(
                                  'match',
                                  style: AppShellTokens.inter(
                                    fontSize: 11,
                                    color: LeadsTokens.muted(context),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _rows(List<LeadViewRow> rows, String empty, VoidCallback? action, String? actionLabel) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (action != null && actionLabel != null) ...[
          Row(
            children: [
              Expanded(
                child: rows.isEmpty
                    ? Text(empty, style: AppShellTokens.inter(fontSize: 12.5, color: LeadsTokens.muted(context)))
                    : const SizedBox.shrink(),
              ),
              _action(actionLabel, action, small: true),
            ],
          ),
          if (rows.isNotEmpty) const SizedBox(height: 10),
        ] else if (rows.isEmpty)
          Text(empty, style: AppShellTokens.inter(fontSize: 12.5, color: LeadsTokens.muted(context))),
        for (final row in rows)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: LeadsTokens.line(context)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(row.title, style: AppShellTokens.inter(fontSize: 13, fontWeight: FontWeight.w700, color: LeadsTokens.ink(context))),
                Text(row.subtitle, style: AppShellTokens.inter(fontSize: 12.5, color: LeadsTokens.muted(context))),
              ],
            ),
          ),
      ],
    );
  }

  Widget _card({required Widget child, String? title, Widget? trailing}) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: LeadsTokens.panelBg(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: LeadsTokens.line(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: LeadsTokens.line(context)))),
              child: Row(
                children: [
                  Text(title, style: AppShellTokens.inter(fontSize: 14.5, fontWeight: FontWeight.w700, color: LeadsTokens.ink(context))),
                  const Spacer(),
                  ?trailing,
                ],
              ),
            ),
          Padding(padding: const EdgeInsets.all(16), child: child),
        ],
      ),
    );
  }

  Widget _kv(String label, String value, bool warn) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: LeadsTokens.line(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppShellTokens.inter(fontSize: 11, color: LeadsTokens.muted(context))),
          const SizedBox(height: 2),
          Text(value, style: AppShellTokens.inter(fontSize: 13.5, fontWeight: FontWeight.w600, color: warn ? LeadsTokens.red : LeadsTokens.ink(context))),
        ],
      ),
    );
  }

  Widget _sideRow(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: LeadsTokens.line(context), style: BorderStyle.solid))),
      child: Row(
        children: [
          Expanded(child: Text(label, style: AppShellTokens.inter(fontSize: 13, color: LeadsTokens.muted(context)))),
          Flexible(child: Text(value, textAlign: TextAlign.right, style: AppShellTokens.inter(fontSize: 13, fontWeight: FontWeight.w700, color: LeadsTokens.ink(context)))),
        ],
      ),
    );
  }

  Widget _meta(String text, {IconData? icon}) {
    if (icon == null) {
      return Text(text, style: AppShellTokens.inter(fontSize: 13, color: LeadsTokens.muted(context)));
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13.5, color: LeadsTokens.muted(context)),
        const SizedBox(width: 5),
        Text(text, style: AppShellTokens.inter(fontSize: 12.5, color: LeadsTokens.muted(context))),
      ],
    );
  }

  Widget _pill(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(text, style: AppShellTokens.inter(fontSize: 12, fontWeight: FontWeight.w600, color: fg)),
    );
  }

  Widget _action(
    String label,
    VoidCallback onPressed, {
    bool primary = false,
    bool danger = false,
    bool small = false,
    IconData? icon,
    Color? iconColor,
  }) {
    final bg = primary ? LeadsTokens.green : LeadsTokens.panelBg(context);
    final fg = primary ? Colors.white : danger ? LeadsTokens.red : LeadsTokens.ink(context);
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: onPressed,
        child: Container(
          height: small ? 32 : 38,
          padding: EdgeInsets.symmetric(horizontal: small ? 12 : 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: primary ? LeadsTokens.green : LeadsTokens.line(context)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: small ? 14 : 15, color: iconColor ?? fg),
                const SizedBox(width: 6),
              ],
              Text(label, style: AppShellTokens.inter(fontSize: small ? 12.5 : 13, fontWeight: FontWeight.w600, color: fg)),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepCell extends StatelessWidget {
  const _StepCell({
    required this.label,
    required this.width,
    required this.done,
    required this.current,
    required this.last,
    this.isRejected = false,
  });

  final String label;
  final double width;
  final bool done;
  final bool current;
  final bool last;
  final bool isRejected;

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color fg;
    if (current) {
      bg = isRejected ? LeadsTokens.red : LeadsTokens.green;
      fg = Colors.white;
    } else if (done) {
      bg = LeadsTokens.isDark(context) ? const Color(0x2410B981) : LeadsTokens.greenBadgeBg;
      fg = LeadsTokens.green;
    } else {
      bg = Colors.transparent;
      fg = isRejected ? LeadsTokens.red : LeadsTokens.muted(context);
    }
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      width: width,
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        border: Border(right: last ? BorderSide.none : BorderSide(color: LeadsTokens.line(context))),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            done ? '✓ $label' : label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppShellTokens.inter(fontSize: 12, fontWeight: FontWeight.w600, color: fg),
          ),
          if (current)
            Text('current', style: AppShellTokens.inter(fontSize: 10.5, fontWeight: FontWeight.w500, color: Colors.white.withValues(alpha: 0.85))),
        ],
      ),
    );
  }
}
