import QtQuick
import QtQuick.Shapes
import qs.Commons

// A card that grows up out of the notch bar's bottom strip, as Carbon v1's
// launcher and menu did: frame-coloured, round on top, square at the base,
// joined to the strip by two concave shoulders. Put the content inside; it is
// clipped to the part of the card shown so far.
//
// With fromTop it grows down out of the notch instead: it starts at the
// notch's own size (startWidth by startHeight below the frame's top strip),
// so the notch seems to stretch into the card, and it shrinks back into the
// notch as it closes.
//
// With centred it is a free card in the middle of the screen instead, as
// Omarchy's menu is: the frame's fill, rounded like the windows, a hairline
// edge so it reads against a black window, fading and settling in. Its top
// stays put as results come and go.
Item {
  id: card

  property bool centred: false
  property real maxHeight: 400
  property color edgeColor: "transparent"

  property real cardWidth: 360
  property real cardHeight: 56
  // The strip's top edge, from the bottom of the parent.
  property real baseInset: 42
  property bool shown: false
  property bool fromTop: false
  property real topInset: 8
  property real startWidth: 210
  property real startHeight: 30
  property color fill: "black"
  readonly property real radius: 8
  readonly property real shoulder: fromTop ? Math.min(10, Style.cornerRadius) : 8

  // v1's PanelReveal: 220 ms in, 150 ms out.
  property real progress: shown ? 1 : 0
  Behavior on progress { NumberAnimation { duration: Style.duration(card.shown ? 220 : 150); easing.type: Easing.OutCubic } }
  readonly property bool settled: progress === 0 || progress === 1

  // Width and height follow the content once open.
  property real animatedWidth: cardWidth
  property real animatedHeight: cardHeight
  Behavior on animatedWidth { enabled: card.progress === 1; NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }
  Behavior on animatedHeight { enabled: card.progress === 1; NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }

  readonly property real centredTop: parent ? Math.round(Math.max(topInset + 16, (parent.height - maxHeight) / 2 - 40)) : 0
  readonly property real cardBase: centred ? centredTop : fromTop ? topInset - 1 : parent ? parent.height - baseInset + 1 : 0
  readonly property real shownWidth: centred ? animatedWidth : fromTop ? Math.round(startWidth + (animatedWidth - startWidth) * progress) : animatedWidth
  readonly property real cardLeft: parent ? Math.round((parent.width - shownWidth) / 2) : 0
  readonly property real shownHeight: centred ? animatedHeight : fromTop ? Math.round(startHeight + 1 + (animatedHeight + 1 - startHeight - 1) * progress)
    : Math.round(animatedHeight * progress)
  readonly property real cardTop: centred || fromTop ? cardBase : cardBase - shownHeight
  readonly property real cardBottom: centred || fromTop ? cardBase + shownHeight : cardBase

  default property alias content: inner.data
  readonly property Item contentItem: inner

  anchors.fill: parent
  visible: progress > 0
  // A centred card fades and settles in (0.97 to 1), round the screen's middle.
  opacity: centred ? progress : 1
  scale: centred ? 0.97 + 0.03 * progress : 1

  Rectangle {
    visible: card.centred
    x: card.cardLeft; y: card.cardTop
    width: card.shownWidth; height: card.shownHeight
    radius: 14
    color: card.fill
    border.width: 1
    border.color: card.edgeColor
  }

  Shape {
    id: shape
    anchors.fill: parent
    visible: !card.centred
    preferredRendererType: Shape.CurveRenderer
    readonly property real r: Math.min(card.radius, card.shownHeight / 2, card.shownWidth / 2)
    readonly property real s: Math.min(card.shoulder, card.shownHeight)
    readonly property real x0: card.cardLeft
    readonly property real x1: card.cardLeft + card.shownWidth
    readonly property real b: card.cardBase
    readonly property real t: card.cardTop
    readonly property real e: card.cardBottom
    ShapePath {
      fillColor: card.fromTop ? "transparent" : card.fill
      strokeWidth: -1
      startX: shape.x0 - shape.s; startY: shape.b + 1
      PathLine { x: shape.x0 - shape.s; y: shape.b }
      PathArc { x: shape.x0; y: shape.b - shape.s; radiusX: shape.s; radiusY: shape.s; direction: PathArc.Counterclockwise }
      PathLine { x: shape.x0; y: shape.t + shape.r }
      PathArc { x: shape.x0 + shape.r; y: shape.t; radiusX: shape.r; radiusY: shape.r }
      PathLine { x: shape.x1 - shape.r; y: shape.t }
      PathArc { x: shape.x1; y: shape.t + shape.r; radiusX: shape.r; radiusY: shape.r }
      PathLine { x: shape.x1; y: shape.b - shape.s }
      PathArc { x: shape.x1 + shape.s; y: shape.b; radiusX: shape.s; radiusY: shape.s; direction: PathArc.Counterclockwise }
      PathLine { x: shape.x1 + shape.s; y: shape.b + 1 }
    }
    // Hanging from the frame's top strip: concave shoulders at the top,
    // round corners at the bottom, the same shape as the notch.
    ShapePath {
      fillColor: card.fromTop ? card.fill : "transparent"
      strokeWidth: -1
      startX: shape.x0 - shape.s; startY: shape.t - 1
      PathLine { x: shape.x0 - shape.s; y: shape.t }
      PathArc { x: shape.x0; y: shape.t + shape.s; radiusX: shape.s; radiusY: shape.s }
      PathLine { x: shape.x0; y: shape.e - shape.r }
      PathArc { x: shape.x0 + shape.r; y: shape.e; radiusX: shape.r; radiusY: shape.r; direction: PathArc.Counterclockwise }
      PathLine { x: shape.x1 - shape.r; y: shape.e }
      PathArc { x: shape.x1; y: shape.e - shape.r; radiusX: shape.r; radiusY: shape.r; direction: PathArc.Counterclockwise }
      PathLine { x: shape.x1; y: shape.t + shape.s }
      PathArc { x: shape.x1 + shape.s; y: shape.t; radiusX: shape.s; radiusY: shape.s }
      PathLine { x: shape.x1 + shape.s; y: shape.t - 1 }
    }
  }

  // Swallows presses on the card so they don't close the window behind it.
  MouseArea {
    x: card.cardLeft; y: card.cardTop
    width: card.shownWidth; height: card.shownHeight
  }

  Item {
    x: card.cardLeft
    y: card.cardTop
    width: card.shownWidth
    height: card.shownHeight
    clip: true
    // From the notch, the content fades in as the card opens out.
    opacity: card.centred ? 1 : card.fromTop ? Math.max(0, Math.min(1, (card.progress - 0.35) / 0.55)) : 1
    Item {
      id: inner
      // Content is laid out at full size and revealed from its bottom, or
      // from its top when the card hangs from the notch.
      x: card.centred ? 0 : card.fromTop ? Math.round((card.shownWidth - card.animatedWidth) / 2) : 0
      y: card.centred ? 0 : card.fromTop ? 1 : card.shownHeight - card.animatedHeight
      width: card.animatedWidth
      height: card.animatedHeight
    }
  }
}
