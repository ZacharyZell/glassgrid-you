import AppKit
import SwiftUI
import YouTubeMacCore

/// Native macOS Liquid Glass Home hub displaying Streaming Apps, velocity-ranked Subscription Trends,
/// Continue Watching, and Timestamp Bookmarks over an opaque canvas that blocks underlying WebKit hit-testing.
struct NativeHomeScreenView: View {
    @Bindable var controller: AppController

    private let appColumns = [
        GridItem(.adaptive(minimum: 126, maximum: 168), spacing: AppSpacing.md, alignment: .top)
    ]

    private let videoGridColumns = [
        GridItem(.adaptive(minimum: 236, maximum: 320), spacing: AppSpacing.xl, alignment: .top)
    ]

    private var trendingItems: [SubscriptionFeedItem] {
        controller.trendingSubscriptionItems
    }

    private var continueItems: [ContinueWatchingItem] {
        controller.settings.continueWatching.filter {
            !controller.settings.contentFilterConfig.matches(title: $0.title, channel: $0.channel)
        }
    }

    private var filteredBookmarks: [VideoBookmark] {
        controller.settings.videoBookmarks.filter {
            !controller.settings.contentFilterConfig.matches(title: $0.title, channel: $0.channel)
        }
    }

    private var filteredCuratedShowcase: [SuggestedVideoItem] {
        let catalog = SuggestedVideoItem.curatedCatalog.filter {
            !controller.settings.contentFilterConfig.matches(title: $0.title, channel: $0.channel)
        }
        if controller.selectedHomeTopic == .all {
            return catalog
        }
        return catalog.filter { $0.topic == controller.selectedHomeTopic }
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: AppSpacing.xxxl) {
                topActionStrip
                streamingAppsSection
                trendingSubscriptionsSection
                continueWatchingSection
                bookmarksSection
            }
            .padding(.horizontal, AppSpacing.xxl)
            .padding(.vertical, AppSpacing.xl)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppleTheme.canvasColor, ignoresSafeAreaEdges: [])
        .contentShape(Rectangle())
    }

    // MARK: - Top Action Strip

    @ViewBuilder
    private var topActionStrip: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            HStack(alignment: .center, spacing: AppSpacing.md) {
                HStack(spacing: AppSpacing.md) {
                    Text("Home")
                        .font(AppFont.largeTitle(weight: .bold))
                        .tracking(AppFont.tracking(for: 22))
                        .foregroundStyle(AppleTheme.textPrimary)

                    if StreamingProfileCatalog.shouldShowProfileSwitcher(profiles: controller.settings.streamingProfiles) {
                        activeProfileBadge
                    }
                }

                Spacer(minLength: AppSpacing.md)

                LiquidGlassGroup(spacing: AppSpacing.sm) {
                    HStack(spacing: AppSpacing.sm) {
                        LiquidGlassFilterPill(
                            title: "Browse YouTube Web",
                            systemImage: "globe"
                        ) {
                            controller.bypassNativeHomeForSelectedTab()
                        }
                        .help("Temporarily show YouTube's standard web Home feed in this tab")

                        LiquidGlassFilterPill(
                            title: "Location & Home",
                            systemImage: "slider.horizontal.3"
                        ) {
                            controller.coordinator?.openSettings(tab: .general)
                        }
                        .help("Configure Native Home Screen & Live TV Location Services")

                        Button {
                            Task { @MainActor in
                                await controller.refreshHomeTrendingIfNeeded(force: true)
                            }
                        } label: {
                            HStack(spacing: AppSpacing.xs) {
                                Image(systemName: controller.isRefreshingHomeTrending ? "arrow.trianglehead.2.clockwise" : "arrow.clockwise")
                                    .font(AppIconFont.sm(weight: .semibold))
                                Text(controller.isRefreshingHomeTrending ? "Refreshing…" : "Refresh")
                                    .font(AppFont.callout(weight: .medium))
                            }
                            .foregroundStyle(AppleTheme.accentText)
                            .padding(.horizontal, AppSpacing.lg)
                            .frame(height: 28)
                            .appleGlass(
                                in: Capsule(style: .continuous),
                                tint: AppleTheme.accentText.opacity(0.10),
                                interactive: true
                            )
                            .contentShape(Capsule(style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .disabled(controller.isRefreshingHomeTrending)
                        .help("Refresh trending subscription feeds")
                    }
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                LiquidGlassGroup(spacing: AppSpacing.sm) {
                    HStack(spacing: AppSpacing.sm) {
                        LiquidGlassFilterPill(title: "Subscriptions", systemImage: "rectangle.stack.badge.play") {
                            controller.navigateSelectedTab(to: .subscriptions)
                        }
                        LiquidGlassFilterPill(title: "Watch Later", systemImage: "clock") {
                            controller.navigateSelectedTab(to: .watchLater)
                        }
                        LiquidGlassFilterPill(title: "History", systemImage: "clock.arrow.circlepath") {
                            controller.navigateSelectedTab(to: .history)
                        }
                        LiquidGlassFilterPill(title: "Sign In", systemImage: "person.crop.circle.badge.plus") {
                            controller.openSignIn()
                        }
                    }
                    .padding(.vertical, AppSpacing.xxs)
                }
            }
        }
        .padding(AppSpacing.xl)
        .appleGlass(in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
    }

    @ViewBuilder
    private var activeProfileBadge: some View {
        let profile = controller.activeProfile
        let accent = AppleTheme.color(hex: profile.accent.hexColor)

        HStack(spacing: AppSpacing.xs) {
            Circle()
                .fill(accent)
                .frame(width: 7, height: 7)
            Image(systemName: profile.symbolName)
                .font(AppIconFont.xs(weight: .semibold))
                .foregroundStyle(accent)
            Text(profile.name)
                .font(AppFont.caption(weight: .semibold))
                .foregroundStyle(AppleTheme.textPrimary)
                .lineLimit(1)
        }
        .padding(.horizontal, AppSpacing.md)
        .frame(height: 24)
        .background(accent.opacity(0.12), in: Capsule(style: .continuous))
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(accent.opacity(0.24), lineWidth: 0.75)
        )
    }

    // MARK: - Section 1: Your Streaming Apps

    @ViewBuilder
    private var streamingAppsSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.lg) {
            HStack(spacing: AppSpacing.sm) {
                Label("Your Streaming Apps", systemImage: "tv.fill")
                    .font(AppFont.subhead(weight: .semibold))
                    .foregroundStyle(AppleTheme.textPrimary)

                Spacer()

                Button {
                    controller.openStreamingServicesSetup(step: 1)
                } label: {
                    Text("Manage Apps")
                        .font(AppFont.callout(weight: .medium))
                        .foregroundStyle(AppleTheme.accentText)
                        .padding(.horizontal, AppSpacing.md)
                        .minHitTarget(24, shape: Capsule(style: .continuous))
                }
                .buttonStyle(.plain)
            }

            LiquidGlassGroup(spacing: AppSpacing.md) {
                LazyVGrid(columns: appColumns, spacing: AppSpacing.md) {
                    ForEach(controller.settings.enabledStreamingServices) { service in
                        StreamingAppLauncherTile(
                            service: service,
                            isSignedIn: controller.settings.isServiceSignedIn(service.id),
                            canAddToMultiview: !controller.anyTabInFullscreen && (!controller.isMultiviewActive || controller.canAddMultiviewTile),
                            onOpen: {
                                controller.openStreamingService(service)
                            },
                            onOpenNewTab: {
                                controller.openStreamingService(service, inNewTab: true)
                            },
                            onAddToMultiview: {
                                controller.addTileToMultiview(url: service.homeURL, routingMode: service.routingMode)
                            },
                            onSignIn: {
                                controller.openStreamingServicesSetup(step: 2, focusServiceID: service.id)
                            }
                        )
                    }

                    ManageStreamingAppsTile {
                        controller.openStreamingServicesSetup(step: 1)
                    }
                }
            }
        }
    }

    // MARK: - Section 2: Trending From Your Subscriptions

    @ViewBuilder
    private var trendingSubscriptionsSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.lg) {
            HStack(spacing: AppSpacing.sm) {
                Label("Trending From Your Subscriptions", systemImage: "flame.fill")
                    .font(AppFont.subhead(weight: .semibold))
                    .foregroundStyle(AppleTheme.textPrimary)

                Spacer()

                Button {
                    controller.toggleChannelInboxHideWatched()
                } label: {
                    let hiding = controller.settings.channelInboxHideWatched
                    HStack(spacing: AppSpacing.xs) {
                        Image(systemName: hiding ? "eye.slash.fill" : "eye")
                            .font(AppIconFont.xs(weight: .semibold))
                        Text("Hide Watched")
                            .font(AppFont.caption(weight: hiding ? .semibold : .medium))
                    }
                    .foregroundStyle(hiding ? AppleTheme.accentText : AppleTheme.textSecondary)
                    .padding(.horizontal, AppSpacing.md)
                    .minHitTarget(24, shape: Capsule(style: .continuous))
                    .background(
                        Capsule(style: .continuous)
                            .fill(hiding ? AppleTheme.accentText.opacity(0.14) : Color.primary.opacity(0.06))
                    )
                }
                .buttonStyle(.plain)
                .help("Hide videos you have already watched")

                Button {
                    Task { @MainActor in
                        await controller.refreshHomeTrendingIfNeeded(force: true)
                    }
                } label: {
                    Text(controller.isRefreshingHomeTrending ? "Refreshing…" : "Refresh")
                        .font(AppFont.callout(weight: .medium))
                        .foregroundStyle(AppleTheme.accentText)
                        .padding(.horizontal, AppSpacing.md)
                        .minHitTarget(24, shape: Capsule(style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(controller.isRefreshingHomeTrending)
            }

            if !trendingItems.isEmpty {
                LazyVGrid(columns: videoGridColumns, spacing: AppSpacing.xl) {
                    ForEach(trendingItems) { item in
                        let isWatched = controller.settings.watchedInboxVideoIDSet.contains(item.videoID)
                        TrendingSubscriptionCardView(
                            item: item,
                            displayTitle: resolvedTitle(for: item),
                            thumbnailURL: controller.effectiveThumbnailURL(for: item.watchURL, fallback: item.thumbnailURL),
                            fallbackThumbnailURL: item.thumbnailURL,
                            deArrowTaskID: "\(item.videoID)-\(controller.settings.deArrowEnabled)-\(controller.settings.deArrowThumbnailsEnabled)",
                            isWatched: isWatched,
                            canAddToMultiview: !controller.anyTabInFullscreen && (!controller.isMultiviewActive || controller.canAddMultiviewTile),
                            onLoadDeArrowBranding: {
                                controller.ensureDeArrowBrandingLoaded(forVideoID: item.videoID)
                            },
                            onPlay: {
                                if let url = item.watchURL {
                                    controller.markInboxVideoWatched(item.videoID, watched: true)
                                    controller.navigateSelectedTab(to: url)
                                }
                            },
                            onOpenNewTab: {
                                if let url = item.watchURL {
                                    controller.createTab(url: url, select: true)
                                }
                            },
                            onOpenInMultiview: {
                                if let url = item.watchURL {
                                    controller.addTileToMultiview(url: url)
                                }
                            },
                            onOpenChannel: {
                                if let channelURL = URL(string: item.channelURLString) {
                                    controller.navigateSelectedTab(to: channelURL)
                                }
                            },
                            onCopyLink: {
                                if let url = item.watchURL {
                                    copyToPasteboard(url.absoluteString)
                                    controller.showHUD(icon: "link", message: "Link Copied")
                                }
                            },
                            onToggleWatched: {
                                controller.markInboxVideoWatched(item.videoID, watched: !isWatched)
                            }
                        )
                    }
                }
            } else {
                coldStartTrendingBanner
                curatedShowcaseFallback
            }
        }
    }

    @ViewBuilder
    private var coldStartTrendingBanner: some View {
        HStack(alignment: .center, spacing: AppSpacing.lg) {
            ZStack {
                Circle()
                    .fill(AppleTheme.accentText.opacity(0.14))
                    .frame(width: 40, height: 40)
                Image(systemName: "rectangle.stack.badge.play.fill")
                    .font(AppIconFont.lg(weight: .semibold))
                    .foregroundStyle(AppleTheme.accentText)
            }

            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text("Sync Your Subscriptions for Trending Picks")
                    .font(AppFont.body(weight: .semibold))
                    .foregroundStyle(AppleTheme.textPrimary)
                Text("Open YouTube Subscriptions once while signed in, or press ⌘D on any channel to Pin Channels for cookieless RSS trends.")
                    .font(AppFont.caption)
                    .foregroundStyle(AppleTheme.textSecondary)
            }

            Spacer(minLength: AppSpacing.md)

            Button {
                controller.navigateSelectedTab(to: .subscriptions)
                Task { @MainActor in
                    await controller.refreshHomeTrendingIfNeeded(force: true)
                }
            } label: {
                HStack(spacing: AppSpacing.xs) {
                    Image(systemName: "arrow.trianglehead.2.clockwise")
                        .font(AppIconFont.sm(weight: .semibold))
                    Text("Sync Subscriptions")
                        .font(AppFont.callout(weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, AppSpacing.lg)
                .minHitTarget(30, shape: Capsule(style: .continuous))
                .background(AppleTheme.accentFill, in: Capsule(style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(AppSpacing.lg)
        .appleGlass(in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
    }

    @ViewBuilder
    private var curatedShowcaseFallback: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            HStack(spacing: AppSpacing.md) {
                Label("Curated 4K HDR Showcase", systemImage: "4k.tv")
                    .font(AppFont.subhead(weight: .semibold))
                    .foregroundStyle(AppleTheme.textPrimary)

                Spacer()

                ScrollView(.horizontal, showsIndicators: false) {
                    LiquidGlassGroup(spacing: AppSpacing.sm) {
                        HStack(spacing: AppSpacing.sm) {
                            ForEach(SuggestedTopic.allCases) { topic in
                                LiquidGlassFilterPill(
                                    title: topic.title,
                                    systemImage: topic.systemImage,
                                    isSelected: controller.selectedHomeTopic == topic
                                ) {
                                    withAnimation(.easeInOut(duration: 0.16)) {
                                        controller.selectedHomeTopic = topic
                                    }
                                }
                            }
                        }
                        .padding(.vertical, AppSpacing.xxs)
                    }
                }
            }

            LazyVGrid(columns: videoGridColumns, spacing: AppSpacing.xl) {
                ForEach(filteredCuratedShowcase) { video in
                    SuggestedVideoCardView(
                        video: video,
                        thumbnailURL: controller.effectiveThumbnailURL(for: video.watchURL, fallback: video.thumbnailURL),
                        fallbackThumbnailURL: video.thumbnailURL,
                        deArrowTaskID: "\(video.videoID)-\(controller.settings.deArrowEnabled)-\(controller.settings.deArrowThumbnailsEnabled)",
                        onLoadDeArrowBranding: {
                            controller.ensureDeArrowBrandingLoaded(forVideoID: video.videoID)
                        },
                        onPlay: {
                            if let url = video.watchURL {
                                controller.navigateSelectedTab(to: url)
                            }
                        },
                        onOpenNewTab: {
                            if let url = video.watchURL {
                                controller.createTab(url: url, select: true)
                            }
                        },
                        onOpenInMultiview: {
                            if let url = video.watchURL {
                                controller.addTileToMultiview(url: url)
                            }
                        },
                        onCopyLink: {
                            if let url = video.watchURL {
                                copyToPasteboard(url.absoluteString)
                                controller.showHUD(icon: "link", message: "Link Copied")
                            }
                        }
                    )
                }
            }
        }
    }

    // MARK: - Section 3: Continue Watching & Timestamp Bookmarks

    @ViewBuilder
    private var continueWatchingSection: some View {
        if !continueItems.isEmpty {
            VStack(alignment: .leading, spacing: AppSpacing.lg) {
                HStack {
                    Label("Continue Watching", systemImage: "play.circle.fill")
                        .font(AppFont.subhead(weight: .semibold))
                        .foregroundStyle(AppleTheme.textPrimary)

                    Spacer()

                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            controller.clearContinueWatching()
                        }
                    } label: {
                        Text("Clear")
                            .font(AppFont.callout(weight: .medium))
                            .foregroundStyle(AppleTheme.textSecondary)
                            .padding(.horizontal, AppSpacing.md)
                            .minHitTarget(24, shape: Capsule(style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: AppSpacing.lg) {
                        ForEach(continueItems) { item in
                            ContinueWatchingCardView(
                                item: item,
                                thumbnailURL: controller.effectiveThumbnailURL(for: item.resumeURL, fallback: item.thumbnailURL),
                                fallbackThumbnailURL: item.thumbnailURL,
                                deArrowTaskID: "\(item.videoID)-\(controller.settings.deArrowEnabled)-\(controller.settings.deArrowThumbnailsEnabled)",
                                onLoadDeArrowBranding: {
                                    controller.ensureDeArrowBrandingLoaded(forVideoID: item.videoID)
                                },
                                onResume: {
                                    if let url = item.resumeURL {
                                        controller.navigateSelectedTab(to: url)
                                    }
                                },
                                onOpenNewTab: {
                                    if let url = item.resumeURL {
                                        controller.createTab(url: url, select: true)
                                    }
                                },
                                onOpenInMultiview: {
                                    if let url = item.resumeURL {
                                        controller.addTileToMultiview(url: url)
                                    }
                                },
                                onCopyLink: {
                                    if let url = item.resumeURL {
                                        copyToPasteboard(url.absoluteString)
                                        controller.showHUD(icon: "link", message: "Link Copied")
                                    }
                                },
                                onDismiss: {
                                    withAnimation(.easeInOut(duration: 0.18)) {
                                        controller.dismissContinueWatching(videoID: item.videoID)
                                    }
                                }
                            )
                        }
                    }
                    .padding(.vertical, AppSpacing.xxs)
                }
            }
        }
    }

    @ViewBuilder
    private var bookmarksSection: some View {
        if !filteredBookmarks.isEmpty {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                HStack {
                    Label("Timestamp Bookmarks", systemImage: "bookmark.fill")
                        .font(AppFont.subhead(weight: .semibold))
                        .foregroundStyle(AppleTheme.textPrimary)
                    Spacer()
                    Text("⌘⇧K")
                        .font(AppFont.caption(weight: .medium, tabular: true))
                        .foregroundStyle(AppleTheme.textSecondary)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: AppSpacing.lg) {
                        ForEach(filteredBookmarks) { bookmark in
                            Button {
                                controller.jumpToBookmark(bookmark)
                            } label: {
                                HStack(spacing: AppSpacing.md) {
                                    Text(bookmark.formattedTimestamp)
                                        .font(AppFont.micro(weight: .bold, tabular: true))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, AppSpacing.sm)
                                        .padding(.vertical, AppSpacing.xs)
                                        .background(AppleTheme.accentFill, in: Capsule(style: .continuous))

                                    VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                                        Text(bookmark.title)
                                            .font(AppFont.callout(weight: .medium))
                                            .foregroundStyle(AppleTheme.textPrimary)
                                            .lineLimit(1)
                                            .truncationMode(.tail)
                                        if !bookmark.note.isEmpty {
                                            Text(bookmark.note)
                                                .font(AppFont.caption)
                                                .foregroundStyle(AppleTheme.textSecondary)
                                                .lineLimit(1)
                                                .truncationMode(.tail)
                                        }
                                    }
                                }
                                .padding(.horizontal, AppSpacing.lg)
                                .padding(.vertical, AppSpacing.md)
                                .frame(maxWidth: 260, alignment: .leading)
                                .appleGlass(in: RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous), interactive: true)
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button("Jump to Timestamp") {
                                    controller.jumpToBookmark(bookmark)
                                }
                                Divider()
                                Button("Remove Bookmark", role: .destructive) {
                                    controller.removeVideoBookmark(id: bookmark.id)
                                }
                            }
                        }
                    }
                    .padding(.vertical, AppSpacing.xxs)
                }
            }
        }
    }

    // MARK: - Helpers

    private func resolvedTitle(for item: SubscriptionFeedItem) -> String {
        if controller.settings.deArrowEnabled,
           let clean = controller.deArrowTitlesByVideoID[item.videoID],
           !clean.isEmpty {
            return clean
        }
        return item.title
    }

    private func copyToPasteboard(_ string: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(string, forType: .string)
    }
}

