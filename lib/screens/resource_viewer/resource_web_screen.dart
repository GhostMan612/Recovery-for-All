// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/resources/resource_policy.dart';
import '../../core/resources/resource_request.dart';
import '../../widgets/app_primitives.dart';
import 'resource_toolbar.dart';

/// In-app reader for approved HTML recovery resources.
///
/// Scope honesty, stated plainly because it is easy to overclaim: a page here is
/// still an external website. Its server and any embedded third parties receive
/// the device's IP address and user agent. Keeping the browser closed does not
/// make the site private, and this screen does not claim to block trackers.
class ResourceWebScreen extends StatefulWidget {
  final ResourceRequest request;
  final ResourcePolicy? policy;
  final Future<void> Function(ResourceRequest request)? onOpenResource;
  final Future<void> Function(Uri uri)? onOpenExternal;

  /// Lets host tests run this screen without a platform WebView.
  final Widget Function(WebViewController controller)? webViewBuilder;
  final Future<WebViewController> Function(Uri uri)? controllerBuilder;

  const ResourceWebScreen({
    super.key,
    required this.request,
    this.policy,
    this.onOpenResource,
    this.onOpenExternal,
    this.webViewBuilder,
    this.controllerBuilder,
  });

  @override
  State<ResourceWebScreen> createState() => _ResourceWebScreenState();
}

