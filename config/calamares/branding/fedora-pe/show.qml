import QtQuick 2.0;
import calamares.slideshow 1.0;

Presentation
{
    id: presentation

    Slide {
        Rectangle {
            anchors.fill: parent
            color: "#F3F6FA"
        }
        Image {
            id: logo
            source: "/usr/share/pixmaps/fedora-logo.png"
            width: 180
            height: 180
            fillMode: Image.PreserveAspectFit
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -30
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: logo.bottom
            anchors.topMargin: 16
            width: parent.width - 80
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            color: "#1B2838"
            font.pixelSize: 16
            text: "正在安装 Fedora 45 PE<br/>轻量桌面 · Papirus 图标 · 亮/暗双主题 · Btrfs 快照 · 中文开箱即用"
        }
    }
}
