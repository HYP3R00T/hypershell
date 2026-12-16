import QtQuick
import QtQuick.Shapes
import qs.Commons

// A card that grows up out of the notch bar's bottom strip, as Carbon v1's
// launcher and menu did: frame-coloured, round on top, square at the base,
// joined to the strip by two concave shoulders. Put the content inside; it is
// clipped to the part of the card shown so far.
Item {
  id: card

  property real cardWidth: 360
  property real cardHeight: 56
  // The strip's top edge, from the bottom of the parent.
  property real baseInset: 42
  property bool shown: false
  property color fill: "black"
  readonly property real radius: 8
  readonly property real shoulder: 8

  // v1's PanelReveal: 220 ms in, 150 ms out.
  property real progress: shown ? 1 : 0
  Behavior on progress { NumberAnimation { duration: Style.duration(card.shown ? 220 : 150); easing.type: Easing.OutCubic } }
  readonly property bool settled: progress === 0 || progress === 1

  // Width and height follow the content once open.
  property real animatedWidth: cardWidth
  property real animatedHeight: cardHeight
  Behavior on animatedWidth { enabled: card.progress === 1; NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }
  Behavior on animatedHeight { enabled: card.progress === 1; NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }

  readonly property real cardBase: parent ? parent.height - baseInset + 1 : 0
  readonly property real cardLeft: parent ? Math.round((parent.width - animatedWidth) / 2) : 0
  readonly property real shownHeight: Math.round(animatedHeight * progress)
  readonly property real cardTop: cardBase - shownHeight

  // The card's outline as SVG path data, reaching a little into the strip,
  // for a glass ring that paints it (see Menu.qml).
  readonly property string outline: {
    if (progress <= 0) return ""
    var r = Math.min(radius, shownHeight / 2, animatedWidth / 2)
    var s = Math.min(shoulder, shownHeight)
    var x0 = cardLeft, x1 = cardLeft + animatedWidth, b = cardBase, t = cardTop
    function a(rad, sweep, x, y) { return " A" + rad + " " + rad + " 0 0 " + sweep + " " + x + " " + y }
    return "M" + (x0 - s) + " " + (b + 4) + " L" + (x0 - s) + " " + b + a(s, 0, x0, b - s)
      + " L" + x0 + " " + (t + r) + a(r, 1, x0 + r, t) + " L" + (x1 - r) + " " + t + a(r, 1, x1, t + r)
      + " L" + x1 + " " + (b - s) + a(s, 0, x1 + s, b) + " L" + (x1 + s) + " " + (b + 4) + " Z"
  }

  default property alias content: inner.data
  readonly property Item contentItem: inner

  anchors.fill: parent
  visible: progress > 0

  Shape {
    id: shape
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    readonly property real r: Math.min(card.radius, card.shownHeight / 2, card.animatedWidth / 2)
    readonly property real s: Math.min(card.shoulder, card.shownHeight)
    readonly property real x0: card.cardLeft
    readonly property real x1: card.cardLeft + card.animatedWidth
    readonly property real b: card.cardBase
    readonly property real t: card.cardTop
    ShapePath {
      fillColor: card.fill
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
  }

  // Swallows presses on the card so they don't close the window behind it.
  MouseArea {
    x: card.cardLeft; y: card.cardTop
    width: card.animatedWidth; height: card.shownHeight
  }

  Item {
    x: card.cardLeft
    y: card.cardTop
    width: card.animatedWidth
    height: card.shownHeight
    clip: true
    Item {
      id: inner
      // Content is laid out at full height and revealed from its bottom.
      y: card.shownHeight - card.animatedHeight
      width: card.animatedWidth
      height: card.animatedHeight
    }
  }
}
