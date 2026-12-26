import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../layout/adaptive_layout.dart';
import '../layout/breakpoints.dart';
import '../providers/medication_controller.dart';
import '../services/partner_attribution_service.dart';
import '../services/telemetry_service.dart';
import '../theme/app_theme.dart';
import '../widgets/data_backup_sheet.dart';
import '../widgets/hud_components.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, this.isLaunchGate = false});

  /// When `true`, rendered as the initial launch welcome/sign-in gate with a
  /// **Continue as Guest** button instead of a back arrow.
  final bool isLaunchGate;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _partnerCodeController = TextEditingController();

  bool _isCreateMode = true;
  bool _obscurePassword = true;
  bool _busy = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (widget.isLaunchGate) {
      TelemetryService.instance.logEvent('onboarding_auth_shown');
    }
    _loadSavedPartnerCode();
  }

  Future<void> _loadSavedPartnerCode() async {
    final saved = await PartnerAttributionService.instance.loadPartnerCode();
    if (mounted && saved != null && _partnerCodeController.text.isEmpty) {
      _partnerCodeController.text = saved;
    }
  }

  Future<String?> _persistPartnerCodeIfPresent() async {
    final raw = _partnerCodeController.text.trim();
    if (raw.isEmpty) return null;
    final valid = await PartnerAttributionService.instance.savePartnerCode(raw);
    if (valid != null) {
      await TelemetryService.instance.logEvent(
        'partner_code_attributed',
        partnerCode: valid,
      );
    }
    return valid;
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _partnerCodeController.dispose();
    super.dispose();
  }

  Future<void> _submitEmail() async {
    if (!_formKey.currentState!.validate()) return;
    final controller = context.read<MedicationController>();
    setState(() {
      _busy = true;
      _errorMessage = null;
    });

    try {
      final partnerCode = await _persistPartnerCodeIfPresent();
      if (_isCreateMode) {
        await controller.createOrLinkAccount(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
      } else {
        await controller.signInWithEmail(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
      }
      await TelemetryService.instance.logEvent(
        'auth_signed_in',
        method: 'email',
        partnerCode: partnerCode,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isCreateMode
                ? 'Account created & synced to Firebase.'
                : 'Signed in & synced from Firebase.',
          ),
        ),
      );
      if (!widget.isLaunchGate) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = _cleanError(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitGoogle() async {
    final controller = context.read<MedicationController>();
    setState(() {
      _busy = true;
      _errorMessage = null;
    });

    try {
      final partnerCode = await _persistPartnerCodeIfPresent();
      await controller.signInWithGoogle();
      await TelemetryService.instance.logEvent(
        'auth_signed_in',
        method: 'google',
        partnerCode: partnerCode,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Signed in with Google & synced to cloud.'),
        ),
      );
      if (!widget.isLaunchGate) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = _cleanError(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _continueAsGuest() async {
    final partnerCode = await _persistPartnerCodeIfPresent();
    await TelemetryService.instance.logEvent(
      'onboarding_guest_chosen',
      partnerCode: partnerCode,
    );
    if (!mounted) return;
    final controller = context.read<MedicationController>();
    await controller.continueAsGuest();
    if (!mounted) return;
    if (!widget.isLaunchGate) Navigator.of(context).pop();
  }

  String _cleanError(Object error) {
    final text = error.toString();
    return text.replaceFirst('Bad state: ', '').replaceFirst('Exception: ', '');
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<MedicationController>();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = theme.colorScheme.primary;
    final isSignedIn = controller.isSignedInWithAccount;

    return Scaffold(
      appBar: widget.isLaunchGate
          ? null
          : AppBar(
              title: const Text('Account & Cloud Sync'),
            ),
      body: HudGridBackground(
        child: SafeArea(
          child: AdaptiveContentContainer(
            maxWidth: AdaptiveBreakpoints.formMaxWidth,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 36),
              children: [
              if (widget.isLaunchGate) ...[
                const SizedBox(height: 8),
                Center(
                  child: Container(
                    width: 108,
                    height: 108,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: isDark ? 0.35 : 0.2),
                          blurRadius: 26,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(28),
                      child: Image.asset(
                        'assets/branding/splash_logo.png',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      BreathingGlowDot(color: accent, size: 6.5),
                      const SizedBox(width: 8),
                      Text(
                        'Secure Cloud Sync',
                        style: AppTheme.hudLabelStyle(
                          context,
                          fontSize: 10.5,
                          color: accent,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'MedPulse',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Sign in to back up medications, alarms, and adherence streaks across reinstalls — or continue locally as a guest.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 22),
              ] else ...[
                GlassHudCard(
                  accentColor: controller.isCloudConfigured
                      ? (isDark
                          ? AppTheme.statusTaken
                          : AppTheme.statusTakenLight)
                      : AppTheme.statusSnoozed,
                  showCornerTicks: true,
                  child: Row(
                    children: [
                      BreathingGlowDot(
                        color: controller.isCloudConfigured
                            ? (isDark
                                ? AppTheme.statusTaken
                                : AppTheme.statusTakenLight)
                            : AppTheme.statusSnoozed,
                        size: 9,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              controller.isCloudConfigured
                                  ? 'Cloud Sync Active'
                                  : 'Cloud Sync Unavailable',
                              style: AppTheme.hudLabelStyle(
                                context,
                                fontSize: 10.5,
                                color: controller.isCloudConfigured
                                    ? (isDark
                                        ? AppTheme.statusTaken
                                        : AppTheme.statusTakenLight)
                                    : AppTheme.statusSnoozed,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              isSignedIn
                                  ? 'Signed in as ${controller.authUserEmail ?? controller.authUserId}'
                                  : controller.isCloudConfigured
                                      ? 'Sign in with Google or email so your medications survive reinstalls.'
                                      : 'Add android/app/google-services.json and rebuild to enable live cloud sync.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],
              if (isSignedIn) ...[
                GlassHudCard(
                  accentColor: accent,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ACTIVE SESSION',
                        style: AppTheme.hudLabelStyle(
                          context,
                          fontSize: 10,
                          color: accent,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        controller.authUserEmail ?? 'Authenticated Account',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'UID: ${controller.authUserId ?? "-"}',
                        style: AppTheme.monoStyle(
                          context,
                          fontSize: 10.5,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: _busy
                                  ? null
                                  : () async {
                                      setState(() => _busy = true);
                                      try {
                                        await controller.syncNow();
                                        if (!context.mounted) return;
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'All records synced to cloud.',
                                            ),
                                          ),
                                        );
                                      } finally {
                                        if (mounted) {
                                          setState(() => _busy = false);
                                        }
                                      }
                                    },
                              icon: const Icon(
                                Icons.cloud_upload_rounded,
                                size: 18,
                              ),
                              label: const Text('SYNC NOW'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _busy
                                  ? null
                                  : () async {
                                      setState(() => _busy = true);
                                      try {
                                        await controller.pullFromCloud(
                                          merge: true,
                                        );
                                        if (!context.mounted) return;
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Cloud backup restored & merged.',
                                            ),
                                          ),
                                        );
                                      } finally {
                                        if (mounted) {
                                          setState(() => _busy = false);
                                        }
                                      }
                                    },
                              icon: const Icon(
                                Icons.cloud_download_rounded,
                                size: 18,
                              ),
                              label: const Text('RESTORE'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: TextButton.icon(
                          onPressed: _busy
                              ? null
                              : () async {
                                  await controller.signOut();
                                  if (context.mounted && !widget.isLaunchGate) {
                                    Navigator.of(context).pop();
                                  }
                                },
                          icon: const Icon(
                            Icons.logout_rounded,
                            size: 18,
                            color: AppTheme.statusSkipped,
                          ),
                          label: const Text(
                            'SIGN OUT',
                            style: TextStyle(color: AppTheme.statusSkipped),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                // Primary Google Sign-In button
                HudReactiveTap(
                  child: FilledButton.icon(
                    onPressed:
                        (_busy || !controller.isCloudConfigured)
                            ? null
                            : _submitGoogle,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      backgroundColor: isDark ? Colors.white : const Color(0xFF0F1B29),
                      foregroundColor: isDark ? const Color(0xFF07090D) : Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.g_mobiledata_rounded, size: 28),
                    label: const Text(
                      'CONTINUE WITH GOOGLE',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.9,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Divider(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.14),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        'OR WITH EMAIL',
                        style: AppTheme.hudLabelStyle(context, fontSize: 9.5),
                      ),
                    ),
                    Expanded(
                      child: Divider(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.14),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                GlassHudCard(
                  accentColor: accent,
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: ChoiceChip(
                                label: const Center(
                                  child: Text('CREATE ACCOUNT'),
                                ),
                                selected: _isCreateMode,
                                showCheckmark: false,
                                onSelected: (_) => setState(() {
                                  _isCreateMode = true;
                                  _errorMessage = null;
                                }),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ChoiceChip(
                                label: const Center(child: Text('SIGN IN')),
                                selected: !_isCreateMode,
                                showCheckmark: false,
                                onSelected: (_) => setState(() {
                                  _isCreateMode = false;
                                  _errorMessage = null;
                                }),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.email],
                          decoration: const InputDecoration(
                            labelText: 'Email address',
                            prefixIcon: Icon(Icons.alternate_email_rounded),
                          ),
                          validator: (v) {
                            if (v == null || !v.trim().contains('@')) {
                              return 'Enter a valid email address';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          autofillHints: const [AutofillHints.password],
                          decoration: InputDecoration(
                            labelText: 'Password',
                            prefixIcon: const Icon(Icons.lock_outline_rounded),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                              onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                            ),
                          ),
                          validator: (v) {
                            if (v == null || v.length < 6) {
                              return 'Password must be at least 6 characters';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _partnerCodeController,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(
                            labelText: 'Partner code (optional)',
                            hintText: 'e.g. CLINIC01',
                            prefixIcon: Icon(Icons.qr_code_2_rounded),
                          ),
                        ),
                        if (_errorMessage != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppTheme.statusSkipped
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppTheme.statusSkipped
                                    .withValues(alpha: 0.4),
                              ),
                            ),
                            child: Text(
                              _errorMessage!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: AppTheme.statusSkipped,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed:
                              (_busy || !controller.isCloudConfigured)
                                  ? null
                                  : _submitEmail,
                          icon: _busy
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Icon(
                                  _isCreateMode
                                      ? Icons.person_add_alt_1_rounded
                                      : Icons.login_rounded,
                                  size: 18,
                                ),
                          label: Text(
                            _isCreateMode ? 'CREATE & SYNC' : 'SIGN IN',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _continueAsGuest,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.person_outline_rounded, size: 19),
                  label: const Text(
                    'CONTINUE AS GUEST (NO LOGIN)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ],
              if (!widget.isLaunchGate) ...[
                const SizedBox(height: 12),
                TextButton.icon(
                  onPressed: () => DataBackupSheet.show(context),
                  icon: const Icon(Icons.shield_outlined, size: 18),
                  label: const Text('OPEN LOCAL BACKUP & EXPORT'),
                ),
              ],
            ],
            ),
          ),
        ),
      ),
    );
  }
}
