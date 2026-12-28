//! Kitty image placement fitting (`Gui.Core/Terminal/KittyImageFit.cs`).
//!
//! Fits an image inside its cell rectangle without magnifying decoded pixels, anchored at
//! the start (top-left) of the rectangle and keeping aspect ratio.

#[derive(Debug, Clone, Copy, PartialEq, Default)]
pub struct ImageFitRect {
    pub x: f32,
    pub y: f32,
    pub width: f32,
    pub height: f32,
}

impl ImageFitRect {
    pub const fn new(x: f32, y: f32, width: f32, height: f32) -> Self {
        Self {
            x,
            y,
            width,
            height,
        }
    }
}

pub fn fit(
    box_x: f32,
    box_y: f32,
    box_width: f32,
    box_height: f32,
    source_width: f32,
    source_height: f32,
) -> ImageFitRect {
    if box_width <= 0.0 || box_height <= 0.0 || source_width <= 0.0 || source_height <= 0.0 {
        return ImageFitRect::default();
    }

    let factor = 1.0f32.min((box_width / source_width).min(box_height / source_height));
    let width = source_width * factor;
    let height = source_height * factor;
    ImageFitRect::new(box_x, box_y, width, height)
}

pub fn fit_at_scale(
    box_x: f32,
    box_y: f32,
    box_width: f32,
    box_height: f32,
    source_pixels_width: f32,
    source_pixels_height: f32,
    scale: f32,
) -> ImageFitRect {
    let factor = if scale > 0.0 { scale } else { 1.0 };
    fit(
        box_x,
        box_y,
        box_width,
        box_height,
        source_pixels_width / factor,
        source_pixels_height / factor,
    )
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn c_sharp_oracles() {
        // KittyImageFitTests.cs cases:
        let r = fit_at_scale(0.0, 0.0, 1236.0, 888.0, 1030.0, 740.0, 1.25);
        assert_eq!(r, ImageFitRect::new(0.0, 0.0, 824.0, 592.0));

        let r = fit(10.0, 20.0, 800.0, 600.0, 1000.0, 720.0);
        assert!((r.width - 800.0).abs() < 1e-3);
        assert!((r.height - 576.0).abs() < 1e-3);
        assert_eq!((r.x, r.y), (10.0, 20.0));

        // Smaller source is never magnified and stays anchored at the start.
        let r = fit(10.0, 30.0, 1340.0, 950.0, 670.0, 480.0);
        assert_eq!(r, ImageFitRect::new(10.0, 30.0, 670.0, 480.0));

        let r = fit(5.0, 7.0, 100.0, 50.0, 100.0, 50.0);
        assert_eq!(r, ImageFitRect::new(5.0, 7.0, 100.0, 50.0));

        assert_eq!(
            fit(3.0, 4.0, 0.0, 50.0, 10.0, 10.0),
            ImageFitRect::default()
        );
        assert_eq!(
            fit(3.0, 4.0, 50.0, 50.0, -1.0, 10.0),
            ImageFitRect::default()
        );
        assert_eq!(
            fit_at_scale(0.0, 0.0, 100.0, 100.0, 50.0, 50.0, 0.0),
            fit(0.0, 0.0, 100.0, 100.0, 50.0, 50.0)
        );
    }
}
