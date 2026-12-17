import AppKit
import Metal
import QuartzCore

// Test-only camera motion and HUD. Time-based movement makes dropped updates
// visible without introducing peaks from a camera animation loop.
@MainActor
final class SceneRenderer {
    private let layer = CAMetalLayer()
    private let queue: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState

    init?(view: NSView) {
        guard let device = MTLCreateSystemDefaultDevice(),
              let commands = device.makeCommandQueue() else { return nil }
        queue = commands
        do {
            let library = try device.makeLibrary(source: Self.shader, options: nil)
            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.vertexFunction = library.makeFunction(name: "fullscreen")
            descriptor.fragmentFunction = library.makeFunction(name: "scene")
            descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
            pipeline = try device.makeRenderPipelineState(descriptor: descriptor)
        } catch {
            fatalError("Scene shader failed on Metal device: \(error)")
        }
        layer.device = device
        layer.pixelFormat = .bgra8Unorm
        layer.framebufferOnly = true
        layer.frame = view.bounds
        layer.drawableSize = view.bounds.size
        view.layer = layer
        view.wantsLayer = true
    }

    func render(_ seconds: Double, size: CGSize) -> Bool {
        guard let drawable = layer.nextDrawable(), let buffer = queue.makeCommandBuffer() else { return false }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = drawable.texture
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return false }
        var uniforms = SIMD4<Float>(Float(size.width), Float(size.height), Float(seconds), 0)
        encoder.setRenderPipelineState(pipeline)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<SIMD4<Float>>.stride, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        buffer.present(drawable)
        buffer.commit()
        return true
    }

    private static let shader = """
    #include <metal_stdlib>
    using namespace metal;
    vertex float4 fullscreen(uint i [[vertex_id]]) {
        return float4(i == 1 ? 3.0 : -1.0, i == 2 ? 3.0 : -1.0, 0.0, 1.0);
    }
    fragment float4 scene(float4 p [[position]], constant float4 &u [[buffer(0)]]) {
        if (p.y < 28.0) return float4(0.17,0.17,0.17,1);
        float split = floor(u.x * 0.5);
        float y = (p.y - 28.0) / (u.y - 28.0);
        float t = u.z;
        float3 rgb;
        if (p.x < split) {
            // Mostly stationary inventory grid, cooldowns and a moving map marker.
            float2 q = float2(p.x / split, y);
            float2 cell = fract(q * float2(18,10));
            float shade = step(0.08, min(cell.x,cell.y));
            rgb = float3(0.06,0.12,0.19) + shade * float3(0.09,0.13,0.18);
            if (q.y > 0.9 && cell.y > 0.8 && cell.x < fract(t * 0.29 + floor(q.x * 18.0) * 0.34))
                rgb = float3(0.3,0.9,0.5);
            if (distance(q, 0.5 + 0.2 * float2(sin(t),cos(t*0.73))) < 0.02)
                rgb = float3(1.0,0.8,0.1);
        } else {
            // Pan over a perspective ground grid and several parallax ridges.
            float x = (p.x - split) / (u.x - split);
            rgb = mix(float3(0.12,0.36,0.67),float3(0.8,0.9,1),y);
            for (int i=0; i<5; ++i) {
                float f = float(i);
                float a = x*8.0 + t*(0.75+f*0.44);
                float h = 0.29+f*0.063+0.062*sin(a+f)+0.024*sin(3.56*a);
                if (y > h) rgb = float3(0.29,0.43,0.49)-f*float3(0.05,0.04,0.08);
            }
            if (y > 0.62) {
                float2 uv = float2((x-0.5)*4.0,1.0)/(y-0.52) + t*float2(1.73,0.26);
                float grid = step(0.08,min(fract(uv.x),fract(uv.y)));
                rgb = float3(0.1,0.22,0.09) + grid*(0.11+0.07*sin(uv.x*4.1+uv.y*3.3));
            }
            if (y > 0.84 && y < 0.87 && abs(x-0.5) < 0.18+0.04*sin(t*1.67))
                rgb = float3(0.91,0.27,0.15);
        }
        return float4(rgb,1);
    }
    """

    // Hosted Macs may expose no Metal device. Redraw the game area and UI
    // through AppKit in that case and label the result separately.
    static func drawFallback(_ seconds: Double, bounds: CGRect) {
        let split = floor(bounds.width / 2)
        let h = bounds.height - 28
        let width = bounds.width - split
        NSColor.darkGray.setFill()
        bounds.fill()
        NSColor.systemBlue.setFill()
        CGRect(x: split, y: 0, width: width, height: h).fill()
        for row in 0..<5 {
            let speed = CGFloat(95 + row*53)
            let offset = (CGFloat(seconds)*speed).truncatingRemainder(dividingBy: width)
            NSColor(deviceRed: 0.12, green: 0.52-CGFloat(row)*0.07, blue: 0.35, alpha: 1).setFill()
            let path = NSBezierPath()
            path.move(to: CGPoint(x: split, y: 0))
            for i in 0...96 {
                let x = CGFloat(i)/96
                let a = (x + offset/width) * 2 * CGFloat.pi
                let y = h*(0.7-CGFloat(row)*0.095) + sin(2*a)*59 + cos(7*a)*24
                path.line(to: CGPoint(x: split+width*x, y: y))
            }
            path.line(to: CGPoint(x: bounds.width, y: 0))
            path.close()
            path.fill()
        }
        NSColor.systemTeal.setFill()
        for i in 0..<180 {
            CGRect(x: CGFloat(i%18)*split/18, y: CGFloat(i/18)*h/10,
                   width: split/18-6, height: h/10-6).fill()
        }
        NSColor.systemYellow.setFill()
        CGRect(x: split*(0.5+0.21*sin(seconds)), y: h*(0.5+0.25*cos(seconds)), width: 40, height: 40).fill()
        NSColor.systemRed.setFill()
        CGRect(x: split+width*0.3, y: 135, width: width*(0.35+0.05*sin(seconds*1.67)), height: 30).fill()
    }
}
