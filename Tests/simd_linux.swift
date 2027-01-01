// Ersatz fuer Apples simd-Bibliothek, damit der Spielkern auch unter Linux laeuft
#if !canImport(simd)
import Foundation
func simd_dot(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> Float { (a * b).sum() }
func simd_length(_ a: SIMD3<Float>) -> Float { (a * a).sum().squareRoot() }
func simd_length(_ a: SIMD2<Float>) -> Float { (a * a).sum().squareRoot() }
func simd_normalize(_ a: SIMD3<Float>) -> SIMD3<Float> { a / max(1e-20, simd_length(a)) }
func simd_cross(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> SIMD3<Float> { [a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x] }
struct simd_quatf {
    var v: SIMD4<Float>
    init(angle: Float, axis: SIMD3<Float>) { let s = sin(angle / 2); v = [axis.x * s, axis.y * s, axis.z * s, cos(angle / 2)] }
    init(v: SIMD4<Float>) { self.v = v }
    init(ix: Float, iy: Float, iz: Float, r: Float) { v = [ix, iy, iz, r] }
    var real: Float { v.w }
    var imag: SIMD3<Float> { [v.x, v.y, v.z] }
    var inverse: simd_quatf { simd_quatf(v: [-v.x, -v.y, -v.z, v.w]) }
    static func * (a: simd_quatf, b: simd_quatf) -> simd_quatf {
        let p = SIMD3(a.v.x, a.v.y, a.v.z), q = SIMD3(b.v.x, b.v.y, b.v.z), r = p * b.v.w + q * a.v.w + simd_cross(p, q); return simd_quatf(v: [r.x, r.y, r.z, a.v.w * b.v.w - simd_dot(p, q)])
    }
    func act(_ p: SIMD3<Float>) -> SIMD3<Float> { let q = SIMD3(v.x, v.y, v.z), t = simd_cross(q, p) * 2; return p + t * v.w + simd_cross(q, t) }
}
func simd_slerp(_ a: simd_quatf, _ b: simd_quatf, _ t: Float) -> simd_quatf {
    var c = (a.v * b.v).sum(), e = b.v; if c < 0 { c = -c; e = -e }; if c > 0.9995 { let q = a.v + (e - a.v) * t; return simd_quatf(v: q / (q * q).sum().squareRoot()) }
    let w = acos(c), s = sin(w); return simd_quatf(v: a.v * (sin((1 - t) * w) / s) + e * (sin(t * w) / s))
}
struct simd_float4x4 {
    var columns: (SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>)
    init(_ c: [SIMD4<Float>]) { columns = (c[0], c[1], c[2], c[3]) }
    init(_ q: simd_quatf) { let x = q.act([1, 0, 0]), y = q.act([0, 1, 0]), z = q.act([0, 0, 1]); columns = ([x.x, x.y, x.z, 0], [y.x, y.y, y.z, 0], [z.x, z.y, z.z, 0], [0, 0, 0, 1]) }
    static func * (m: simd_float4x4, v: SIMD4<Float>) -> SIMD4<Float> { let a = m.columns.0 * v.x, b = m.columns.1 * v.y, c = m.columns.2 * v.z, d = m.columns.3 * v.w; return a + b + c + d }
    static func * (a: simd_float4x4, b: simd_float4x4) -> simd_float4x4 { simd_float4x4([a * b.columns.0, a * b.columns.1, a * b.columns.2, a * b.columns.3]) }
    static func * (a: simd_float4x4, s: Float) -> simd_float4x4 { simd_float4x4([a.columns.0 * s, a.columns.1 * s, a.columns.2 * s, a.columns.3 * s]) }
    static func + (a: simd_float4x4, b: simd_float4x4) -> simd_float4x4 { simd_float4x4([a.columns.0 + b.columns.0, a.columns.1 + b.columns.1, a.columns.2 + b.columns.2, a.columns.3 + b.columns.3]) }
}
let matrix_identity_float4x4 = simd_float4x4([[1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]])
#endif
