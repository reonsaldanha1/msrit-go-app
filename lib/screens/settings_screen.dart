import 'package:flutter/material.dart';

import '../state/app_controller.dart';
import '../theme/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _usnController = TextEditingController();
  final _passwordController = TextEditingController();
  final _tokenController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureToken = true;

  @override
  void initState() {
    super.initState();
    _syncFieldsFromController();
  }

  void _syncFieldsFromController() {
    final creds = widget.controller.credentials;
    if (creds != null) {
      _usnController.text = creds.usn;
      _passwordController.text = creds.password;
    }
    final token = widget.controller.desktopBearerToken;
    if (token != null) {
      _tokenController.text = token;
    }
  }

  @override
  void dispose() {
    _usnController.dispose();
    _passwordController.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  Future<void> _saveCredentials() async {
    final usn = _usnController.text.trim();
    final password = _passwordController.text;
    if (usn.isEmpty || password.isEmpty) {
      _showSnack('Enter both USN and Contineo password.');
      return;
    }
    await widget.controller.saveCredentials(usn: usn, password: password);
    _showSnack('Credentials saved in encrypted storage.');
  }

  Future<void> _saveToken() async {
    await widget.controller.saveDesktopBearerToken(_tokenController.text);
    _showSnack(
      _tokenController.text.trim().isEmpty
          ? 'API Bearer token cleared.'
          : 'API Bearer token saved.',
    );
  }

  Future<void> _syncApi() async {
    final result = await widget.controller.syncPublicApiMetadata();
    _showSnack(result.message);
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final cooldown = c.cooldownRemainingSeconds;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Contineo Portal Credentials',
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Stored locally with Android Keystore encryption. Used only to auto-fill the in-app portal login.',
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _usnController,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'USN (e.g. 1MS22CS001)',
                    prefixIcon: Icon(Icons.badge_outlined, size: 20),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  decoration: InputDecoration(
                    labelText: 'Contineo Password',
                    prefixIcon: const Icon(Icons.lock_outline, size: 20),
                    suffixIcon: IconButton(
                      onPressed: () {
                        setState(() => _obscurePassword = !_obscurePassword);
                      },
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 20,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: _saveCredentials,
                        child: const Text('Save Credentials'),
                      ),
                    ),
                    if (c.hasCredentials) ...[
                      const SizedBox(width: 10),
                      OutlinedButton(
                        onPressed: () async {
                          await c.clearCredentials();
                          _usnController.clear();
                          _passwordController.clear();
                          _showSnack('Credentials cleared.');
                        },
                        child: const Text('Clear'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: SwitchListTile(
            title: const Text(
              'Demo / Mock Mode',
              style: TextStyle(
                color: AppTheme.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: const Text(
              'Preview attendance and CIE UI with sample MSRIT courses.',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
            ),
            value: c.demoMode,
            activeThumbColor: AppTheme.accent,
            onChanged: (val) => c.setDemoMode(val),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Better University API Sync',
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Cloudflare-safe adapter with 60s minimum cooldown. Optional DesktopSession Bearer token enables pushing extracted academics to /api/v1/desktop/academics.',
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _tokenController,
                  obscureText: _obscureToken,
                  decoration: InputDecoration(
                    labelText: 'DesktopSession Bearer Token (Optional)',
                    prefixIcon: const Icon(Icons.vpn_key_outlined, size: 20),
                    suffixIcon: IconButton(
                      onPressed: () {
                        setState(() => _obscureToken = !_obscureToken);
                      },
                      icon: Icon(
                        _obscureToken
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 20,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _saveToken,
                        child: const Text('Save Token'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: c.isSyncingApi ? null : _syncApi,
                        child: Text(
                          c.isSyncingApi
                              ? 'Syncing...'
                              : cooldown > 0
                                  ? 'Cooldown (${cooldown}s)'
                                  : 'Check API',
                        ),
                      ),
                    ),
                  ],
                ),
                if (c.clientConfig != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    'API Status: ${c.clientConfig!.status} • Latest: v${c.clientConfig!.latestVersion}',
                    style: const TextStyle(
                      color: AppTheme.accent,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: ListTile(
            leading: const Icon(
              Icons.delete_outline_rounded,
              color: AppTheme.statusCritical,
            ),
            title: const Text(
              'Clear Local Academic Cache',
              style: TextStyle(
                color: AppTheme.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: const Text(
              'Removes locally stored attendance & CIE snapshot.',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
            ),
            onTap: () async {
              await c.clearCachedAcademics();
              _showSnack('Local academic cache cleared.');
            },
          ),
        ),
      ],
    );
  }
}
