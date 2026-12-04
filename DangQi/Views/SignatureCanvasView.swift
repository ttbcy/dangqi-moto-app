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

/// 全屏签名弹窗：画布放在弹窗里、不在任何 List/Form 内，
/// Form 的滚动手势不再拦截手指笔画，客户才能真正写上字。
/// 点“完成”才把笔画交回表单；点“取消”丢弃本次改动。
struct SignatureSheetView: View {
    @Binding var drawing: PKDrawing
    @Environment(\.dismiss) private var dismiss
    @State private var draftDrawing: PKDrawing

    init(drawing: Binding<PKDrawing>) {
        self._drawing = drawing
        self._draftDrawing = State(initialValue: drawing.wrappedValue)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Text("请在下方白色区域用手指签名")
                    .font(.system(size: 14))
                    .foregroundColor(Color.mutedText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                // PKCanvasView 是 UIScrollView 的子类、没有内在尺寸，
                // 必须给明确的弹性尺寸，否则在 VStack 里会缩成零高度、
                // 看不见也写不上（v1.1.1 的真因）。
                SignatureCanvasView(drawing: $draftDrawing)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.white)
                    .cornerRadius(12)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.white.opacity(0.3), lineWidth: 1)
                    )
                HStack {
                    Button("清除") {
                        draftDrawing = PKDrawing()
                    }
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(Color.racingOrange)
                    .disabled(draftDrawing.strokes.isEmpty)
                    Spacer()
                    Text(draftDrawing.strokes.isEmpty ? "未签名" : "已签名，点右上角“完成”保存")
                        .font(.system(size: 13))
                        .foregroundColor(Color.mutedText)
                }
            }
            .padding()
            .background(Color.garageBackground)
            .navigationTitle("客户签名")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        drawing = draftDrawing
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
        }
    }
}