// MARK: - Streaming App Launcher Tile

private struct StreamingAppLauncherTile: View {
    let service: StreamingService
    let isSignedIn: Bool
    let canAddToMultiview: Bool
    let onOpen: () -> Void
    let onOpenNewTab: () -> Void
    let onAddToMultiview: () -> Void
    let onSignIn: () -> Void

    @State private var isHovered = false
    @State private var isAddButtonHovered = false

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: AppSpacing.md) {
                    HStack(alignment: .top) {
                        StreamingServiceBadge(service: service, size: 36)
                        Spacer(minLength: AppSpacing.xs)
                    }

                    VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                        Text(service.name)
                            .font(AppFont.callout(weight: .semibold))
                            .foregroundStyle(AppleTheme.textPrimary)
                            .lineLimit(1)
                            .truncationMode(.tail)

                        if isSignedIn {
                            Text("Signed In")
                                .font(AppFont.micro(weight: .medium))
                                .foregroundStyle(AppleTheme.textSecondary)
                                .lineLimit(1)
                        } else {
                            Text(service.category.title)
                                .font(AppFont.micro(weight: .medium))
                                .foregroundStyle(AppleTheme.textMuted)
                                .lineLimit(1)
                        }
                    }
                }
                .padding(AppSpacing.lg)
                .frame(maxWidth: .infinity, alignment: .leading)
                .appleGlass(
                    in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous),
                    tint: isHovered ? Color.primary.opacity(0.05) : nil,
                    interactive: true
                )
                .overlay(
                    RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
                        .strokeBorder(Color.primary.opacity(isHovered ? 0.18 : 0.08), lineWidth: 0.75)
                )
                .contentShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
            }
            .buttonStyle(.plain)

            if isHovered && canAddToMultiview {
                Button(action: onAddToMultiview) {
                    Image(systemName: "plus")
                        .font(AppIconFont.xs(weight: .bold))
                        .foregroundStyle(isAddButtonHovered ? AppleTheme.accentText : AppleTheme.textSecondary)
                        .frame(width: 24, height: 24)
                        .appleGlass(
                            in: Circle(),
                            tint: isAddButtonHovered ? AppleTheme.accentText.opacity(0.14) : nil,
                            interactive: true
                        )
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .padding(AppSpacing.sm)
                .onHover { isAddButtonHovered = $0 }
                .help("Add \(service.name) to Multiview")
                .transition(.opacity.combined(with: .scale(scale: 0.9)))
            } else if isSignedIn {
                Circle()
                    .fill(AppleTheme.positive)
                    .frame(width: 7, height: 7)
                    .padding(AppSpacing.md)
                    .allowsHitTesting(false)
                    .help("Signed In")
            }
        }
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.14)) {
                isHovered = hovering
            }
        }
        .contextMenu {
            Button("Open \(service.name)", action: onOpen)
            Button("Open in New Tab", action: onOpenNewTab)
            Button("Add to Multiview", action: onAddToMultiview)
                .disabled(!canAddToMultiview)
            Divider()
            Button("Sign In…", action: onSignIn)
        }
    }
}

