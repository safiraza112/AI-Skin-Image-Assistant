import 'package:flutter/material.dart';

import '../data/conditions_data.dart';
import '../services/api_service.dart';
import '../services/on_device_classifier.dart';
import '../services/settings_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'history_screen.dart';

/// Screen 7: Profile, privacy controls, backend URL and system architecture.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final TextEditingController _urlController = TextEditingController(text: SettingsService.baseUrl);
  bool _keepImages = SettingsService.keepImages;
  bool _stripMetadata = SettingsService.stripMetadata;
  bool _testing = false;
  HealthStatus? _health;
  bool _onDevice = SettingsService.useOnDevice;
  bool? _modelReady;

  @override
  void initState() {
    super.initState();
    _checkModel();
  }

  Future<void> _checkModel() async {
    final ok = await OnDeviceClassifier.instance.ensureLoaded();
    if (!mounted) return;
    setState(() => _modelReady = ok);
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _saveUrl() async {
    FocusScope.of(context).unfocus();
    final normalized = SettingsService.normalizeBaseUrl(_urlController.text);
    if (normalized == null) {
      showAppSnack(context, 'Invalid URL. Example: http://192.168.1.5:8000', error: true);
      return;
    }
    await SettingsService.setBaseUrl(normalized);
    if (!mounted) return;
    setState(() {
      _urlController.text = normalized;
      _health = null;
    });
    showAppSnack(context, 'Backend URL saved');
  }

  Future<void> _testConnection() async {
    FocusScope.of(context).unfocus();
    final normalized = SettingsService.normalizeBaseUrl(_urlController.text);
    if (normalized == null) {
      showAppSnack(context, 'Invalid URL. Example: http://192.168.1.5:8000', error: true);
      return;
    }
    setState(() {
      _testing = true;
      _health = null;
    });
    final status = await ApiService.checkHealth(baseOverride: normalized);
    if (!mounted) return;
    setState(() {
      _testing = false;
      _health = status;
    });
  }

  void _usePreset(String url) {
    setState(() {
      _urlController.text = url;
      _health = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          Text('Profile & System Info', style: AppText.display(size: 18)),
          Text('SMI University • Software Engineering Project',
              style: AppText.body(size: 11, color: AppColors.slate500)),
          const SizedBox(height: 12),
          _profileCard(),
          const SizedBox(height: 12),
          _supervisorCard(),
          const SizedBox(height: 12),
          _engineCard(),
          const SizedBox(height: 12),
          _apiCard(),
          const SizedBox(height: 12),
          _privacyCard(),
          const SizedBox(height: 12),
          _architectureCard(),
        ],
      ),
    );
  }

  Widget _profileCard() {
    return AppCard(
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.teal600, AppColors.slate900],
              ),
            ),
            child: Text('SR', style: AppText.display(size: 18, color: Colors.white)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppInfo.developer, style: AppText.display(size: 16)),
                Text('Seat No: ${AppInfo.seatNo}',
                    style: AppText.body(size: 12, weight: FontWeight.w600, color: AppColors.teal700)),
                Text(AppInfo.department,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body(size: 11, color: AppColors.slate500)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _supervisorCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.teal50,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.teal200),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('PROJECT SUPERVISOR', style: AppText.caps(size: 10, color: AppColors.teal700)),
                const SizedBox(height: 2),
                Text(AppInfo.supervisor,
                    style: AppText.body(size: 12, weight: FontWeight.w800, color: AppColors.slate900)),
                Text(AppInfo.university, style: AppText.body(size: 10, color: AppColors.slate600)),
              ],
            ),
          ),
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: AppColors.teal600, borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _engineCard() {
    final ready = _modelReady;
    final String status;
    final Color color;
    if (ready == null) {
      status = 'Checking on-device model...';
      color = AppColors.slate500;
    } else if (ready) {
      status = 'On-device model loaded \u2022 works offline, no server needed';
      color = AppColors.teal700;
    } else {
      status = OnDeviceClassifier.instance.loadError ?? 'On-device model not found';
      color = AppColors.rose700;
    }
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('AI ENGINE', style: AppText.caps(size: 11)),
          const SizedBox(height: 8),
          _switchRow(
            'Use On-Device AI (Free & Offline)',
            'Runs the MobileNetV2 TFLite model on this phone. Off = use FastAPI server.',
            _onDevice,
            (v) async {
              setState(() => _onDevice = v);
              await SettingsService.setUseOnDevice(v);
              if (mounted) showAppSnack(context, v ? 'On-device AI enabled' : 'Server (FastAPI) mode enabled');
            },
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                ready == true ? Icons.check_circle_rounded : Icons.info_outline_rounded,
                size: 15,
                color: color,
              ),
              const SizedBox(width: 6),
              Expanded(child: Text(status, style: AppText.body(size: 11, weight: FontWeight.w600, color: color))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _apiCard() {
    final h = _health;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('BACKEND API URL (OPTIONAL)', style: AppText.caps(size: 11)),
          const SizedBox(height: 8),
          TextField(
            controller: _urlController,
            keyboardType: TextInputType.url,
            autocorrect: false,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _saveUrl(),
            style: AppText.body(size: 12, color: AppColors.slate800),
            decoration: const InputDecoration(
              hintText: 'http://192.168.1.5:8000',
              prefixIcon: Icon(Icons.link_rounded, size: 18, color: AppColors.slate400),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              PillButton(
                label: 'Emulator 10.0.2.2',
                selected: false,
                onTap: () => _usePreset('http://10.0.2.2:8000'),
              ),
              PillButton(
                label: 'Localhost',
                selected: false,
                onTap: () => _usePreset('http://127.0.0.1:8000'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Real phone: use your PC’s Wi-Fi IP (run "ipconfig" on Windows), e.g. http://192.168.1.5:8000. Phone and PC must be on the same Wi-Fi.',
            style: AppText.body(size: 10, color: AppColors.slate500, height: 1.4),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.slate200),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: _testing ? null : _testConnection,
                    child: _testing
                        ? const SizedBox(
                            width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.teal600))
                        : Text('Test Connection',
                            style: AppText.body(size: 12, weight: FontWeight.w600, color: AppColors.slate700)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.teal600,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: _saveUrl,
                    child: Text('Save URL', style: AppText.body(size: 12, weight: FontWeight.w700, color: Colors.white)),
                  ),
                ),
              ),
            ],
          ),
          if (h != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: h.online ? AppColors.teal50 : AppColors.rose50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: h.online ? AppColors.teal200 : AppColors.rose200),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    h.online ? Icons.check_circle_rounded : Icons.cloud_off_rounded,
                    size: 16,
                    color: h.online ? AppColors.teal600 : AppColors.rose600,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      h.message,
                      style: AppText.body(
                        size: 11,
                        weight: FontWeight.w600,
                        color: h.online ? AppColors.teal900 : AppColors.rose900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _switchRow(String title, String subtitle, bool value, ValueChanged<bool> onChanged) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppText.body(size: 12, weight: FontWeight.w700, color: AppColors.slate800)),
              Text(subtitle, style: AppText.body(size: 10, color: AppColors.slate500)),
            ],
          ),
        ),
        Switch(value: value, onChanged: onChanged),
      ],
    );
  }

  Widget _privacyCard() {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('PRIVACY & DATA CONTROLS', style: AppText.caps(size: 11)),
          const SizedBox(height: 8),
          _switchRow('Keep Images On-Device', 'Save scan photos in app-private storage with history', _keepImages,
              (v) async {
            setState(() => _keepImages = v);
            await SettingsService.setKeepImages(v);
            if (mounted) showAppSnack(context, v ? 'Scan photos will be kept on device' : 'Only reports will be saved');
          }),
          const Divider(height: 18, color: AppColors.slate100),
          _switchRow('Anonymize API Inference', 'Strip EXIF / GPS metadata before FastAPI upload', _stripMetadata,
              (v) async {
            setState(() => _stripMetadata = v);
            await SettingsService.setStripMetadata(v);
            if (mounted) showAppSnack(context, v ? 'EXIF stripping enabled' : 'EXIF stripping disabled');
          }),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 42,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                backgroundColor: AppColors.rose50,
                side: const BorderSide(color: AppColors.rose200),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () => confirmAndClearHistory(context),
              icon: const Icon(Icons.delete_outline_rounded, size: 16, color: AppColors.rose700),
              label: Text('Wipe Local Scan History',
                  style: AppText.body(size: 12, weight: FontWeight.w600, color: AppColors.rose700)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _archTile(String label, String value, {bool accent = false}) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.slate800.op(0.8),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.slate700.op(0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(label, style: AppText.body(size: 10, color: AppColors.slate400)),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.body(size: 11, weight: FontWeight.w700, color: accent ? AppColors.teal300 : Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _architectureCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.slate900, borderRadius: BorderRadius.circular(24)),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Text('AI & BACKEND STACK', style: AppText.caps(size: 11, color: AppColors.teal400))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.emerald500.op(0.2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text('v1.0',
                    style: AppText.body(size: 10, weight: FontWeight.w600, color: AppColors.emerald300)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 2.6,
            children: [
              _archTile('Mobile UI', 'Flutter & Dart'),
              _archTile('Backend API', 'Python FastAPI'),
              _archTile('CNN Model', '${AppInfo.modelName} (TF)', accent: true),
              _archTile('Local Storage', 'SQLite (sqflite)', accent: true),
            ],
          ),
        ],
      ),
    );
  }
}
