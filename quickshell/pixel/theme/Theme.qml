pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // ── Scale & Paths ────────────────────────────────────────────────────────
    property real uiScale: 1.0
    property real glassIntensity: 0
    function dp(n) { return Math.round(n * uiScale); }

    readonly property string colorsFilePath: (Quickshell.env("HOME") || "/home/aran") + "/.config/quickshell/theme/colors.json"
    property bool isDark: false
    property bool wallpaperIsDark: false
    property bool glanceIsDark: false
    property bool hasWallpaperLuminance: false
    property bool hasGlanceLuminance: false
    property bool previewMode: false

    // ── Motion Tokens ────────────────────────────────────────────────────────
    readonly property int durationState: 180
    readonly property int durationDockTooltip: 120
    readonly property int durationWidgetSlide: 200
    readonly property int durationWidgetWheelCooldown: 300
    readonly property int durationPanel: 300
    readonly property int durationPanelExit: 180
    readonly property int durationSliderLabel: 1200
    readonly property int durationOsd: 1500
    readonly property int durationToast: 4000
    readonly property int easingEnter: Easing.OutCubic
    readonly property int easingExit: Easing.InCubic
    readonly property real panelEnterScale: 0.96

    // ── State Layer Alphas ───────────────────────────────────────────────────
    readonly property real alphaHover: 0.08
    readonly property real alphaPressed: 0.12
    readonly property real alphaFocus: 0.12
    readonly property real alphaDisabled: 0.38
    readonly property real alphaOutsideMonth: 0.40
    readonly property real alphaDivider: 0.12
    readonly property real alphaMuted: 0.78
    readonly property real alphaFull: 1.0
    readonly property real alphaOutlineBorder: 0.28

    // ── Spacing Scale (4, 8, 12, 16, 24 only) ────────────────────────────────
    readonly property int spaceXs: dp(4)
    readonly property int spaceSm: dp(8)
    readonly property int spaceMd: dp(12)
    readonly property int spaceLg: dp(16)
    readonly property int spaceXl: dp(24)

    // ── Radii ────────────────────────────────────────────────────────────────
    readonly property int radiusWindow: dp(32)
    readonly property int radiusCard: dp(24)
    readonly property int radiusTile: dp(32)
    readonly property int radiusTileActive: dp(20)
    readonly property int radiusSliderOuter: dp(14)
    readonly property int radiusSliderInner: dp(6)
    readonly property int radiusChip: dp(12)
    readonly property int radiusChipActive: dp(12)
    readonly property int radiusArt: dp(16)

    // ── Borders ──────────────────────────────────────────────────────────────
    readonly property int borderNone: 0
    readonly property int borderOutline: dp(1)
    readonly property int focusRingWidth: dp(2)

    // ── Typography ───────────────────────────────────────────────────────────
    readonly property string fontUi: "Inter"
    readonly property string fontIcon: "Material Symbols Rounded"

    readonly property int fontCaption: dp(11)
    readonly property int fontMediaArtist: dp(12)
    readonly property int fontLabel: dp(13)
    readonly property int fontBody: dp(14)
    readonly property int fontMediaTitle: dp(15)
    readonly property int fontTitle: dp(18)
    readonly property int fontDisplay: dp(28)

    readonly property int weightRegular: Font.Normal
    readonly property int weightMedium: Font.Medium

    // ── Component Sizing Tokens ──────────────────────────────────────────────
    readonly property int iconSm: dp(16)
    readonly property int iconMd: dp(20)
    readonly property int iconLg: dp(24)

    readonly property int pillMinHeight: dp(36)
    readonly property int tileHeight: dp(64)
    readonly property int tileBadgeSize: dp(42)
    readonly property int tileBadgeRadius: dp(14)
    readonly property int sliderHeight: dp(44)
    readonly property int sliderTrackHeight: dp(36)
    readonly property int sliderGap: dp(6)
    readonly property int chipHeight: dp(32)
    readonly property int sliderTrackInset: dp(12)
    readonly property int sliderHandleWidth: dp(4)
    readonly property int sliderHandleHeight: dp(44)
    readonly property int sliderHandleInset: dp(8)
    readonly property int sliderMinHandleWidth: sliderTrackInset + iconMd + spaceXs + sliderHandleInset + sliderHandleWidth
    readonly property real sliderActiveEpsilon: 0.001
    readonly property real sliderDefaultStep: 0.05
    readonly property real sliderIconContrastThreshold: 0.14
    readonly property real sliderLabelContrastThreshold: 0.84

    readonly property int galleryWidth: dp(900)
    readonly property int galleryHeight: dp(780)
    readonly property int galleryColumnWidth: dp(390)
    readonly property int gallerySwatchSize: dp(28)
    readonly property int tileDividerHeight: dp(24)
    readonly property int tileChevronAreaWidth: dp(36)
    readonly property int focusBoxHeight: dp(44)
    readonly property int barIslandHeight: dp(40)
    readonly property int barOuterMargin: spaceMd
    readonly property int barTitleMaxWidth: dp(200)
    readonly property int barTooltipMaxWidth: dp(420)
    readonly property int nowBarMaxWidth: dp(480)
    readonly property int nowMediaMaxWidth: dp(280)
    readonly property int wsDotSize: dp(8)
    readonly property int wsActiveWidth: dp(24)
    readonly property int trayButtonSize: dp(32)
    readonly property int trayIconSize: dp(18)
    readonly property int barStatusBadgeSize: dp(26)
    readonly property int screenCornerRadius: dp(20)
    readonly property color screenCornerColor: "#000000"
    readonly property int overviewCardWidth: dp(224)
    readonly property int overviewCardHeight: dp(132)
    readonly property int overviewMaxColumns: 5
    readonly property int barMaxWorkspaces: 10
    readonly property int barDefaultWorkspaces: 5
    readonly property int qsPanelWidth: dp(408)
    readonly property int qsCompactTileHeight: dp(56)
    readonly property int qsTopMargin: barIslandHeight + barOuterMargin + spaceSm
    readonly property int mediaArtSize: dp(56)
    readonly property int mediaTileArtSize: dp(96)
    readonly property int mediaPlayButtonSize: dp(40)
    readonly property int mediaControlSize: dp(36)
    readonly property int mediaProgressHeight: dp(4)
    readonly property int mediaExpandedWidth: dp(420)
    readonly property int mediaExpandedArtSize: dp(104)
    readonly property int mediaPlayLargeSize: dp(52)
    readonly property int mediaWaveAmplitude: dp(3)
    readonly property int mediaWaveLength: dp(18)
    readonly property int mediaThumbWidth: dp(3)
    readonly property int mediaThumbHeight: dp(16)
    readonly property int qsStubHeight: dp(140)
    readonly property int toastWidth: dp(340)
    readonly property int toastBadgeHeight: dp(22)
    readonly property int osdBarHeight: dp(8)
    readonly property int osdLabelWidth: dp(44)
    readonly property int listRowHeight: dp(48)
    readonly property int smallBtnSize: dp(32)
    readonly property int inputHeight: dp(42)
    readonly property int qsDetailMaxHeight: dp(360)
    readonly property int qsAudioButtonSize: dp(48)
    readonly property int qsFooterButtonSize: dp(40)
    readonly property int launcherPillWidth: dp(440)
    readonly property int launcherPillMinWidth: dp(240)
    readonly property int launcherPillHeight: dp(52)
    readonly property int launcherOverlayWidth: dp(620)
    readonly property int launcherOverlayPillHeight: dp(60)
    readonly property int launcherRowHeight: dp(56)
    readonly property int launcherIconBgSize: dp(40)
    readonly property int launcherIconSize: dp(22)
    readonly property int launcherMaxRows: 8
    readonly property real launcherTopRatio: 0.36
    readonly property int liveWidgetBadgeSize: dp(36)
    readonly property int liveWidgetBadgeRadius: dp(10)
    readonly property int widgetDotSize: dp(6)
    readonly property int widgetDotActiveWidth: dp(16)
    readonly property int widgetArrowSize: dp(28)
    readonly property int widgetSlideOffset: dp(24)
    readonly property int widgetDragThreshold: dp(40)
    readonly property real widgetDragVelocityThreshold: 350
    readonly property real widgetWheelThreshold: 120
    readonly property int liveWidgetsPanelWidth: dp(380)
    readonly property real liveWidgetsPanelMaxRatio: 0.72
    readonly property int telemetryBarHeight: dp(6)
    readonly property int widgetCardRadius: dp(28)
    readonly property int widgetCardInnerRadius: dp(12)
    readonly property int widgetHeight4x1: dp(104)
    readonly property int widgetHeight2x2: dp(184)
    readonly property int widgetHeight4x2: dp(208)
    readonly property int fontWidgetMetric: dp(36)
    readonly property int durationLiveTelemetry: 3000
    readonly property int durationTelemetryPoll: 2000
    readonly property int durationPowerPoll: 3000
    readonly property int dockButtonSize: dp(48)
    readonly property int dockIconSize: dp(26)
    readonly property int dockCircleRadius: dp(24)
    readonly property int dockSquircleRadius: dp(16)
    readonly property int dockDotSize: dp(4)
    readonly property int dockRunningDotWidth: dp(6)
    readonly property int dockActiveDotWidth: dp(16)
    readonly property int dockShelfRadius: Math.round(dockTotalHeight / 2)
    readonly property int dockPaddingTop: spaceMd
    readonly property int dockPaddingH: spaceMd
    readonly property int dockPaddingBottom: spaceMd
    readonly property int dockDividerWidth: dp(2)
    readonly property int dockDividerHeight: dp(28)
    readonly property int dockBadgeHeight: dp(18)
    readonly property int dockBadgeOffset: dp(-2)
    readonly property int dockTotalHeight: dockPaddingTop + dockButtonSize + dockPaddingBottom
    readonly property int dockMenuWidth: dp(224)
    readonly property int dockMenuRadius: dp(20)
    readonly property int dockMaxPinned: 12
    readonly property int dockMaxUnpinned: 4
    readonly property int desktopTopMargin: barIslandHeight + barOuterMargin + spaceXl
    readonly property int desktopLeftMargin: spaceXl
    readonly property int desktopMaxWidth: dp(480)
    readonly property int wallpaperPickerWidth: dp(680)
    readonly property int wallpaperPickerHeight: dp(520)
    readonly property int wallpaperCellWidth: dp(156)
    readonly property int wallpaperCellHeight: dp(104)
    readonly property int wallpaperThumbWidth: dp(148)
    readonly property int wallpaperThumbHeight: dp(96)
    readonly property int clipboardWidth: dp(680)
    readonly property int clipboardHeight: dp(480)
    readonly property int clipboardListWidth: dp(280)
    readonly property int emojiPickerWidth: dp(460)
    readonly property int emojiPickerHeight: dp(520)
    readonly property int emojiCellSize: dp(44)
    readonly property int emojiFontSize: dp(22)
    readonly property int polkitWidth: dp(420)
    readonly property int widgetCellWidth: dp(88)
    readonly property int widgetCellHeight: dp(92)
    readonly property int widgetCellGap: dp(8)
    readonly property int widgetTabColumns: 4
    readonly property real widgetTabMaxHeightRatio: 0.80
    readonly property int widgetGalleryWidth: dp(720)
    readonly property int widgetGalleryHeight: dp(580)
    readonly property int widgetGalleryDetailWidth: dp(260)
    readonly property int widgetSaveDebounce: 300
    readonly property int notesSaveDebounce: 500
    readonly property int widgetDashedWidth: dp(2)
    readonly property int widgetContextMenuWidth: dp(248)
    readonly property int widgetTabPanelWidth: dp(440)
    readonly property int widgetTabTopSafeMargin: dp(148)
    readonly property int widgetShortHeightThreshold: dp(160)
    readonly property int widgetPaddingCompact: dp(14)
    readonly property int widgetInnerCardRadius: dp(20)
    readonly property int widgetEditBtnSize: dp(26)
    readonly property int widgetMenuRowHeight: dp(38)
    readonly property int widgetDonePillBottomOffset: dp(16)
    readonly property int widgetPreviewPillHeight: dp(36)
    readonly property int widgetGalleryCardHeight: dp(168)
    readonly property int widgetGalleryPreviewHeight: dp(96)
    readonly property int widgetGalleryDetailPreviewHeight: dp(104)
    readonly property real widgetPreviewMaxScale: 1.0
    readonly property int widgetClockHeroSize: dp(42)
    readonly property int widgetClockCompactSize: dp(30)
    readonly property int widgetStatMetricSize: dp(22)
    readonly property int widgetAnalogHourWidth: dp(4)
    readonly property int widgetAnalogMinuteWidth: dp(3)
    readonly property int widgetAnalogSecondWidth: dp(2)
    readonly property int widgetAnalogCenterDot: dp(8)
    readonly property int widgetSegmentedHeight: dp(34)
    readonly property int widgetCalendarDotSize: dp(4)
    readonly property int calendarDesktopCellSize: dp(32)
    readonly property int calendarTabCellSize: dp(36)
    readonly property int widgetCheckSize: dp(20)
    readonly property int widgetTimerDigitSize: dp(32)
    readonly property int assistantPanelWidth: dp(420)
    readonly property int assistantPillWidth: dp(148)
    readonly property int assistantBottomMargin: spaceMd + dockTotalHeight + spaceMd
    readonly property int assistantBadgeSize: dp(32)
    readonly property int assistantSendSize: dp(36)
    readonly property int assistantComposerMinHeight: dp(48)
    readonly property int assistantComposerMaxHeight: dp(104)
    readonly property int assistantMessageMaxWidth: dp(328)
    readonly property int durationAssistantReply: 360
    readonly property int systemMenuWidth: dp(296)
    readonly property int systemMenuRowHeight: dp(40)
    readonly property int settingsWidth: dp(760)
    readonly property int settingsHeight: dp(540)
    readonly property int settingsNavWidth: dp(212)
    readonly property int todayCollapsedWidth: dp(224)
    readonly property int todayExpandedWidth: dp(320)
    readonly property int todayCollapsedHeight: dp(28)
    readonly property int todayCollapsedRadius: dp(14)
    readonly property int todayBodyFadeDelay: 100
    readonly property int fontWeatherDisplay: dp(32)
    readonly property int todayWeatherCircleSize: dp(44)
    readonly property int todayCalendarCellSize: dp(36)
    readonly property int notificationPanelWidth: dp(400)
    readonly property real notificationPanelMaxRatio: 0.8
    readonly property color colorTransparent: "transparent"

    // ── Backing Color Stores (split to avoid QML `foo` vs `onFoo` signal clash)
    property QtObject _baseColors: QtObject {
        id: base

        property color primary: "#3F5F90"
        Behavior on primary { ColorAnimation { duration: root.durationState; easing.type: root.easingEnter } }

        property color primaryContainer: "#D6E3FF"
        Behavior on primaryContainer { ColorAnimation { duration: root.durationState; easing.type: root.easingEnter } }

        property color secondaryContainer: "#D7E3F8"
        Behavior on secondaryContainer { ColorAnimation { duration: root.durationState; easing.type: root.easingEnter } }

        property color tertiaryContainer: "#F9D8FD"
        Behavior on tertiaryContainer { ColorAnimation { duration: root.durationState; easing.type: root.easingEnter } }

        property color surface: "#F9F9FF"
        Behavior on surface { ColorAnimation { duration: root.durationState; easing.type: root.easingEnter } }

        property color surfaceContainer: "#EDEDF4"
        Behavior on surfaceContainer { ColorAnimation { duration: root.durationState; easing.type: root.easingEnter } }

        property color surfaceContainerHigh: "#E7E8EE"
        Behavior on surfaceContainerHigh { ColorAnimation { duration: root.durationState; easing.type: root.easingEnter } }

        property color surfaceContainerHighest: "#E1E2E8"
        Behavior on surfaceContainerHighest { ColorAnimation { duration: root.durationState; easing.type: root.easingEnter } }

        property color outlineVariant: "#C3C6CF"
        Behavior on outlineVariant { ColorAnimation { duration: root.durationState; easing.type: root.easingEnter } }

        property color error: "#BA1A1A"
        Behavior on error { ColorAnimation { duration: root.durationState; easing.type: root.easingEnter } }

        property color errorContainer: "#FFDAD6"
        Behavior on errorContainer { ColorAnimation { duration: root.durationState; easing.type: root.easingEnter } }
    }

    property QtObject _onColors: QtObject {
        id: onBase

        property color onPrimary: "#FFFFFF"
        Behavior on onPrimary { ColorAnimation { duration: root.durationState; easing.type: root.easingEnter } }

        property color onPrimaryContainer: "#001B3E"
        Behavior on onPrimaryContainer { ColorAnimation { duration: root.durationState; easing.type: root.easingEnter } }

        property color onSecondaryContainer: "#101C2B"
        Behavior on onSecondaryContainer { ColorAnimation { duration: root.durationState; easing.type: root.easingEnter } }

        property color onTertiaryContainer: "#2A132F"
        Behavior on onTertiaryContainer { ColorAnimation { duration: root.durationState; easing.type: root.easingEnter } }

        property color onSurface: "#191C20"
        Behavior on onSurface { ColorAnimation { duration: root.durationState; easing.type: root.easingEnter } }

        property color onSurfaceVariant: "#43474E"
        Behavior on onSurfaceVariant { ColorAnimation { duration: root.durationState; easing.type: root.easingEnter } }

        property color onErrorContainer: "#410002"
        Behavior on onErrorContainer { ColorAnimation { duration: root.durationState; easing.type: root.easingEnter } }
    }

    // ── Public Material You Color Roles (all 18 required roles) ──────────────
    property alias primary: base.primary
    property alias onPrimary: onBase.onPrimary
    property alias primaryContainer: base.primaryContainer
    property alias onPrimaryContainer: onBase.onPrimaryContainer
    property alias secondaryContainer: base.secondaryContainer
    property alias onSecondaryContainer: onBase.onSecondaryContainer
    property alias tertiaryContainer: base.tertiaryContainer
    property alias onTertiaryContainer: onBase.onTertiaryContainer
    property alias surface: base.surface
    property alias onSurface: onBase.onSurface
    property alias onSurfaceVariant: onBase.onSurfaceVariant
    property alias surfaceContainer: base.surfaceContainer
    property alias surfaceContainerHigh: base.surfaceContainerHigh
    property alias surfaceContainerHighest: base.surfaceContainerHighest
    property alias outlineVariant: base.outlineVariant
    property alias error: base.error
    property alias errorContainer: base.errorContainer
    property alias onErrorContainer: onBase.onErrorContainer

    // ── Translucent Frosted Glass & Expressive Surface Tokens ─────────────────
    readonly property real glassPanelAlpha: 1.0 - glassIntensity * 0.34
    readonly property real widgetGlassAlpha: 1 - glassIntensity * 0.38
    readonly property color widgetGlassEdge: Qt.rgba(onSurface.r, onSurface.g, onSurface.b, glassIntensity * 0.16)
    function widgetSurface(base) {
        return Qt.rgba(base.r, base.g, base.b, widgetGlassAlpha);
    }
    readonly property real glassCardAlpha: 1.0 - glassIntensity * 0.16
    readonly property real glassBorderAlpha: 0.07
    readonly property color glassSurface: Qt.rgba(surface.r, surface.g, surface.b, glassPanelAlpha)
    readonly property color glassSurfaceContainer: Qt.rgba(surfaceContainer.r, surfaceContainer.g, surfaceContainer.b, glassPanelAlpha)
    readonly property color glassSurfaceContainerHigh: Qt.rgba(surfaceContainerHigh.r, surfaceContainerHigh.g, surfaceContainerHigh.b, glassCardAlpha)
    readonly property color glassSurfaceContainerHighest: Qt.rgba(surfaceContainerHighest.r, surfaceContainerHighest.g, surfaceContainerHighest.b, glassCardAlpha)
    // Shared floating surfaces retain the user's glass opacity.
    readonly property color islandFill: Qt.tint(glassSurfaceContainer,
        Qt.rgba(primary.r, primary.g, primary.b, isDark ? 0.055 : 0.04))
    readonly property color islandCardFill: Qt.tint(glassSurfaceContainerHigh,
        Qt.rgba(primary.r, primary.g, primary.b, isDark ? 0.08 : 0.055))
    readonly property color islandEdge: Qt.rgba(onSurface.r, onSurface.g, onSurface.b, isDark ? 0.12 : 0.10)
    readonly property color islandInset: Qt.rgba(primary.r, primary.g, primary.b, isDark ? 0.14 : 0.10)
    readonly property color glassBorder: Qt.rgba(onSurface.r, onSurface.g, onSurface.b, glassBorderAlpha)
    readonly property color mediaScrimTop: Qt.rgba(0, 0, 0, 0.26)
    readonly property color mediaScrimBottom: Qt.rgba(0, 0, 0, 0.72)
    readonly property color mediaOnArt: "#FFFFFF"
    readonly property color mediaOnArtSub: Qt.rgba(1, 1, 1, 0.82)
    readonly property color mediaPlayFill: primaryContainer
    readonly property color mediaPlayIcon: onPrimaryContainer

    // ── Ask Agent Google-AI Hover Aura Tokens ────────────────────────────────
    readonly property color aiGlowRed: "#EA4335"
    readonly property color aiGlowYellow: "#FBBC04"
    readonly property color aiGlowGreen: "#34A853"
    readonly property color aiGlowBlue: "#4285F4"
    readonly property int aiGlowSpread: dp(10)
    readonly property int aiGlowMinRadius: dp(96)
    readonly property real aiGlowRadiusRatio: 0.72
    readonly property real aiGlowFillAlpha: 0.14
    readonly property real aiGlowRimAlpha: 0.90

    // ── Fallback Palettes ────────────────────────────────────────────────────
    readonly property var lightFallback: ({
        primary: "#3F5F90",
        on_primary: "#FFFFFF",
        primary_container: "#D6E3FF",
        on_primary_container: "#001B3E",
        secondary_container: "#D7E3F8",
        on_secondary_container: "#101C2B",
        tertiary_container: "#F9D8FD",
        on_tertiary_container: "#2A132F",
        surface: "#F9F9FF",
        on_surface: "#191C20",
        on_surface_variant: "#43474E",
        surface_container: "#EDEDF4",
        surface_container_high: "#E7E8EE",
        surface_container_highest: "#E1E2E8",
        outline_variant: "#C3C6CF",
        error: "#BA1A1A",
        error_container: "#FFDAD6",
        on_error_container: "#410002"
    })

    readonly property var darkFallback: ({
        primary: "#A8C8FF",
        on_primary: "#07305F",
        primary_container: "#264777",
        on_primary_container: "#D6E3FF",
        secondary_container: "#3C4758",
        on_secondary_container: "#D7E3F8",
        tertiary_container: "#563E5C",
        on_tertiary_container: "#F9D8FD",
        surface: "#111318",
        on_surface: "#E2E2E9",
        on_surface_variant: "#C3C6CF",
        surface_container: "#1D2024",
        surface_container_high: "#282A2F",
        surface_container_highest: "#33353A",
        outline_variant: "#43474E",
        error: "#FFB4AB",
        error_container: "#93000A",
        on_error_container: "#FFDAD6"
    })

    function applyPalette(c) {
        if (!c) return;
        if (c.primary) base.primary = c.primary;
        if (c.on_primary) onBase.onPrimary = c.on_primary;
        if (c.primary_container) base.primaryContainer = c.primary_container;
        if (c.on_primary_container) onBase.onPrimaryContainer = c.on_primary_container;
        if (c.secondary_container) base.secondaryContainer = c.secondary_container;
        if (c.on_secondary_container) onBase.onSecondaryContainer = c.on_secondary_container;
        if (c.tertiary_container) base.tertiaryContainer = c.tertiary_container;
        if (c.on_tertiary_container) onBase.onTertiaryContainer = c.on_tertiary_container;
        if (c.surface) base.surface = c.surface;
        if (c.on_surface) onBase.onSurface = c.on_surface;
        if (c.on_surface_variant) onBase.onSurfaceVariant = c.on_surface_variant;
        if (c.surface_container) base.surfaceContainer = c.surface_container;
        if (c.surface_container_high) base.surfaceContainerHigh = c.surface_container_high;
        if (c.surface_container_highest) base.surfaceContainerHighest = c.surface_container_highest;
        if (c.outline_variant) base.outlineVariant = c.outline_variant;
        if (c.error) base.error = c.error;
        if (c.error_container) base.errorContainer = c.error_container;
        if (c.on_error_container) onBase.onErrorContainer = c.on_error_container;
        if (c.wallpaperIsDark !== undefined) {
            wallpaperIsDark = !!c.wallpaperIsDark;
            hasWallpaperLuminance = true;
        }
        if (c.glanceIsDark !== undefined) {
            glanceIsDark = !!c.glanceIsDark;
            hasGlanceLuminance = true;
        }
    }

    function applyFallbackMode(dark) {
        previewMode = true;
        isDark = dark;
        applyPalette(dark ? darkFallback : lightFallback);
    }

    function reloadLiveColors() {
        previewMode = false;
        colorFile.reload();
    }

    function toggleFallbackMode() {
        applyFallbackMode(!isDark);
    }

    function applyJson(raw) {
        try {
            const c = JSON.parse(raw);
            applyPalette(c);
            if (c.surface) {
                const col = Qt.color(c.surface);
                const lum = 0.2126 * col.r + 0.7152 * col.g + 0.0722 * col.b;
                isDark = lum < 0.5;
            }
        } catch (e) {
            console.warn("[Theme] Failed to parse colors.json:", e);
        }
    }

    FileView {
        id: colorFile
        path: root.colorsFilePath
        watchChanges: true
        printErrors: false
        onFileChanged: {
            root.previewMode = false;
            reload();
        }
        onLoaded: {
            if (!root.previewMode) {
                root.applyJson(text());
            }
        }
        onLoadFailed: err => {
            console.warn("[Theme] colors.json unavailable, using fallback palette:", err);
            root.applyFallbackMode(false);
        }
    }
}
