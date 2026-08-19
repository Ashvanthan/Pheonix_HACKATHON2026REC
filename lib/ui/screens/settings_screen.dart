import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../state/app_providers.dart';
import '../../state/locale_provider.dart';
import '../widgets/page_scaffold.dart';
import '../widgets/surface_card.dart';

/// Language, backend connection and app info.
///
/// The connection controls are the practical half of CLAUDE.md Section 21: a
/// demo can be pointed from fixtures at a teammate's FastAPI instance without a
/// rebuild, which is what makes parallel frontend/backend work usable on the
/// day of integration.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = ref.watch(localeProvider);
    final useMock = ref.watch(dataSourceProvider);
    final baseUrl = ref.watch(baseUrlProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          AppSpace.lg,
          AppSpace.page,
          AppSpace.xxxl,
        ),
        children: [
          ContentColumn(
            maxWidth: 720,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(label: l10n.settingsLanguage),
                SurfaceCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      _LanguageOption(
                        label: l10n.settingsLanguageEnglish,
                        selected: locale?.languageCode == 'en',
                        onTap: () => ref
                            .read(localeProvider.notifier)
                            .setLocale(const Locale('en')),
                      ),
                      const Divider(height: 1, color: AppColors.grid),
                      _LanguageOption(
                        label: l10n.settingsLanguageTamil,
                        selected: locale?.languageCode == 'ta',
                        onTap: () => ref
                            .read(localeProvider.notifier)
                            .setLocale(const Locale('ta')),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpace.xl),
                SectionHeader(label: l10n.settingsConnection),
                SurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(l10n.settingsDataSource,
                                    style: AppText.bodyStrong),
                                const SizedBox(height: 2),
                                Text(
                                  useMock
                                      ? l10n.settingsDataSourceMock
                                      : l10n.settingsDataSourceLive,
                                  style: AppText.caption,
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: !useMock,
                            activeThumbColor: AppColors.amber,
                            onChanged: (live) => ref
                                .read(dataSourceProvider.notifier)
                                .setUseMock(!live),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.lg),
                      const Divider(color: AppColors.grid),
                      const SizedBox(height: AppSpace.lg),
                      Text(l10n.settingsApiBaseUrl, style: AppText.bodyStrong),
                      const SizedBox(height: AppSpace.sm),
                      _BaseUrlField(
                        initialValue: baseUrl,
                        onSubmitted: (value) => ref
                            .read(baseUrlProvider.notifier)
                            .setBaseUrl(value),
                      ),
                      const SizedBox(height: AppSpace.sm),
                      Text(
                        '$baseUrl${AppConfig.apiVersionPrefix}',
                        style: AppText.caption.copyWith(fontSize: 11),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpace.xl),
                SectionHeader(label: l10n.settingsAbout),
                SurfaceCard(
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [AppColors.amber, AppColors.amberDeep],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: AppRadius.sm,
                        ),
                        child: const Icon(
                          Icons.bolt_rounded,
                          size: 21,
                          color: AppColors.onAmber,
                        ),
                      ),
                      const SizedBox(width: AppSpace.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l10n.appName, style: AppText.bodyStrong),
                            const SizedBox(height: 2),
                            Text(
                              l10n.settingsVersion(AppConfig.appVersion),
                              style: AppText.caption,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LanguageOption extends StatelessWidget {
  const _LanguageOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.lg,
            vertical: AppSpace.lg,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: selected ? AppText.bodyStrong : AppText.body,
                ),
              ),
              if (selected)
                const Icon(
                  Icons.check_rounded,
                  size: 19,
                  color: AppColors.amber,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Editable backend URL. Commits on submit rather than on every keystroke, so
/// a half-typed host never becomes the active base URL.
class _BaseUrlField extends StatefulWidget {
  const _BaseUrlField({required this.initialValue, required this.onSubmitted});

  final String initialValue;
  final ValueChanged<String> onSubmitted;

  @override
  State<_BaseUrlField> createState() => _BaseUrlFieldState();
}

class _BaseUrlFieldState extends State<_BaseUrlField> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialValue);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      keyboardType: TextInputType.url,
      autocorrect: false,
      style: AppText.body.copyWith(color: AppColors.textPrimary),
      decoration: const InputDecoration(
        hintText: 'http://localhost:8000',
        prefixIcon: Icon(Icons.dns_outlined, size: 19),
      ),
      onSubmitted: widget.onSubmitted,
      onTapOutside: (_) {
        FocusManager.instance.primaryFocus?.unfocus();
        widget.onSubmitted(_controller.text);
      },
    );
  }
}
