import PencilKit
import SwiftUI

/// 手写签名板：PencilKit 画布，客户直接用手指在师傅手机上签名。
/// drawingPolicy = .anyInput，手指和 Apple Pencil 都能写。
struct SignatureCanvasView: UIViewRepresentable {
    @Binding var drawing: PKDrawing

    func makeUIView(context: Context) -> PKCanvasView {
        let canvas = PKCanvasView()
        canvas.backgroundColor = .white
        canvas.drawingPolicy = .anyInput
        canvas.tool = PKInkingTool(.pen, color: .black, width: 3)
        canvas.delegate = context.coordinator
        return canvas
    }

    func updateUIView(_ uiView: PKCanvasView, context: Context) {
        if uiView.drawing != drawing {
            uiView.drawing = drawing
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        var parent: SignatureCanvasView

        init(_ parent: SignatureCanvasView) {
            self.parent = parent
        }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            parent.drawing = canvasView.drawing
        }
    }
}

extension PKDrawing {
    /// 把签名渲染成 PNG 数据（白底黑字）；没有笔画时返回 nil
    func signaturePNGData() -> Data? {
        guard !strokes.isEmpty else { return nil }
        let bounds = self.bounds.insetBy(dx: -12, dy: -12)
        let image = self.image(from: bounds, scale: 2)
        return image.pngData()
    }
}