private struct ManageStreamingAppsTile: View {
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                ZStack {
                    RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous)
                        .fill(Color.primary.opacity(0.08))
                        .frame(width: 36, height: 36)
                    Image(systemName: "plus")
                        .font(AppIconFont.lg(weight: .semibold))
                        .foregroundStyle(AppleTheme.accentText)
                }

                VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                    Text("Manage Apps")
                        .font(AppFont.callout(weight: .semibold))
                        .foregroundStyle(AppleTheme.textPrimary)
                        .lineLimit(1)
                    Text("Choose Services")
                        .font(AppFont.micro(weight: .medium))
                        .foregroundStyle(AppleTheme.textSecondary)
                }
            }
            .padding(AppSpacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .appleGlass(
                in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous),
                tint: isHovered ? Color.primary.opacity(0.05) : nil,
                interactive: true
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
                    .strokeBorder(Color.primary.opacity(isHovered ? 0.18 : 0.08), lineWidth: 0.75)
            )
            .contentShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help("Choose Streaming Services & Sign In")
    }
}

// MARK: - Trending Subscription Video Card

private struct TrendingSubscriptionCardView: View {
    let item: SubscriptionFeedItem
    let displayTitle: String
    let thumbnailURL: URL?
    let fallbackThumbnailURL: URL?
    let deArrowTaskID: String
    let isWatched: Bool
    let canAddToMultiview: Bool
    let onLoadDeArrowBranding: () -> Void
    let onPlay: () -> Void
    let onOpenNewTab: () -> Void
    let onOpenInMultiview: () -> Void
    let onOpenChannel: () -> Void
    let onCopyLink: () -> Void
    let onToggleWatched: () -> Void

