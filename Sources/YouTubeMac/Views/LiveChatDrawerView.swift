import AppKit
import SwiftUI
import WebKit
import YouTubeMacCore

/// Standalone macOS 26/27 Liquid Glass Companion Live Chat Pop-Out Drawer (`⌘⌥U`).
/// Hosts a strictly isolated, zero-script-injection `WKWebView` bound to the window's active
/// `StreamingProfile` `WKWebsiteDataStore` and enforces `LiveChatURLBuilder.isAllowedChatNavigationURL`.
struct LiveChatDrawerView: View {
    @Bindable var controller: AppController
    let isFrozen: Bool

    @Environment(\.colorScheme) private var colorScheme
    @State private var reloadToken: Int = 0

    private var isResolvedDark: Bool {
        switch controller.settings.appearance {
        case .dark: return true
        case .light: return false
        case .system: return colorScheme == .dark
        }
    }

    private var activeTarget: LiveChatTarget? {
        controller.activeLiveChatTarget
    }

    private var activeChatURL: URL? {
        guard let url = controller.currentLiveChatURL(darkMode: isResolvedDark),
              LiveChatURLBuilder.isAllowedChatNavigationURL(url) else {
            return nil
        }
        return url
    }

    var body: some View {
        let cardShape = RoundedRectangle(
            cornerRadius: LivePulseLayout.drawerCardCornerRadius,
            style: .continuous
        )

        VStack(spacing: 0) {
            drawerHeader
            Divider().opacity(0.35)

            if let chatURL = activeChatURL {
                LiveChatPopoutWebView(
                    url: chatURL,
                    websiteDataStore: controller.activeWebsiteDataStore,
                    isResolvedDark: isResolvedDark,
                    reloadToken: reloadToken
                )
                .id("\(controller.activeProfileID.uuidString)|\(chatURL.absoluteString)")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .opacity(isFrozen ? 0.7 : 1.0)
                .allowsHitTesting(!isFrozen)
            } else {
                emptyStateView
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(
            VisualEffectBackground(material: .underWindowBackground, blendingMode: .behindWindow)
                .clipShape(cardShape)
        )
        .clipShape(cardShape)
        .appleGlass(in: cardShape)
        .shadow(color: .black.opacity(isResolvedDark ? 0.28 : 0.08), radius: 10, y: 2)
        .padding(.top, LivePulseLayout.drawerCardTopInset)
        .padding(.bottom, LivePulseLayout.drawerCardBottomInset)
        .padding(.leading, LivePulseLayout.drawerCardLeadingInset)
        .padding(.trailing, LivePulseLayout.drawerCardTrailingInset)
    }

    // MARK: - Compact Liquid Glass Drawer Header (topHeaderBar owns window drag)

    @ViewBuilder
    private var drawerHeader: some View {
        HStack(spacing: AppSpacing.sm) {
            if let target = activeTarget {
                HStack(spacing: AppSpacing.xs) {
                    Image(systemName: target.platform.symbolName)
                        .font(AppIconFont.xs(weight: .semibold))
                        .foregroundStyle(AppleTheme.accentText)
                    Text(target.platform == .youtube ? "YouTube" : "Twitch")
                        .font(AppFont.micro(weight: .bold))
                        .foregroundStyle(AppleTheme.accentText)
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(AppleTheme.accentText.opacity(0.14), in: Capsule(style: .continuous))
                .fixedSize()

                Text(target.title.isEmpty ? target.platform.displayName : target.title)
                    .font(AppFont.caption(weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            } else {
                HStack(spacing: AppSpacing.xs) {
                    Image(systemName: "bubble.left.and.bubble.right.fill")
                        .font(AppIconFont.xs(weight: .semibold))
                        .foregroundStyle(AppleTheme.accentText)
                    Text("Live Chat")
                        .font(AppFont.caption(weight: .semibold))
                        .foregroundStyle(.primary)
                }
            }

            Spacer(minLength: AppSpacing.xs)

            HStack(spacing: 0) {
                if activeChatURL != nil {
                    Button {
                        reloadToken &+= 1
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(AppIconFont.xs(weight: .semibold))
                            .foregroundStyle(AppleTheme.textSecondary)
                            .frame(width: 24, height: 24)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .disabled(isFrozen)
                    .help("Reload Live Chat")
                }

                Button {
                    controller.setLiveChatDrawerVisible(false)
                } label: {
                    Image(systemName: "xmark")
                        .font(AppIconFont.xs(weight: .bold))
                        .foregroundStyle(AppleTheme.textSecondary)
                        .frame(width: 24, height: 24)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .disabled(isFrozen)
                .help("Close Live Chat (⌘⌥U)")
            }
            .fixedSize()
        }
        .padding(.horizontal, AppSpacing.md)
        .frame(height: LivePulseLayout.drawerHeaderHeight)
    }

    @ViewBuilder
    private var emptyStateView: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: AppSpacing.md) {
                Image(systemName: "bubble.left.and.bubble.right")
                    .font(AppIconFont.hero(weight: .medium))
                    .foregroundStyle(AppleTheme.accentText)

                Text("No Active Live Chat")
                    .font(AppFont.callout(weight: .semibold))
                    .multilineTextAlignment(.center)

                Text("Open a YouTube live stream or Twitch channel in the focused tab to load its pop-out chat here using your active profile.")
                    .font(AppFont.caption)
                    .foregroundStyle(AppleTheme.textSecondary)
                    .multilineTextAlignment(.center)

                HStack(spacing: AppSpacing.xs) {
                    Image(systemName: controller.activeProfile.symbolName)
                        .font(AppIconFont.xs(weight: .semibold))
                        .foregroundStyle(AppleTheme.color(hex: controller.activeProfile.accent.hexColor))
                    Text("Profile: \(controller.activeProfile.name)")
                        .font(AppFont.caption(weight: .medium))
                        .foregroundStyle(AppleTheme.textSecondary)
                }
                .padding(.horizontal, AppSpacing.md)
                .padding(.vertical, AppSpacing.xs)
                .background(Color.primary.opacity(0.05), in: Capsule(style: .continuous))
            }
            .frame(maxWidth: .infinity)
            .padding(AppSpacing.xl)
            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous))
            .padding(10)
        }
    }
}

/// Strictly isolated `WKWebView` for the standalone Companion Live Chat Drawer (`⌘⌥U`).
/// Injects zero user scripts, creates zero DOM observers or WebAudio contexts, and locks navigation to pop-out chat URLs.
private struct LiveChatPopoutWebView: NSViewRepresentable {
    let url: URL
    let websiteDataStore: WKWebsiteDataStore
    let isResolvedDark: Bool
    let reloadToken: Int

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = websiteDataStore
        config.applicationNameForUserAgent = BrowserTab.safariUserAgentSuffix
        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        config.defaultWebpagePreferences.allowsContentJavaScript = true

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.allowsBackForwardNavigationGestures = false
        webView.setValue(false, forKey: "drawsBackground")
        webView.navigationDelegate = context.coordinator
        applyUnderPageColor(to: webView, isDark: isResolvedDark)

        context.coordinator.lastReloadToken = reloadToken
        if LiveChatURLBuilder.isAllowedChatNavigationURL(url) {
            context.coordinator.loadedURL = url
            webView.load(URLRequest(url: url))
        }
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        applyUnderPageColor(to: webView, isDark: isResolvedDark)
        guard LiveChatURLBuilder.isAllowedChatNavigationURL(url) else { return }

        if context.coordinator.lastReloadToken != reloadToken {
            context.coordinator.lastReloadToken = reloadToken
            context.coordinator.loadedURL = url
            webView.load(URLRequest(url: url))
        } else if context.coordinator.loadedURL != url {
            context.coordinator.loadedURL = url
            webView.load(URLRequest(url: url))
        }
    }

    static func dismantleNSView(_ webView: WKWebView, coordinator: Coordinator) {
        webView.navigationDelegate = nil
        webView.stopLoading()
        webView.loadHTMLString("", baseURL: nil)
        coordinator.loadedURL = nil
    }

    private func applyUnderPageColor(to webView: WKWebView, isDark: Bool) {
        webView.underPageBackgroundColor = isDark
            ? NSColor(calibratedRed: 0.059, green: 0.059, blue: 0.059, alpha: 1.0)
            : .white
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate {
        var loadedURL: URL?
        var lastReloadToken: Int = 0

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void
        ) {
            guard let targetURL = navigationAction.request.url else {
                decisionHandler(.cancel)
                return
            }

            if navigationAction.targetFrame == nil {
                decisionHandler(.cancel)
                return
            }

            if navigationAction.targetFrame?.isMainFrame == true {
                if LiveChatURLBuilder.isAllowedChatNavigationURL(targetURL)
                    || targetURL.absoluteString == "about:blank" {
                    decisionHandler(.allow)
                } else {
                    decisionHandler(.cancel)
                }
                return
            }

            let scheme = targetURL.scheme?.lowercased() ?? ""
            if scheme == "https" || scheme == "about" {
                decisionHandler(.allow)
            } else {
                decisionHandler(.cancel)
            }
        }
    }
}
