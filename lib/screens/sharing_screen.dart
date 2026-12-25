import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../layout/adaptive_layout.dart';
import '../layout/breakpoints.dart';
import '../models/share_grant.dart';
import '../providers/medication_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/hud_components.dart';
import 'caregiver_view_screen.dart';

class SharingScreen extends StatefulWidget {
  const SharingScreen({super.key});

  @override
  State<SharingScreen> createState() => _SharingScreenState();
}

class _SharingScreenState extends State<SharingScreen> {
  final _contactController = TextEditingController();
  final _inviteCodeController = TextEditingController();
  ShareScope _selectedScope = ShareScope.viewSchedule;
  bool _includeMedNameInAlerts = false;
  bool _busy = false;
  bool _acceptBusy = false;
  String? _lastCreatedToken;
  List<ShareGrant> _sharedWithMe = const [];

  @override
  void initState() {
    super.initState();
    _loadSharedWithMe();
  }

  @override
  void dispose() {
    _contactController.dispose();
    _inviteCodeController.dispose();
    super.dispose();
  }

  Future<void> _loadSharedWithMe() async {
    final controller = context.read<MedicationController>();
    final grants = await controller.fetchCaregiverGrants();
    if (!mounted) return;
    setState(() => _sharedWithMe = grants);
  }

