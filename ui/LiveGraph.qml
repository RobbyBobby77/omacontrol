import QtQuick
import qs.Commons
import "." as Local

// Smooth rolling area graph for live system telemetry (CPU, Memory, GPU,
// Disk I/O, Network). Uses only theme palette colours so every Omarchy theme
// gets the graph in its own palette. Supports a single series (`samples`) plus
// an optional secondary series (`secondary`) for paired metrics like Read/Write
// or Download/Upload.
Item {
  id: graph

  property var samples: []
  property var secondary: []
  property real ceiling: 100
  property int capacity: 60
  property bool mini: false
  property bool autoScale: false
  property color strokeColor: Local.Palette.accent
  property color secondaryColor: Qt.rgba(Local.Palette.foreground.r, Local.Palette.foreground.g, Local.Palette.foreground.b, 0.55)
  property string topLabel: ""
  property string bottomLabel: ""

  readonly property real effectiveMax: {
    if (!autoScale) return Math.max(1, ceiling)
    var top = 0
    for (var i = 0; i < samples.length; i++) top = Math.max(top, Number(samples[i] || 0))
    for (var j = 0; j < secondary.length; j++) top = Math.max(top, Number(secondary[j] || 0))
    return top > 0 ? top * 1.15 : Math.max(1, ceiling)
  }

  onSamplesChanged: canvas.requestPaint()
  onSecondaryChanged: canvas.requestPaint()
  onWidthChanged: canvas.requestPaint()
  onHeightChanged: canvas.requestPaint()
  onStrokeColorChanged: canvas.requestPaint()
  onSecondaryColorChanged: canvas.requestPaint()
  onCeilingChanged: canvas.requestPaint()
  onAutoScaleChanged: canvas.requestPaint()

  Rectangle {
    anchors.fill: parent
    radius: graph.mini ? Style.space(4) : Local.Palette.cardRadius
    color: graph.mini ? Local.Palette.shade(0.05) : Local.Palette.shade(0.04)
    border.width: graph.mini ? 0 : Style.spacing.hairline
    border.color: Local.Palette.divider
  }

  Canvas {
    id: canvas
    anchors.fill: parent
    anchors.margins: graph.mini ? 1 : 2
    antialiasing: true

    onPaint: {
      var ctx = getContext("2d")
      var w = width
      var h = height
      ctx.clearRect(0, 0, w, h)
      if (w <= 2 || h <= 2) return

      var maxVal = graph.effectiveMax
      var cap = Math.max(2, graph.capacity)

      // Subtle Mission-Center-style gridlines on the full graph.
      if (!graph.mini) {
        ctx.strokeStyle = Qt.rgba(Local.Palette.foreground.r, Local.Palette.foreground.g, Local.Palette.foreground.b, 0.08)
        ctx.lineWidth = 1
        for (var gy = 1; gy <= 3; gy++) {
          var y = Math.round(h * gy / 4) + 0.5
          ctx.beginPath()
          ctx.moveTo(0, y)
          ctx.lineTo(w, y)
          ctx.stroke()
        }
        for (var gx = 1; gx <= 5; gx++) {
          var x = Math.round(w * gx / 6) + 0.5
          ctx.beginPath()
          ctx.moveTo(x, 0)
          ctx.lineTo(x, h)
          ctx.stroke()
        }
      }

      function drawSeries(arr, color, fillAlpha, dashed) {
        if (!arr || arr.length === 0) return
        var n = arr.length
        var startSlot = Math.max(0, cap - n)
        var stepX = w / (cap - 1)
        var padTop = graph.mini ? 2 : 6
        var usableH = Math.max(1, h - padTop - 1)

        function pointX(idx) { return (startSlot + idx) * stepX }
        function pointY(val) {
          var frac = Math.max(0, Math.min(1, Number(val || 0) / maxVal))
          return h - 1 - frac * usableH
        }

        // Fill gradient under the curve
        if (fillAlpha > 0 && n >= 2) {
          var grad = ctx.createLinearGradient(0, padTop, 0, h)
          grad.addColorStop(0, Qt.rgba(color.r, color.g, color.b, fillAlpha))
          grad.addColorStop(1, Qt.rgba(color.r, color.g, color.b, 0.01))
          ctx.fillStyle = grad
          ctx.beginPath()
          ctx.moveTo(pointX(0), h)
          for (var i = 0; i < n; i++) ctx.lineTo(pointX(i), pointY(arr[i]))
          ctx.lineTo(pointX(n - 1), h)
          ctx.closePath()
          ctx.fill()
        }

        // Crisp stroke
        ctx.strokeStyle = color
        ctx.lineWidth = graph.mini ? 1.5 : 2
        ctx.lineJoin = "round"
        ctx.lineCap = "round"
        if (dashed) ctx.setLineDash([4, 3])
        else ctx.setLineDash([])
        ctx.beginPath()
        if (n === 1) {
          var y0 = pointY(arr[0])
          ctx.moveTo(Math.max(0, pointX(0) - stepX), y0)
          ctx.lineTo(pointX(0), y0)
        } else {
          ctx.moveTo(pointX(0), pointY(arr[0]))
          for (var k = 1; k < n; k++) ctx.lineTo(pointX(k), pointY(arr[k]))
        }
        ctx.stroke()
        ctx.setLineDash([])
      }

      drawSeries(graph.secondary, graph.secondaryColor, graph.mini ? 0 : 0.10, true)
      drawSeries(graph.samples, graph.strokeColor, graph.mini ? 0.18 : 0.28, false)
    }
  }

  Text {
    textFormat: Text.PlainText
    visible: !graph.mini && graph.topLabel !== ""
    anchors.top: parent.top
    anchors.right: parent.right
    anchors.topMargin: Style.space(6)
    anchors.rightMargin: Style.space(10)
    text: graph.topLabel
    color: Local.Palette.muted
    font.family: Local.Palette.fontFamily
    font.pixelSize: Style.font.caption
  }

  Text {
    textFormat: Text.PlainText
    visible: !graph.mini && graph.bottomLabel !== ""
    anchors.bottom: parent.bottom
    anchors.left: parent.left
    anchors.bottomMargin: Style.space(6)
    anchors.leftMargin: Style.space(10)
    text: graph.bottomLabel
    color: Local.Palette.muted
    font.family: Local.Palette.fontFamily
    font.pixelSize: Style.font.caption
  }
}
