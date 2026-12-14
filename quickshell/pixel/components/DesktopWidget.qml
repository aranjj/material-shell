import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../primitives"
import "../services"
import "../modules/widgets"

Variants {
    model: Quickshell.screens

    PanelWindow {
        id: widgetWin
        required property ShellScreen modelData
        screen: modelData
        visible: ConfigService.showDesktopWidget && (!ConfigService.widgetsEnabled || !ConfigService.widgetsDesktopEnabled || !WidgetsService.hasDesktopType("ataglance"))

        WlrLayershell.namespace: "pixel-desktop-widget"
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore

        anchors {
            top: true
            left: true
        }

        margins {
            top: Theme.desktopTopMargin
            left: Theme.desktopLeftMargin
        }

        implicitWidth: col.implicitWidth
        implicitHeight: col.implicitHeight
        color: Theme.colorTransparent

        readonly property color adaptiveTextColor: (Theme.glanceIsDark === Theme.isDark) ? Theme.onSurface : Theme.surface

        Binding {
            target: ThemeModeService
            property: "glanceW"
            value: col.implicitWidth > 0 ? col.implicitWidth : Theme.desktopMaxWidth
        }
        Binding {
            target: ThemeModeService
            property: "glanceH"
            value: col.implicitHeight > 0 ? col.implicitHeight : (Theme.fontDisplay + Theme.spaceXs + Theme.fontBody)
        }
        Binding {
            target: ThemeModeService
            property: "screenW"
            value: widgetWin.screen ? widgetWin.screen.width : 1920
        }
        Binding {
            target: ThemeModeService
            property: "screenH"
            value: widgetWin.screen ? widgetWin.screen.height : 1080
        }

        ColumnLayout {
            id: col
            spacing: Theme.spaceXs

            Text {
                Layout.maximumWidth: Theme.desktopMaxWidth
                text: ClockService.fullDateText
                color: widgetWin.adaptiveTextColor
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontDisplay
                font.weight: Theme.weightRegular
                elide: Text.ElideRight
            }

            RowLayout {
                visible: WeatherService.available
                spacing: Theme.spaceSm

                Icon {
                    name: WeatherService.iconName
                    filled: true
                    size: Theme.iconSm
                    iconColor: widgetWin.adaptiveTextColor
                }

                Text {
                    Layout.maximumWidth: Theme.desktopMaxWidth
                    text: WeatherService.tempC + (WeatherService.condition ? (" · " + WeatherService.condition) : "")
                    color: widgetWin.adaptiveTextColor
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontBody
                    font.weight: Theme.weightRegular
                    elide: Text.ElideRight
                }
            }
        }
    }
}
