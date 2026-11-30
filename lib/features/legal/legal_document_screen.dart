import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:hudhud_delivery/app/config/app_env.dart';
import 'package:hudhud_delivery/core/l10n/context_l10n.dart';
import 'package:hudhud_delivery/features/login/presentation/theme/auth_screen_colors.dart';
import 'package:hudhud_delivery/features/settings/presentation/widgets/profile_dark_page.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Which hosted legal page to show.
enum LegalDocumentType {
  terms('terms'),
  privacy('privacy');

  const LegalDocumentType(this.slug);

  /// Path segment under `/legal/` on the API host.
  final String slug;
}

/// Hosted URL for [type], on the same server as this build's API.
///
/// The pages are Blade views in hudhud-delivery-api
/// (`resources/views/legal/`), so the text changes on an API deploy with no
/// app release. `?app=1` hides the site header, since this screen already
/// has a title bar.
Uri legalDocumentUri(LegalDocumentType type) {
  final api = Uri.parse(ApiEnv.baseUrl); // always ends with /api/
  final segments = api.pathSegments.where((s) => s.isNotEmpty).toList();
  if (segments.isNotEmpty && segments.last == 'api') segments.removeLast();
  return api.replace(
    pathSegments: [...segments, 'legal', type.slug],
    queryParameters: const {'app': '1'},
  );
}

/// Terms of Service or Privacy Policy, loaded from the API host in a WebView.
///
/// Opened from Settings and from the sign-in screens, so it must not depend on
/// a signed-in session.
class LegalDocumentScreen extends StatefulWidget {
  const LegalDocumentScreen({super.key, required this.type});

  final LegalDocumentType type;

  static Future<void> open(BuildContext context, LegalDocumentType type) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => LegalDocumentScreen(type: type)),
    );
  }

  @override
  State<LegalDocumentScreen> createState() => _LegalDocumentScreenState();
}

class _LegalDocumentScreenState extends State<LegalDocumentScreen> {
  late final Uri _uri = legalDocumentUri(widget.type);
  late final WebViewController _controller;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      // Static pages: nothing on them needs script.
      ..setJavaScriptMode(JavaScriptMode.disabled)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: _onNavigationRequest,
          onPageStarted: (_) {
            if (mounted) setState(() => _loading = true);
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame == false) return;
            if (mounted) {
              setState(() {
                _loading = false;
                _failed = true;
              });
            }
          },
          onHttpError: (error) {
            final code = error.response?.statusCode ?? 0;
            if (code >= 400 && mounted) {
              setState(() {
                _loading = false;
                _failed = true;
              });
            }
          },
        ),
      );
    _load();
  }

  void _load() {
    setState(() {
      _failed = false;
      _loading = true;
    });
    _controller.loadRequest(_uri);
  }

  /// Keep the other legal pages in the WebView; send mailto:, tel: and any
  /// other site to the system so the WebView never becomes a browser.
  NavigationDecision _onNavigationRequest(NavigationRequest request) {
    final target = Uri.tryParse(request.url);
    if (target == null) return NavigationDecision.prevent;
    final sameHost = target.host == _uri.host &&
        target.pathSegments.contains('legal');
    if (sameHost) return NavigationDecision.navigate;
    launchUrl(target, mode: LaunchMode.externalApplication);
    return NavigationDecision.prevent;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final title = widget.type == LegalDocumentType.terms
        ? l10n.profileTermsOfUse
        : l10n.profilePrivacyPolicy;
    _controller.setBackgroundColor(
      Theme.of(context).scaffoldBackgroundColor,
    );

    return ProfileDarkPage(
      title: title,
      body: Stack(
        children: [
          if (!_failed) WebViewWidget(controller: _controller),
          if (_failed)
            _LoadFailed(
              onRetry: _load,
              onOpenInBrowser: () =>
                  launchUrl(_uri, mode: LaunchMode.externalApplication),
            ),
          if (_loading && !_failed)
            const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}

class _LoadFailed extends StatelessWidget {
  const _LoadFailed({required this.onRetry, required this.onOpenInBrowser});

  final VoidCallback onRetry;
  final VoidCallback onOpenInBrowser;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.wifi_off_rounded,
              size: 48,
              color: AuthScreenColors.textMutedOf(context),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.legalLoadFailed,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                height: 1.5,
                color: AuthScreenColors.textSecondaryOf(context),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: onRetry,
              style: FilledButton.styleFrom(
                backgroundColor: AuthScreenColors.orange,
              ),
              child: Text(l10n.actionTryAgain),
            ),
            TextButton(
              onPressed: onOpenInBrowser,
              child: Text(l10n.legalOpenInBrowser),
            ),
          ],
        ),
      ),
    );
  }
}

/// "By continuing, you agree to our Terms of Use and Privacy Policy" with
/// both names tappable. Shown under the sign-in forms.
class LegalConsentNotice extends StatefulWidget {
  const LegalConsentNotice({super.key, this.textAlign = TextAlign.center});

  final TextAlign textAlign;

  @override
  State<LegalConsentNotice> createState() => _LegalConsentNoticeState();
}

class _LegalConsentNoticeState extends State<LegalConsentNotice> {
  late final TapGestureRecognizer _terms = TapGestureRecognizer()
    ..onTap = () => LegalDocumentScreen.open(context, LegalDocumentType.terms);
  late final TapGestureRecognizer _privacy = TapGestureRecognizer()
    ..onTap =
        () => LegalDocumentScreen.open(context, LegalDocumentType.privacy);

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final base = TextStyle(
      fontSize: 13,
      height: 1.5,
      color: AuthScreenColors.textMutedOf(context),
    );
    const link = TextStyle(
      color: AuthScreenColors.orange,
      fontWeight: FontWeight.w700,
      decoration: TextDecoration.underline,
      decorationColor: AuthScreenColors.orange,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Text.rich(
        TextSpan(
          style: base,
          children: [
            TextSpan(text: l10n.legalConsentPrefix),
            TextSpan(
              text: l10n.profileTermsOfUse,
              style: link,
              recognizer: _terms,
            ),
            TextSpan(text: l10n.legalConsentAnd),
            TextSpan(
              text: l10n.profilePrivacyPolicy,
              style: link,
              recognizer: _privacy,
            ),
            TextSpan(text: l10n.legalConsentSuffix),
          ],
        ),
        textAlign: widget.textAlign,
      ),
    );
  }
}