    @State private var isHovered = false

    private var viewsBadge: String {
        item.formattedViewsBadge
    }

    private var ageBadge: String {
        item.formattedAgeBadge
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            ZStack(alignment: .bottomTrailing) {
                CachedThumbnailImage(
                    url: thumbnailURL,
                    fallbackURL: fallbackThumbnailURL,
                    placeholderIconSize: 24
                )
                .aspectRatio(16 / 9, contentMode: .fill)
                .clipped()
                .opacity(isWatched ? 0.68 : 1.0)

                if isHovered {
                    ZStack {
                        Color.black.opacity(0.18)
                        Image(systemName: "play.fill")
                            .font(AppIconFont.xl(weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .appleGlass(in: Circle(), tint: .black.opacity(0.36), interactive: true)
                            .environment(\.colorScheme, .dark)
                    }
                    .allowsHitTesting(false)
                    .transition(.opacity)
                }

                if ageBadge == "LIVE" {
                    Text("LIVE")
                        .font(AppFont.micro(weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, AppSpacing.sm)
                        .padding(.vertical, AppSpacing.xxs)
                        .background(AppleTheme.accentFill, in: RoundedRectangle(cornerRadius: AppRadius.xs, style: .continuous))
                        .padding(AppSpacing.md)
                        .allowsHitTesting(false)
                } else if !viewsBadge.isEmpty {
                    Text(viewsBadge)
                        .font(AppFont.micro(weight: .semibold, tabular: true))
                        .foregroundStyle(.white)
                        .padding(.horizontal, AppSpacing.sm)
                        .padding(.vertical, AppSpacing.xxs)
                        .background(.black.opacity(0.75), in: RoundedRectangle(cornerRadius: AppRadius.xs, style: .continuous))
                        .padding(AppSpacing.md)
                        .allowsHitTesting(false)
                }
            }
            .aspectRatio(16 / 9, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.xl, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.xl, style: .continuous)
                    .strokeBorder(Color.primary.opacity(isHovered ? 0.20 : 0.08), lineWidth: 0.75)
            )
            .overlay(alignment: .topTrailing) {
                if isHovered {
                    HStack(spacing: AppSpacing.xs) {
                        Button(action: onOpenNewTab) {
                            Image(systemName: "plus.rectangle.on.rectangle")
                                .font(AppIconFont.xs(weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 24, height: 24)
                                .appleGlass(in: Circle(), tint: .black.opacity(0.45), interactive: true)
                                .contentShape(Circle())
                                .environment(\.colorScheme, .dark)
                        }
                        .buttonStyle(.plain)
                        .help("Open in New Tab")

                        if canAddToMultiview {
                            Button(action: onOpenInMultiview) {
                                Image(systemName: "square.grid.2x2")
                                    .font(AppIconFont.xs(weight: .semibold))
                                    .foregroundStyle(.white)
                                    .frame(width: 24, height: 24)
                                    .appleGlass(in: Circle(), tint: .black.opacity(0.45), interactive: true)
                                    .contentShape(Circle())
                                    .environment(\.colorScheme, .dark)
                            }
                            .buttonStyle(.plain)
                            .help("Open in Multiview")
                        }
                    }
                    .padding(AppSpacing.sm)
                    .transition(.opacity.combined(with: .scale(scale: 0.92)))
                } else if isWatched {
                    Label("Watched", systemImage: "checkmark.circle.fill")
                        .font(AppFont.micro(weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, AppSpacing.sm)
                        .padding(.vertical, 3)
                        .background(.black.opacity(0.72), in: Capsule(style: .continuous))
                        .padding(AppSpacing.sm)
                        .allowsHitTesting(false)
                }
            }
            .shadow(color: .black.opacity(isHovered ? 0.16 : 0.05), radius: isHovered ? 12 : 4, y: isHovered ? 5 : 2)
            .scaleEffect(isHovered ? 1.015 : 1.0)

            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text(displayTitle)
                    .font(AppFont.body(weight: .semibold))
                    .foregroundStyle(AppleTheme.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                HStack(spacing: AppSpacing.xs) {
                    if !item.channelName.isEmpty {
                        Text(item.channelName)
                            .font(AppFont.caption)
                            .foregroundStyle(AppleTheme.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }

                    if !item.channelName.isEmpty && !ageBadge.isEmpty && ageBadge != "LIVE" {
                        Text("•")
                            .font(AppFont.micro)
                            .foregroundStyle(AppleTheme.textMuted)
                    }

                    if !ageBadge.isEmpty && ageBadge != "LIVE" {
                        Text(ageBadge)
                            .font(AppFont.caption(tabular: true))
                            .foregroundStyle(AppleTheme.textSecondary)
                            .lineLimit(1)
                    } else if ageBadge == "LIVE" && !viewsBadge.isEmpty {
                        if !item.channelName.isEmpty {
                            Text("•")
                                .font(AppFont.micro)
                                .foregroundStyle(AppleTheme.textMuted)
                        }
                        Text(viewsBadge)
                            .font(AppFont.caption(tabular: true))
                            .foregroundStyle(AppleTheme.textSecondary)
                            .lineLimit(1)
                    }
                }
            }
            .padding(.horizontal, AppSpacing.xxs)
        }
        .contentShape(RoundedRectangle(cornerRadius: AppRadius.xl, style: .continuous))
        .onTapGesture(perform: onPlay)
        .contextMenu {
            Button("Play Now", action: onPlay)
            Button("Open in New Tab", action: onOpenNewTab)
            Button("Open in Multiview", action: onOpenInMultiview)
                .disabled(!canAddToMultiview)
            if URL(string: item.channelURLString) != nil {
                Button("Open Channel", action: onOpenChannel)
            }
            Button("Copy Link", action: onCopyLink)
            Divider()
            Button(isWatched ? "Mark Unwatched" : "Mark Watched", action: onToggleWatched)
        }
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.16)) {
                isHovered = hovering
            }
        }
        .task(id: deArrowTaskID) {
            onLoadDeArrowBranding()
        }
    }
}
