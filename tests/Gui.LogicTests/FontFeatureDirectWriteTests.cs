using System;
using System.Collections.Generic;
using System.Numerics;
using Gui.Term;
using SharpGen.Runtime;
using Vortice.DCommon;
using Vortice.DirectWrite;
using Xunit;

namespace Gui.LogicTests;

/// <summary>
/// Pinning the byte order against dwrite.h is only half the guard: a later edit could change
/// both the packing and its expected constant together. This test asks DirectWrite itself —
/// shape a glyph with "smcp" packed by <see cref="FontFeatureTag"/> and compare the glyph ids
/// with the same text shaped without it. A byte-swapped tag is a tag no font has, so DirectWrite
/// drops it and the glyphs stay identical, which is how "font-feature = cv01" once did nothing
/// at all. Arial ships with Windows and carries "smcp", so no fixture is needed.
/// </summary>
public class FontFeatureDirectWriteTests
{
    [Fact]
    public void ADirectWriteLayoutReshapesWithTheTagTheConfigBuilds()
    {
        using IDWriteFactory factory =
            DWrite.DWriteCreateFactory<IDWriteFactory>(Vortice.DirectWrite.FactoryType.Shared);
        using IDWriteTextFormat format = factory.CreateTextFormat(
            "Arial", null!, FontWeight.Normal, FontStyle.Normal, FontStretch.Normal, 32f);
        format.WordWrapping = WordWrapping.NoWrap;

        string plain = Glyphs(factory, format, "a", null);
        string smallCaps = Glyphs(factory, format, "a", Gui.Term.FontFeatureTag.OpenTypeTag("smcp"));

        Assert.NotEqual(plain, smallCaps);
    }

    private static string Glyphs(IDWriteFactory factory, IDWriteTextFormat format, string text, uint? tag)
    {
        using IDWriteTextLayout layout = factory.CreateTextLayout(text, format, 400, 100);
        IDWriteTypography? typography = null;
        try
        {
            if (tag is { } value)
            {
                typography = factory.CreateTypography();
                typography.AddFontFeature(new FontFeature
                {
                    NameTag = (Vortice.DirectWrite.FontFeatureTag)value,
                    Parameter = 1,
                });
                layout.SetTypography(typography, new TextRange(0, (uint)text.Length));
            }

            var recorder = new Recorder();
            layout.Draw(recorder, 0f, 0f);
            return string.Join(",", recorder.Glyphs);
        }
        finally
        {
            typography?.Dispose();
        }
    }

    /// <summary>Collects the glyph ids DirectWrite hands to a renderer.</summary>
    private sealed class Recorder : TextRendererBase
    {
        public List<ushort> Glyphs { get; } = new();

        public override void DrawGlyphRun(IntPtr clientDrawingContext, float baselineOriginX,
            float baselineOriginY, MeasuringMode measuringMode, GlyphRun glyphRun,
            GlyphRunDescription glyphRunDescription, IUnknown clientDrawingEffect)
        {
            Glyphs.AddRange(glyphRun.Indices!);
        }

        public override void DrawUnderline(IntPtr clientDrawingContext, float baselineOriginX,
            float baselineOriginY, ref Underline underline, IUnknown clientDrawingEffect)
        {
        }

        public override void DrawStrikethrough(IntPtr clientDrawingContext, float baselineOriginX,
            float baselineOriginY, ref Strikethrough strikethrough, IUnknown clientDrawingEffect)
        {
        }

        public override void DrawInlineObject(IntPtr clientDrawingContext, float originX, float originY,
            IDWriteInlineObject inlineObject, RawBool isSideways, RawBool isRightToLeft,
            IUnknown clientDrawingEffect)
        {
        }

        public override RawBool IsPixelSnappingDisabled(IntPtr clientDrawingContext) => false;

        public override Matrix3x2 GetCurrentTransform(IntPtr clientDrawingContext) => Matrix3x2.Identity;

        public override float GetPixelsPerDip(IntPtr clientDrawingContext) => 1f;
    }
}