  Future<void> _acceptInvite() async {
    final code = _inviteCodeController.text.trim();
    if (code.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Paste the one-time invite code first.'),
        ),
      );
      return;
    }

    setState(() => _acceptBusy = true);
    try {
      final controller = context.read<MedicationController>();
      final grant = await controller.acceptShareInvite(oneTimeToken: code);
      _inviteCodeController.clear();
      await _loadSharedWithMe();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Invite accepted (${grant.scope.label}).'),
        ),
      );
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CaregiverViewScreen(grant: grant),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    } finally {
      if (mounted) setState(() => _acceptBusy = false);
    }
  }

  Future<void> _createInvite() async {
    final contact = _contactController.text.trim();
    if (contact.length < 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid caregiver email or phone number.'),
        ),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final controller = context.read<MedicationController>();
      final created = await controller.createShareGrant(
        caregiverContact: contact,
        scope: _selectedScope,
        includeMedNameInAlerts: _includeMedNameInAlerts,
      );
      _contactController.clear();
      setState(() => _lastCreatedToken = created.oneTimeToken);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Invitation created (expires in 72 hours, single-use token).',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<MedicationController>();
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final isExpanded = windowSizeClassOf(context) == WindowSizeClass.expanded;
    final hinge = AdaptiveBreakpoints.verticalHingeBoundsOf(context);
    final minTapTarget = minTapTargetForPlatform(context);
    final activeGrants = controller.shareGrants
        .where((g) => g.status != ShareStatus.revoked)
        .toList();
    final consentRecords = controller.consentRecords.reversed.toList();

    final inviteSection = <Widget>[
      GlassHudCard(
        accentColor: accent,
        showCornerTicks: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.shield_outlined, color: accent, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Sharing is OFF by default. Every grant requires explicit consent, uses a SHA-256 hashed contact & single-use 72-hour token, and can be revoked immediately.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      const HudSectionHeader(title: 'Create Explicit Share Grant'),
      const SizedBox(height: 10),
      GlassHudCard(
        accentColor: accent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _contactController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Caregiver email or phone',
                hintText: 'Stored as SHA-256 hash only',
                prefixIcon: Icon(Icons.person_add_alt_1_rounded),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'GRANTED SCOPE',
              style: AppTheme.hudLabelStyle(context, fontSize: 10),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final scope in ShareScope.values)
                  ChoiceChip(
                    label: Text(scope.label),
                    selected: _selectedScope == scope,
                    onSelected: (_) => setState(() => _selectedScope = scope),
                  ),
              ],
            ),
            if (_selectedScope == ShareScope.receiveMissedAlerts) ...[
              const SizedBox(height: 8),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Include medication name in alerts'),
                subtitle: const Text(
                  'Off by default ("A scheduled dose was missed").',
                ),
                value: _includeMedNameInAlerts,
                onChanged: (v) => setState(() => _includeMedNameInAlerts = v),
              ),
            ],
            const SizedBox(height: 14),
            AdaptiveFocusHover(
              borderRadius: 12,
              child: FilledButton.icon(
                onPressed: _busy ? null : _createInvite,
                style: FilledButton.styleFrom(
                  minimumSize: Size(0, minTapTarget),
                ),
                icon: const Icon(Icons.send_rounded, size: 18),
                label: const Text('CREATE INVITE (72H)'),
              ),
            ),
            if (_lastCreatedToken != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'One-time invite code: $_lastCreatedToken',
                        style: AppTheme.monoStyle(
                          context,
                          fontSize: 10.5,
                          color: accent,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Copy invite code',
                      constraints: BoxConstraints(
                        minWidth: minTapTarget,
                        minHeight: minTapTarget,
                      ),
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(text: _lastCreatedToken!),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Invite token copied.'),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    ];

    final grantsSection = <Widget>[
      const HudSectionHeader(title: 'Accept Invite Code (Caregiver)'),
      const SizedBox(height: 10),
      GlassHudCard(
        accentColor: theme.colorScheme.secondary,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Have a 72-hour invite code from a family member? Paste it here to view only the scope they granted.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _inviteCodeController,
              decoration: const InputDecoration(
                labelText: 'One-time invite code',
                hintText: 'Paste UUID invite code',
                prefixIcon: Icon(Icons.vpn_key_outlined),
              ),
            ),
            const SizedBox(height: 12),
            AdaptiveFocusHover(
              borderRadius: 12,
              child: OutlinedButton.icon(
                onPressed: _acceptBusy ? null : _acceptInvite,
                style: OutlinedButton.styleFrom(
                  minimumSize: Size(0, minTapTarget),
                ),
                icon: _acceptBusy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_circle_outline_rounded, size: 18),
                label: const Text('ACCEPT INVITE'),
              ),
            ),
          ],
        ),
      ),
      if (_sharedWithMe.isNotEmpty) ...[
        const SizedBox(height: 20),
        HudSectionHeader(
          title: 'Shared With Me',
          counter: _sharedWithMe.length.toString().padLeft(2, '0'),
        ),
        const SizedBox(height: 10),
        for (final shared in _sharedWithMe) ...[
          GlassHudCard(
            accentColor: AppTheme.statusTaken,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shared.scope.label,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'ACTIVE • READ-ONLY',
                      style: AppTheme.hudLabelStyle(
                        context,
                        fontSize: 9.2,
                        color: AppTheme.statusTaken,
                      ),
                    ),
                  ],
                ),
                AdaptiveFocusHover(
                  borderRadius: 12,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: Size(minTapTarget, minTapTarget),
                    ),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => CaregiverViewScreen(grant: shared),
                      ),
                    ),
                    icon: const Icon(Icons.visibility_outlined, size: 16),
                    label: const Text('OPEN'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
      const SizedBox(height: 20),
      HudSectionHeader(
        title: 'Active & Invited Grants',
        counter: activeGrants.length.toString().padLeft(2, '0'),
      ),
      const SizedBox(height: 10),
      if (activeGrants.isEmpty)
        GlassHudCard(
          child: Center(
            child: Text(
              'No active caregivers. Your data is completely private.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        )
      else
        for (final grant in activeGrants) ...[
          GlassHudCard(
            accentColor: grant.status == ShareStatus.active
                ? AppTheme.statusTaken
                : AppTheme.statusSnoozed,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 160),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${grant.scope.label}  •  ${grant.status.label.toUpperCase()}',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Contact Hash: ${grant.caregiverContactHash.substring(0, 14)}…',
                        style: AppTheme.monoStyle(
                          context,
                          fontSize: 10.5,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (grant.expiresAt != null &&
                          grant.status == ShareStatus.invited) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Expires: ${DateFormat('MMM d, HH:mm').format(grant.expiresAt!.toLocal())}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppTheme.statusSnoozed,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                AdaptiveFocusHover(
                  borderRadius: 12,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      minimumSize: Size(minTapTarget, minTapTarget),
                    ),
                    onPressed: () async {
                      await controller.revokeShareGrant(grant.id);
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Grant revoked immediately. Caregiver cache marked for purge.',
                          ),
                        ),
                      );
                    },
                    icon: const Icon(
                      Icons.block_rounded,
                      size: 16,
                      color: AppTheme.statusSkipped,
                    ),
                    label: const Text(
                      'REVOKE',
                      style: TextStyle(color: AppTheme.statusSkipped),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      const SizedBox(height: 20),
      HudSectionHeader(
        title: 'Consent Audit Log',
        counter: consentRecords.length.toString().padLeft(2, '0'),
      ),
      const SizedBox(height: 10),
      if (consentRecords.isEmpty)
        GlassHudCard(
          child: Center(
            child: Text(
              'No consent events recorded yet.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        )
      else
        for (final record in consentRecords.take(15)) ...[
          GlassHudCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  record.action.label.toUpperCase(),
                  style: AppTheme.hudLabelStyle(
                    context,
                    fontSize: 10,
                    color: record.action == ConsentAction.revoked
                        ? AppTheme.statusSkipped
                        : accent,
                  ),
                ),
                Text(
                  DateFormat('yyyy-MM-dd HH:mm')
                      .format(record.timestamp.toLocal()),
                  style: AppTheme.monoStyle(
                    context,
                    fontSize: 10.5,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
        ],
    ];

    final hingeGap = hinge != null ? hinge.width + 16.0 : 16.0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Caregiver & Family Sharing'),
      ),
      body: HudGridBackground(
        child: SafeArea(
          top: false,
          child: isExpanded
              ? AdaptiveContentContainer(
                  maxWidth: AdaptiveBreakpoints.dashboardMaxWidth,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 5,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: inviteSection,
                          ),
                        ),
                        SizedBox(width: hingeGap),
                        Expanded(
                          flex: 5,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: grantsSection,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : AdaptiveContentContainer(
                  maxWidth: AdaptiveBreakpoints.listMaxWidth,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                    children: [
                      ...inviteSection,
                      const SizedBox(height: 20),
                      ...grantsSection,
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}
