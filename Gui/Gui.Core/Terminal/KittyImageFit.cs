using System;

namespace Gui.Term;

/// <summary>Fits a kitty image inside its cell rectangle without magnifying decoded pixels.</summary>
internal readonly record struct ImageFitRect(float X, float Y, float Width, float Height);

/// <summary>
/// Kitty placements give a rectangle in cells, but tools such as chafa send a PNG already
/// sized in pixels. On a scaled display the rectangle is often larger than that PNG, so
/// drawing to the full rectangle magnifies the decoded pixels and makes screenshots blurry.
/// Fit the image at the start of the rectangle, keeping its aspect ratio and never
/// enlarging it. chafa sizes its PNG from the 10x20 cells it assumes; Gui's real cells are
/// larger, so stretching to the cell rectangle would magnify the decoded pixels and blur
/// the picture. A smaller rectangle still shrinks the image to fit.
/// </summary>
internal static class KittyImageFit
{
    /// <summary>
    /// Fits decoded pixel dimensions into a box measured in DIPs at the display scale. The
    /// source is converted to DIPs first so one source pixel maps to one physical pixel and
    /// scaling is never applied twice.
    /// </summary>
    internal static ImageFitRect FitAtScale(float boxX, float boxY, float boxWidth, float boxHeight,
        float sourcePixelsWidth, float sourcePixelsHeight, float scale)
    {
        float factor = scale > 0f ? scale : 1f;
        return Fit(boxX, boxY, boxWidth, boxHeight,
            sourcePixelsWidth / factor, sourcePixelsHeight / factor);
    }

    internal static ImageFitRect Fit(float boxX, float boxY, float boxWidth, float boxHeight,
        float sourceWidth, float sourceHeight)
    {
        if (boxWidth <= 0f || boxHeight <= 0f || sourceWidth <= 0f || sourceHeight <= 0f)
            return default;

        float factor = MathF.Min(1f, MathF.Min(boxWidth / sourceWidth, boxHeight / sourceHeight));
        float width = sourceWidth * factor;
        float height = sourceHeight * factor;
        // Keep the image at the start of the placement rectangle: tools such as chafa pick
        // the cell rectangle from an assumed cell size, so centering inside a larger actual
        // rectangle would leave a big blank gap between the command and its picture.
        return new ImageFitRect(boxX, boxY, width, height);
    }
}