class _ResourceWebScreenState extends State<ResourceWebScreen> {
  WebViewController? _controller;
  Uri? _currentUri;
  Uri? _pendingUri;
  double _progress = 0;
  String _host = '';
  bool _canGoBack = false;
  bool _canGoForward = false;
  bool _interactiveJs = false;
  bool _isOfflineError = false;
  int _loadGeneration = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _currentUri = widget.request.uri;
    _host = widget.request.uri.host;
    final activePolicy = widget.policy ?? ResourcePolicy.defaultPolicy;
    _interactiveJs = activePolicy.requiresInteractiveJs(widget.request.uri);
    unawaited(_load());
  }

  static bool _isSameDocumentUri(Uri a, Uri b) {
    final normA = a.path.replaceAll(RegExp(r'/+$'), '');
    final normB = b.path.replaceAll(RegExp(r'/+$'), '');
    return a.scheme.toLowerCase() == b.scheme.toLowerCase() &&
        a.host.toLowerCase() == b.host.toLowerCase() &&
        normA == normB;
  }

  static bool _looksOffline(String description) {
    final lower = description.toLowerCase();
    return lower.contains('err_internet_disconnected') ||
        lower.contains('err_name_not_resolved') ||
        lower.contains('err_network_changed') ||
        lower.contains('err_address_unreachable') ||
        lower.contains('socketexception') ||
        lower.contains('failed host lookup');
  }

  Future<void> _load({bool preserveCurrentUri = false}) async {
    final generation = ++_loadGeneration;
    final targetUri =
        preserveCurrentUri ? (_currentUri ?? widget.request.uri) : widget.request.uri;
    setState(() {
      _controller = null;
      _currentUri = targetUri;
      _pendingUri = targetUri;
      _host = targetUri.host;
      _error = null;
      _isOfflineError = false;
      _progress = 0;
    });

    try {
      final controller = widget.controllerBuilder == null
          ? WebViewController()
          : await widget.controllerBuilder!(targetUri);
      if (!mounted || generation != _loadGeneration) return;

      // Scripts remain disabled by default unless the approved host is on the
      // interactive locator allowlist or the user explicitly toggles scripts
      // for the active session.
      await controller.setJavaScriptMode(
        _interactiveJs
            ? JavaScriptMode.unrestricted
            : JavaScriptMode.disabled,
      );
      await controller.setNavigationDelegate(
        NavigationDelegate(
          onProgress: (value) {
            if (mounted && generation == _loadGeneration) {
              setState(() => _progress = value / 100);
            }
          },
          onPageStarted: (url) {
            if (!mounted || generation != _loadGeneration) return;
            final uri = Uri.tryParse(url);
            setState(() {
              _progress = 0;
              _error = null;
              _isOfflineError = false;
              _pendingUri = uri ?? _pendingUri;
              _currentUri = uri ?? _currentUri;
              _host = uri?.host ?? _host;
            });
          },
          onPageFinished: (url) async {
            if (!mounted || generation != _loadGeneration) return;
            final uri = Uri.tryParse(url);
            setState(() {
              _progress = 0;
              _pendingUri = null;
              _currentUri = uri ?? _currentUri;
              _host = uri?.host ?? _host;
            });
            await _refreshNavState();
          },
          onWebResourceError: (error) {
            // Subresource errors are noisy and often benign; only a main-frame
            // failure is worth telling the user about. The flag is nullable on
            // this platform type, and absent means "unknown", so treat it as a
            // main-frame failure rather than silently swallowing it.
            if (!mounted ||
                generation != _loadGeneration ||
                error.isForMainFrame == false) {
              return;
            }
            final description = error.description;
            final offline = _looksOffline(description);
            setState(() {
              _isOfflineError = offline;
              _error = offline
                  ? 'You appear to be offline. Connect to load this resource or open it later.'
                  : (description.trim().isEmpty
                      ? 'This page could not be loaded.'
                      : description);
            });
          },
          onHttpError: (error) {
            // Only replace the page when the main document URL returns >= 400.
            // Subresource 404/403s (e.g. missing favicon or font on Android's
            // WebView wrapper) must never brick an otherwise healthy page.
            if (!mounted || generation != _loadGeneration) return;
            final failingUri = error.request?.uri;
            final activeTarget = _pendingUri ?? _currentUri;
            if (failingUri != null &&
                activeTarget != null &&
                !_isSameDocumentUri(failingUri, activeTarget)) {
              return;
            }
            final status = error.response?.statusCode;
            if (status != null && status >= 400) {
              setState(() {
                _isOfflineError = false;
                _error = 'The site returned an error (HTTP $status).';
              });
            }
          },
          onNavigationRequest: _decide,
        ),
      );
      await controller.loadRequest(targetUri);
      if (!mounted || generation != _loadGeneration) {
        return;
      }
      setState(() {
        _controller = controller;
        _host = targetUri.host;
      });
      await _refreshNavState();
    } catch (error) {
      debugPrint('Resource WebView startup failed: $error');
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _isOfflineError = false;
        _error = 'This page could not be loaded. Check your connection.';
      });
    }
  }

  Future<void> _toggleInteractiveJs() async {
    final next = !_interactiveJs;
    setState(() => _interactiveJs = next);
    await _load(preserveCurrentUri: true);
  }

  /// Re-routes every navigation, including in-page link clicks, through policy.
  NavigationDecision _decide(NavigationRequest navigation) {
    final parsed = Uri.tryParse(navigation.url);
    if (parsed == null) {
      _reportBlocked();
      return NavigationDecision.prevent;
    }
    // Subframe requests are page-internal (ads, images, trackers). They are not
    // a user navigation and must not be blocked by route policy.
    if (!navigation.isMainFrame) return NavigationDecision.navigate;

    final activePolicy = widget.policy ?? ResourcePolicy.defaultPolicy;
    final decision = activePolicy.classify(
      ResourceRequest(uri: parsed, title: 'Document', sourceId: 'web-nav'),
      currentUri: _currentUri,
    );
    switch (decision.route) {
      case ResourceRoute.web:
        return NavigationDecision.navigate;
      case ResourceRoute.pdf:
        // Android WebView does not reliably render PDFs, so hand a PDF to the
        // native reader rather than navigating into a blank frame.
        _openPdf(parsed);
        return NavigationDecision.prevent;
      case ResourceRoute.blocked:
        _reportBlocked();
        return NavigationDecision.prevent;
      case ResourceRoute.requiresExternalApproval:
        _reportBlocked(externalUri: parsed);
        return NavigationDecision.prevent;
      case ResourceRoute.system:
        _reportBlocked(systemUri: parsed);
        return NavigationDecision.prevent;
    }
  }

  void _openPdf(Uri uri) {
    final handler = widget.onOpenResource;
    if (!mounted) return;
    if (handler == null) {
      _reportBlocked(externalUri: uri);
      return;
    }
    unawaited(_openPdfRoute(handler, uri));
  }

  Future<void> _openPdfRoute(
    Future<void> Function(ResourceRequest request) handler,
    Uri uri,
  ) async {
    try {
      await handler(ResourceRequest(
        uri: uri,
        title: 'Document',
        sourceId: 'web-pdf-link',
        kind: ResourceKind.pdf,
      ));
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'This PDF could not be opened.');
      }
    }
  }

  void _reportBlocked({Uri? externalUri, Uri? systemUri}) {
    if (!mounted) return;
    final externalHandler = widget.onOpenExternal;
    final resourceHandler = widget.onOpenResource;
    final action = externalUri != null && externalHandler != null
        ? SnackBarAction(
            label: 'Review',
            onPressed: () => unawaited(externalHandler(externalUri)),
          )
        : systemUri != null && resourceHandler != null
            ? SnackBarAction(
                label: 'Continue',
                onPressed: () => unawaited(resourceHandler(ResourceRequest(
                  uri: systemUri,
                  title: 'Device link',
                  sourceId: 'web-system-link',
                ))),
              )
            : null;
    final message = externalUri != null
        ? 'This link goes to ${externalUri.host}, outside the approved in-app sources.'
        : systemUri != null
            ? 'This link needs your phone or mail app.'
            : 'That link was not opened.';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), action: action),
    );
  }

  Future<void> _refreshNavState() async {
    final controller = _controller;
    if (controller == null || !mounted) return;
    try {
      final back = await controller.canGoBack();
      final forward = await controller.canGoForward();
      if (!mounted) return;
      setState(() {
        _canGoBack = back;
        _canGoForward = forward;
      });
    } catch (_) {
      // A controller torn down mid-navigation needs no nav-state update.
    }
  }

  /// Web history first, route pop second, so back inside a page does not
  /// discard the recovery screen underneath.
  Future<void> _handleBack() async {
    final controller = _controller;
    try {
      if (controller != null && await controller.canGoBack()) {
        await controller.goBack();
        if (mounted) await _refreshNavState();
        return;
      }
    } catch (_) {
      // If the native history controller is unavailable, back closes the
      // reader rather than trapping the user on a non-responsive page.
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _reload() async {
    try {
      await _controller?.reload();
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'This page could not be reloaded.');
      }
    }
  }

  Future<void> _navigateHistory({required bool forward}) async {
    try {
      if (forward) {
        await _controller?.goForward();
      } else {
        await _controller?.goBack();
      }
      await _refreshNavState();
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Page navigation is temporarily unavailable.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_canGoBack,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBack();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.request.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          leading: IconButton(
            tooltip: 'Back',
            onPressed: _handleBack,
            icon: const Icon(Icons.arrow_back),
          ),
          actions: [
            IconButton(
              tooltip: 'Reload',
                onPressed: _controller == null ? null : _reload,
              icon: const Icon(Icons.refresh),
            ),
            IconButton(
              tooltip: 'Close',
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(ResourceViewerToolbar.height),
            child: ResourceViewerToolbar(
              host: _host.isEmpty ? widget.request.uri.host : _host,
              interactiveJs: _interactiveJs,
              onToggleJs: _toggleInteractiveJs,
              onOpenExternal: widget.onOpenExternal == null
                  ? null
                  : () => widget.onOpenExternal!(
                        _currentUri ?? widget.request.uri,
                      ),
            ),
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (_progress > 0 && _progress < 1)
                LinearProgressIndicator(
                  value: _progress,
                  semanticsLabel: 'Page loading progress',
                ),
              Expanded(
                child: _error != null
                    ? SingleChildScrollView(
                        child: Column(
                          children: [
                            if (_isOfflineError)
                              AppOfflineState(
                                message: _error!,
                                onRetry: () => _load(preserveCurrentUri: true),
                              )
                            else
                              AppErrorState(
                                title: 'Page unavailable',
                                message: _error!,
                                onRetry: () => _load(preserveCurrentUri: true),
                              ),
                            if (widget.onOpenExternal != null)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 24),
                                child: OutlinedButton.icon(
                                  onPressed: () => widget.onOpenExternal!(
                                    _currentUri ?? widget.request.uri,
                                  ),
                                  icon: const Icon(Icons.open_in_new),
                                  label: const Text('Open in browser'),
                                ),
                              ),
                          ],
                        ),
                      )
                    : (_controller == null
                        ? const SingleChildScrollView(
                            child: AppLoadingState(message: 'Opening page…'),
                          )
                        : widget.webViewBuilder?.call(_controller!) ??
                            WebViewWidget(controller: _controller!)),
              ),
              _NavBar(
                canGoBack: _canGoBack,
                canGoForward: _canGoForward,
                onBack: () => _navigateHistory(forward: false),
                onForward: () => _navigateHistory(forward: true),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavBar extends StatelessWidget {
  final bool canGoBack;
  final bool canGoForward;
  final VoidCallback onBack;
  final VoidCallback onForward;

  const _NavBar({
    required this.canGoBack,
    required this.canGoForward,
    required this.onBack,
    required this.onForward,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            IconButton(
              tooltip: 'Back',
              onPressed: canGoBack ? onBack : null,
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton(
              tooltip: 'Forward',
              onPressed: canGoForward ? onForward : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ),
    );
  }
}