import Foundation

/// Swift mirror of the color math in `TerminalRenderer`'s Metal shaders,
/// matching Ghostty's `shaders.metal`: sRGB/Display P3 conversion,
/// linearization and the linear-blending grayscale correction.
enum TerminalColorManagement {
    struct LinearRGB: Equatable {
        var r: Double
        var g: Double
        var b: Double
    }

    static func linearize(_ v: Double) -> Double {
        v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
    }

    static func unlinearize(_ v: Double) -> Double {
        v <= 0.0031308 ? v * 12.92 : pow(v, 1.0 / 2.4) * 1.055 - 0.055
    }

    /// sRGB linear to Display P3 linear (D50-adapted, from Ghostty's
    /// sRGB_XYZ and XYZ_DP3 matrices).
    static func srgbToDisplayP3Linear(_ c: LinearRGB) -> LinearRGB {
        LinearRGB(
            r: 0.82254540 * c.r + 0.17735854 * c.g + 0.00002089 * c.b,
            g: 0.03317595 * c.r + 0.96688287 * c.g - 0.00007071 * c.b,
            b: 0.01714950 * c.r + 0.07242342 * c.g + 0.91082296 * c.b
        )
    }

    static func luminance(_ c: LinearRGB) -> Double {
        0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
    }

    /// Mirrors the shader's `load_color`: returns premultiplied color in the
    /// output space (Display P3, gamma encoded unless linear blending).
    static func loadColor(
        r: UInt8,
        g: UInt8,
        b: UInt8,
        a: UInt8,
        displayP3: Bool,
        linearBlending: Bool
    ) -> (r: Double, g: Double, b: Double, a: Double) {
        var cr = Double(r) / 255.0
        var cg = Double(g) / 255.0
        var cb = Double(b) / 255.0
        let ca = Double(a) / 255.0
        if displayP3 && !linearBlending {
            return (cr * ca, cg * ca, cb * ca, ca)
        }
        var linear = LinearRGB(r: linearize(cr), g: linearize(cg), b: linearize(cb))
        if !displayP3 {
            linear = srgbToDisplayP3Linear(linear)
        }
        if linearBlending {
            cr = linear.r
            cg = linear.g
            cb = linear.b
        } else {
            cr = unlinearize(linear.r)
            cg = unlinearize(linear.g)
            cb = unlinearize(linear.b)
        }
        return (cr * ca, cg * ca, cb * ca, ca)
    }

    /// Mirrors the shader's grayscale alpha correction for linear blending.
    /// Inputs are linear luminances; returns the coverage used for blending.
    static func correctedCoverage(fgLinear: Double, bgLinear: Double, coverage: Double) -> Double {
        guard abs(fgLinear - bgLinear) > 0.001 else { return coverage }
        let blend = linearize(unlinearize(fgLinear) * coverage + unlinearize(bgLinear) * (1.0 - coverage))
        return max(0.0, min(1.0, (blend - bgLinear) / (fgLinear - bgLinear)))
    }
}
