unit ZTail.Icons;

interface

uses
  Winapi.Windows,
  Winapi.GDIPAPI,
  Winapi.GDIPOBJ,
  System.SysUtils,
  System.Types,
  System.Math,
  Vcl.Graphics;

type
  TZIconKind = (
    ziNone,
    ziOpenFolder,
    ziClock,
    ziFollowTail,
    ziPause,
    ziPlay,
    ziSplitOff,
    ziSplitVert,
    ziSplitHorz,
    ziPalette,
    ziEncoding,
    ziExport,
    ziClear,
    ziInspector,
    ziMoon,
    ziSun,
    ziInfo,
    ziFilter,
    ziSearch,
    ziBookmark,
    ziChevronDown,
    ziChevronUp,
    ziChevronLeft,
    ziChevronRight,
    ziClose,
    ziPlus,
    ziCopy,
    ziCode,
    ziWrap,
    ziEventLog,
    ziBrandZ
  );

function ColorToGP(Color: TColor; Alpha: Byte = 255): TGPColor;
procedure DrawRoundedRectGP(Canvas: TCanvas; const R: TRect; Radius: Single;
  FillCol, BorderCol: TColor; BorderWidth: Single = 1.0);
procedure DrawGradientRoundedRectGP(Canvas: TCanvas; const R: TRect; Radius: Single;
  ColorStart, ColorEnd, BorderCol: TColor; GlowCol: TColor = clNone; GlowAlpha: Byte = 72);
procedure DrawGradientBarGP(Canvas: TCanvas; const R: TRect; ColorStart, ColorEnd: TColor);
procedure DrawGlowDotGP(Canvas: TCanvas; CX, CY: Integer; CoreRadius: Single; DotColor: TColor; GlowAlpha: Byte = 95);
procedure DrawDotGridAndHaloGP(Canvas: TCanvas; const R: TRect; IsDark: Boolean; AccentColor: TColor);
procedure DrawVectorIcon(Canvas: TCanvas; Icon: TZIconKind; X, Y, Size: Integer;
  Color: TColor; StrokeWidth: Single = 1.6);
procedure DrawBrandLogoGP(Canvas: TCanvas; X, Y, Size: Integer; AccentColor, SecondaryColor: TColor);

implementation

function ColorToGP(Color: TColor; Alpha: Byte): TGPColor;
var
  C: COLORREF;
begin
  C := ColorToRGB(Color);
  Result := MakeColor(Alpha, GetRValue(C), GetGValue(C), GetBValue(C));
end;

function CreateRoundedPath(X, Y, W, H, Radius: Single): TGPGraphicsPath;
var
  D: Single;
begin
  Result := TGPGraphicsPath.Create;
  D := Min(Radius * 2, Min(W, H));
  if D <= 0.5 then
  begin
    Result.AddRectangle(MakeRect(X, Y, W, H));
    Exit;
  end;
  Result.AddArc(X, Y, D, D, 180, 90);
  Result.AddArc(X + W - D, Y, D, D, 270, 90);
  Result.AddArc(X + W - D, Y + H - D, D, D, 0, 90);
  Result.AddArc(X, Y + H - D, D, D, 90, 90);
  Result.CloseFigure;
end;

procedure DrawRoundedRectGP(Canvas: TCanvas; const R: TRect; Radius: Single;
  FillCol, BorderCol: TColor; BorderWidth: Single);
var
  G: TGPGraphics;
  Path: TGPGraphicsPath;
  Brush: TGPSolidBrush;
  Pen: TGPPen;
begin
  if (R.Width <= 0) or (R.Height <= 0) then Exit;
  G := TGPGraphics.Create(Canvas.Handle);
  try
    G.SetSmoothingMode(SmoothingModeAntiAlias);
    Path := CreateRoundedPath(R.Left + 0.5, R.Top + 0.5, R.Width - 1.5, R.Height - 1.5, Radius);
    try
      if FillCol <> clNone then
      begin
        Brush := TGPSolidBrush.Create(ColorToGP(FillCol));
        try
          G.FillPath(Brush, Path);
        finally
          Brush.Free;
        end;
      end;
      if (BorderCol <> clNone) and (BorderWidth > 0) then
      begin
        Pen := TGPPen.Create(ColorToGP(BorderCol), BorderWidth);
        try
          G.DrawPath(Pen, Path);
        finally
          Pen.Free;
        end;
      end;
    finally
      Path.Free;
    end;
  finally
    G.Free;
  end;
end;

procedure DrawGradientRoundedRectGP(Canvas: TCanvas; const R: TRect; Radius: Single;
  ColorStart, ColorEnd, BorderCol: TColor; GlowCol: TColor; GlowAlpha: Byte);
var
  G: TGPGraphics;
  Path, GlowPath: TGPGraphicsPath;
  GradBrush: TGPLinearGradientBrush;
  Pen, GlowPen: TGPPen;
begin
  if (R.Width <= 0) or (R.Height <= 0) then Exit;
  G := TGPGraphics.Create(Canvas.Handle);
  try
    G.SetSmoothingMode(SmoothingModeAntiAlias);
    if (GlowCol <> clNone) and (GlowAlpha > 0) then
    begin
      GlowPath := CreateRoundedPath(R.Left + 0.5, R.Top + 0.5, R.Width - 1.5, R.Height - 1.5, Radius + 1.0);
      try
        GlowPen := TGPPen.Create(ColorToGP(GlowCol, GlowAlpha), 2.5);
        try
          G.DrawPath(GlowPen, GlowPath);
        finally
          GlowPen.Free;
        end;
      finally
        GlowPath.Free;
      end;
    end;

    Path := CreateRoundedPath(R.Left + 1.0, R.Top + 1.0, R.Width - 2.5, R.Height - 2.5, Radius);
    try
      GradBrush := TGPLinearGradientBrush.Create(
        MakePoint(Single(R.Left), Single(R.Top)),
        MakePoint(Single(R.Right), Single(R.Bottom)),
        ColorToGP(ColorStart),
        ColorToGP(ColorEnd)
      );
      try
        G.FillPath(GradBrush, Path);
      finally
        GradBrush.Free;
      end;

      if BorderCol <> clNone then
      begin
        Pen := TGPPen.Create(ColorToGP(BorderCol, 180), 1.0);
        try
          G.DrawPath(Pen, Path);
        finally
          Pen.Free;
        end;
      end;
    finally
      Path.Free;
    end;
  finally
    G.Free;
  end;
end;

procedure DrawGradientBarGP(Canvas: TCanvas; const R: TRect; ColorStart, ColorEnd: TColor);
var
  G: TGPGraphics;
  GradBrush: TGPLinearGradientBrush;
begin
  if (R.Width <= 0) or (R.Height <= 0) then Exit;
  G := TGPGraphics.Create(Canvas.Handle);
  try
    GradBrush := TGPLinearGradientBrush.Create(
      MakePoint(Single(R.Left), Single(R.Top)),
      MakePoint(Single(R.Right), Single(R.Top)),
      ColorToGP(ColorStart),
      ColorToGP(ColorEnd)
    );
    try
      G.FillRectangle(GradBrush, MakeRect(Single(R.Left), Single(R.Top), Single(R.Width), Single(R.Height)));
    finally
      GradBrush.Free;
    end;
  finally
    G.Free;
  end;
end;

procedure DrawGlowDotGP(Canvas: TCanvas; CX, CY: Integer; CoreRadius: Single; DotColor: TColor; GlowAlpha: Byte);
var
  G: TGPGraphics;
  GlowBrush, CoreBrush: TGPSolidBrush;
  GR: Single;
begin
  G := TGPGraphics.Create(Canvas.Handle);
  try
    G.SetSmoothingMode(SmoothingModeAntiAlias);
    GR := CoreRadius * 2.1;
    GlowBrush := TGPSolidBrush.Create(ColorToGP(DotColor, GlowAlpha));
    try
      G.FillEllipse(GlowBrush, CX - GR, CY - GR, GR * 2, GR * 2);
    finally
      GlowBrush.Free;
    end;
    CoreBrush := TGPSolidBrush.Create(ColorToGP(DotColor, 255));
    try
      G.FillEllipse(CoreBrush, CX - CoreRadius, CY - CoreRadius, CoreRadius * 2, CoreRadius * 2);
    finally
      CoreBrush.Free;
    end;
  finally
    G.Free;
  end;
end;

procedure DrawDotGridAndHaloGP(Canvas: TCanvas; const R: TRect; IsDark: Boolean; AccentColor: TColor);
var
  G: TGPGraphics;
  DotBrush: TGPSolidBrush;
  HaloPath: TGPGraphicsPath;
  HaloBrush: TGPPathGradientBrush;
  Surround: array[0..0] of TGPColor;
  Count: Integer;
  X, Y: Integer;
  HaloW, HaloH, HaloX, HaloY: Single;
begin
  if (R.Width <= 0) or (R.Height <= 0) then Exit;
  G := TGPGraphics.Create(Canvas.Handle);
  try
    G.SetSmoothingMode(SmoothingModeAntiAlias);

    HaloW := Min(Single(R.Width) * 0.9, 760.0);
    HaloH := Min(Single(R.Height) * 0.7, 340.0);
    HaloX := R.Left + (R.Width - HaloW) / 2.0;
    HaloY := R.Top - HaloH * 0.35;
    HaloPath := TGPGraphicsPath.Create;
    try
      HaloPath.AddEllipse(HaloX, HaloY, HaloW, HaloH);
      HaloBrush := TGPPathGradientBrush.Create(HaloPath);
      try
        if IsDark then
          HaloBrush.SetCenterColor(ColorToGP(AccentColor, 26))
        else
          HaloBrush.SetCenterColor(ColorToGP(AccentColor, 18));
        Surround[0] := ColorToGP(AccentColor, 0);
        Count := 1;
        HaloBrush.SetSurroundColors(@Surround[0], Count);
        G.FillPath(HaloBrush, HaloPath);
      finally
        HaloBrush.Free;
      end;
    finally
      HaloPath.Free;
    end;

    if IsDark then
      DotBrush := TGPSolidBrush.Create(MakeColor(16, 245, 248, 255))
    else
      DotBrush := TGPSolidBrush.Create(MakeColor(18, 15, 23, 42));
    try
      Y := R.Top + 12;
      while Y < R.Bottom do
      begin
        X := R.Left + 12;
        while X < R.Right do
        begin
          G.FillRectangle(DotBrush, Single(X), Single(Y), 1.5, 1.5);
          Inc(X, 20);
        end;
        Inc(Y, 20);
      end;
    finally
      DotBrush.Free;
    end;
  finally
    G.Free;
  end;
end;

procedure DrawBrandLogoGP(Canvas: TCanvas; X, Y, Size: Integer; AccentColor, SecondaryColor: TColor);
var
  G: TGPGraphics;
  Path: TGPGraphicsPath;
  GradBrush: TGPLinearGradientBrush;
  Pen: TGPPen;
  DotBrush: TGPSolidBrush;
  S: Single;
  Pts: array[0..3] of TGPPointF;
begin
  G := TGPGraphics.Create(Canvas.Handle);
  try
    G.SetSmoothingMode(SmoothingModeAntiAlias);
    S := Size;
    Path := CreateRoundedPath(X + 0.5, Y + 0.5, S - 1, S - 1, S * 0.24);
    try
      GradBrush := TGPLinearGradientBrush.Create(
        MakePoint(Single(X), Single(Y)),
        MakePoint(X + S, Y + S),
        ColorToGP(AccentColor),
        ColorToGP(SecondaryColor)
      );
      try
        G.FillPath(GradBrush, Path);
      finally
        GradBrush.Free;
      end;
    finally
      Path.Free;
    end;

    // Crisp white geometric Z
    Pen := TGPPen.Create(MakeColor(255, 255, 255, 255), Max(2.0, S * 0.145));
    try
      Pen.SetStartCap(LineCapRound);
      Pen.SetEndCap(LineCapRound);
      Pen.SetLineJoin(LineJoinRound);
      Pts[0] := MakePoint(X + S * 0.27, Y + S * 0.28);
      Pts[1] := MakePoint(X + S * 0.73, Y + S * 0.28);
      Pts[2] := MakePoint(X + S * 0.27, Y + S * 0.72);
      Pts[3] := MakePoint(X + S * 0.73, Y + S * 0.72);
      G.DrawLines(Pen, PGPPointF(@Pts[0]), 4);
    finally
      Pen.Free;
    end;

    // Tiny bright pulse dot
    DotBrush := TGPSolidBrush.Create(MakeColor(255, 255, 245, 210));
    try
      G.FillEllipse(DotBrush, X + S * 0.68, Y + S * 0.65, S * 0.16, S * 0.16);
    finally
      DotBrush.Free;
    end;
  finally
    G.Free;
  end;
end;

procedure DrawVectorIcon(Canvas: TCanvas; Icon: TZIconKind; X, Y, Size: Integer;
  Color: TColor; StrokeWidth: Single);
var
  G: TGPGraphics;
  Pen: TGPPen;
  Brush: TGPSolidBrush;
  S: Single;
  P: array[0..7] of TGPPointF;
  Path: TGPGraphicsPath;
  Angle: Single;
  I: Integer;
  CX, CY, R1, R2: Single;

  function SX(V: Single): Single;
  begin
    Result := X + V * S / 16.0;
  end;

  function SY(V: Single): Single;
  begin
    Result := Y + V * S / 16.0;
  end;
begin
  if (Icon = ziNone) or (Size <= 0) then Exit;

  if Icon = ziBrandZ then
  begin
    DrawBrandLogoGP(Canvas, X, Y, Size, Color, Color);
    Exit;
  end;

  S := Size;
  G := TGPGraphics.Create(Canvas.Handle);
  try
    G.SetSmoothingMode(SmoothingModeAntiAlias);
    Pen := TGPPen.Create(ColorToGP(Color), StrokeWidth);
    Brush := TGPSolidBrush.Create(ColorToGP(Color));
    try
      Pen.SetStartCap(LineCapRound);
      Pen.SetEndCap(LineCapRound);
      Pen.SetLineJoin(LineJoinRound);

      case Icon of
        ziOpenFolder:
          begin
            // Modern folder outline
            P[0] := MakePoint(SX(2), SY(4.5));
            P[1] := MakePoint(SX(2), SY(12.5));
            P[2] := MakePoint(SX(14), SY(12.5));
            P[3] := MakePoint(SX(14), SY(5.8));
            P[4] := MakePoint(SX(8.2), SY(5.8));
            P[5] := MakePoint(SX(6.6), SY(3.8));
            P[6] := MakePoint(SX(2.8), SY(3.8));
            P[7] := MakePoint(SX(2), SY(4.5));
            G.DrawLines(Pen, PGPPointF(@P[0]), 8);
          end;

        ziClock:
          begin
            G.DrawEllipse(Pen, SX(2), SY(2), SX(14) - SX(2), SY(14) - SY(2));
            G.DrawLine(Pen, SX(8), SY(4.6), SX(8), SY(8.2));
            G.DrawLine(Pen, SX(8), SY(8.2), SX(10.8), SY(9.8));
          end;

        ziFollowTail:
          begin
            // Down arrow to bottom line (tail!)
            G.DrawLine(Pen, SX(8), SY(2.4), SX(8), SY(10.4));
            P[0] := MakePoint(SX(4.5), SY(7.4));
            P[1] := MakePoint(SX(8), SY(10.8));
            P[2] := MakePoint(SX(11.5), SY(7.4));
            G.DrawLines(Pen, PGPPointF(@P[0]), 3);
            G.DrawLine(Pen, SX(3), SY(13.4), SX(13), SY(13.4));
          end;

        ziPause:
          begin
            G.DrawLine(Pen, SX(5.5), SY(3.2), SX(5.5), SY(12.8));
            G.DrawLine(Pen, SX(10.5), SY(3.2), SX(10.5), SY(12.8));
          end;

        ziPlay:
          begin
            P[0] := MakePoint(SX(4.5), SY(3));
            P[1] := MakePoint(SX(13), SY(8));
            P[2] := MakePoint(SX(4.5), SY(13));
            G.FillPolygon(Brush, PGPPointF(@P[0]), 3);
          end;

        ziSplitOff:
          begin
            Path := CreateRoundedPath(SX(2), SY(2.5), SX(14) - SX(2), SY(13.5) - SY(2.5), 2.2);
            try
              G.DrawPath(Pen, Path);
            finally
              Path.Free;
            end;
          end;

        ziSplitVert:
          begin
            Path := CreateRoundedPath(SX(2), SY(2.5), SX(14) - SX(2), SY(13.5) - SY(2.5), 2.2);
            try
              G.DrawPath(Pen, Path);
            finally
              Path.Free;
            end;
            G.DrawLine(Pen, SX(8), SY(2.8), SX(8), SY(13.2));
          end;

        ziSplitHorz:
          begin
            Path := CreateRoundedPath(SX(2), SY(2.5), SX(14) - SX(2), SY(13.5) - SY(2.5), 2.2);
            try
              G.DrawPath(Pen, Path);
            finally
              Path.Free;
            end;
            G.DrawLine(Pen, SX(2.3), SY(8), SX(13.7), SY(8));
          end;

        ziPalette:
          begin
            // 4-point sparkle + mini star (highlights / magic colors)
            P[0] := MakePoint(SX(7.5), SY(1.8));
            P[1] := MakePoint(SX(9.1), SY(6.4));
            P[2] := MakePoint(SX(13.6), SY(8));
            P[3] := MakePoint(SX(9.1), SY(9.6));
            P[4] := MakePoint(SX(7.5), SY(14.2));
            P[5] := MakePoint(SX(5.9), SY(9.6));
            P[6] := MakePoint(SX(1.4), SY(8));
            P[7] := MakePoint(SX(5.9), SY(6.4));
            G.DrawPolygon(Pen, PGPPointF(@P[0]), 8);
            G.FillEllipse(Brush, SX(12.2), SY(2.2), SX(14.4) - SX(12.2), SY(4.4) - SY(2.2));
          end;

        ziEncoding:
          begin
            // Clean globe icon
            G.DrawEllipse(Pen, SX(2), SY(2), SX(14) - SX(2), SY(14) - SY(2));
            G.DrawEllipse(Pen, SX(5.2), SY(2), SX(10.8) - SX(5.2), SY(14) - SY(2));
            G.DrawLine(Pen, SX(2.3), SY(8), SX(13.7), SY(8));
          end;

        ziExport:
          begin
            // Tray + up-right arrow
            P[0] := MakePoint(SX(2.5), SY(10));
            P[1] := MakePoint(SX(2.5), SY(13.2));
            P[2] := MakePoint(SX(13.5), SY(13.2));
            P[3] := MakePoint(SX(13.5), SY(10));
            G.DrawLines(Pen, PGPPointF(@P[0]), 4);
            G.DrawLine(Pen, SX(8), SY(9.8), SX(8), SY(2.6));
            P[0] := MakePoint(SX(5), SY(5.6));
            P[1] := MakePoint(SX(8), SY(2.6));
            P[2] := MakePoint(SX(11), SY(5.6));
            G.DrawLines(Pen, PGPPointF(@P[0]), 3);
          end;

        ziClear:
          begin
            // Clean trash / sweep icon
            G.DrawLine(Pen, SX(2.5), SY(4.5), SX(13.5), SY(4.5));
            G.DrawLine(Pen, SX(6), SY(2.5), SX(10), SY(2.5));
            P[0] := MakePoint(SX(4), SY(4.5));
            P[1] := MakePoint(SX(4.8), SY(13.5));
            P[2] := MakePoint(SX(11.2), SY(13.5));
            P[3] := MakePoint(SX(12), SY(4.5));
            G.DrawLines(Pen, PGPPointF(@P[0]), 4);
            G.DrawLine(Pen, SX(6.8), SY(7.2), SX(6.8), SY(11.2));
            G.DrawLine(Pen, SX(9.2), SY(7.2), SX(9.2), SY(11.2));
          end;

        ziInspector:
          begin
            // Bottom drawer layout icon
            Path := CreateRoundedPath(SX(2), SY(2.5), SX(14) - SX(2), SY(13.5) - SY(2.5), 2.2);
            try
              G.DrawPath(Pen, Path);
            finally
              Path.Free;
            end;
            G.DrawLine(Pen, SX(2.3), SY(9.4), SX(13.7), SY(9.4));
            G.DrawLine(Pen, SX(5), SY(11.4), SX(11), SY(11.4));
          end;

        ziMoon:
          begin
            // Crescent moon
            Path := TGPGraphicsPath.Create;
            try
              Path.AddArc(SX(2.5), SY(2.5), SX(13.5) - SX(2.5), SY(13.5) - SY(2.5), 55, 220);
              Path.AddArc(SX(5.8), SY(2.0), SX(14.5) - SX(5.8), SY(10.7) - SY(2.0), 210, -145);
              G.DrawPath(Pen, Path);
            finally
              Path.Free;
            end;
          end;

        ziSun:
          begin
            CX := SX(8);
            CY := SY(8);
            G.DrawEllipse(Pen, SX(5.2), SY(5.2), SX(10.8) - SX(5.2), SY(10.8) - SY(5.2));
            R1 := 4.4 * S / 16.0;
            R2 := 6.3 * S / 16.0;
            for I := 0 to 7 do
            begin
              Angle := I * Pi / 4.0;
              G.DrawLine(Pen, CX + Cos(Angle) * R1, CY + Sin(Angle) * R1,
                              CX + Cos(Angle) * R2, CY + Sin(Angle) * R2);
            end;
          end;

        ziInfo:
          begin
            G.DrawEllipse(Pen, SX(2), SY(2), SX(14) - SX(2), SY(14) - SY(2));
            G.DrawLine(Pen, SX(8), SY(7.4), SX(8), SY(11.4));
            G.FillEllipse(Brush, SX(7.1), SY(4.4), SX(8.9) - SX(7.1), SY(6.2) - SY(4.4));
          end;

        ziFilter:
          begin
            // Crisp funnel icon
            P[0] := MakePoint(SX(2), SY(3));
            P[1] := MakePoint(SX(14), SY(3));
            P[2] := MakePoint(SX(9.4), SY(8.4));
            P[3] := MakePoint(SX(9.4), SY(13.4));
            P[4] := MakePoint(SX(6.6), SY(12));
            P[5] := MakePoint(SX(6.6), SY(8.4));
            G.DrawPolygon(Pen, PGPPointF(@P[0]), 6);
          end;

        ziSearch:
          begin
            // Magnifying glass
            G.DrawEllipse(Pen, SX(2.2), SY(2.2), SX(11.2) - SX(2.2), SY(11.2) - SY(2.2));
            G.DrawLine(Pen, SX(10.2), SY(10.2), SX(13.8), SY(13.8));
          end;

        ziBookmark:
          begin
            // Ribbon bookmark
            P[0] := MakePoint(SX(4), SY(2.4));
            P[1] := MakePoint(SX(12), SY(2.4));
            P[2] := MakePoint(SX(12), SY(13.8));
            P[3] := MakePoint(SX(8), SY(10.8));
            P[4] := MakePoint(SX(4), SY(13.8));
            G.DrawPolygon(Pen, PGPPointF(@P[0]), 5);
          end;

        ziChevronDown:
          begin
            P[0] := MakePoint(SX(4), SY(6));
            P[1] := MakePoint(SX(8), SY(10.2));
            P[2] := MakePoint(SX(12), SY(6));
            G.DrawLines(Pen, PGPPointF(@P[0]), 3);
          end;

        ziChevronUp:
          begin
            P[0] := MakePoint(SX(4), SY(10));
            P[1] := MakePoint(SX(8), SY(5.8));
            P[2] := MakePoint(SX(12), SY(10));
            G.DrawLines(Pen, PGPPointF(@P[0]), 3);
          end;

        ziChevronLeft:
          begin
            P[0] := MakePoint(SX(10), SY(3.8));
            P[1] := MakePoint(SX(5.6), SY(8));
            P[2] := MakePoint(SX(10), SY(12.2));
            G.DrawLines(Pen, PGPPointF(@P[0]), 3);
          end;

        ziChevronRight:
          begin
            P[0] := MakePoint(SX(6), SY(3.8));
            P[1] := MakePoint(SX(10.4), SY(8));
            P[2] := MakePoint(SX(6), SY(12.2));
            G.DrawLines(Pen, PGPPointF(@P[0]), 3);
          end;

        ziClose:
          begin
            G.DrawLine(Pen, SX(4.2), SY(4.2), SX(11.8), SY(11.8));
            G.DrawLine(Pen, SX(11.8), SY(4.2), SX(4.2), SY(11.8));
          end;

        ziPlus:
          begin
            G.DrawLine(Pen, SX(8), SY(3.2), SX(8), SY(12.8));
            G.DrawLine(Pen, SX(3.2), SY(8), SX(12.8), SY(8));
          end;

        ziCopy:
          begin
            Path := CreateRoundedPath(SX(5.6), SY(5.6), SX(13.6) - SX(5.6), SY(13.6) - SY(5.6), 1.6);
            try
              G.DrawPath(Pen, Path);
            finally
              Path.Free;
            end;
            P[0] := MakePoint(SX(3.8), SY(10.4));
            P[1] := MakePoint(SX(2.6), SY(10.4));
            P[2] := MakePoint(SX(2.6), SY(2.6));
            P[3] := MakePoint(SX(10.4), SY(2.6));
            P[4] := MakePoint(SX(10.4), SY(3.8));
            G.DrawLines(Pen, PGPPointF(@P[0]), 5);
          end;

        ziCode:
          begin
            // < / > code braces
            P[0] := MakePoint(SX(5.5), SY(4.2));
            P[1] := MakePoint(SX(2.2), SY(8));
            P[2] := MakePoint(SX(5.5), SY(11.8));
            G.DrawLines(Pen, PGPPointF(@P[0]), 3);
            P[0] := MakePoint(SX(10.5), SY(4.2));
            P[1] := MakePoint(SX(13.8), SY(8));
            P[2] := MakePoint(SX(10.5), SY(11.8));
            G.DrawLines(Pen, PGPPointF(@P[0]), 3);
            G.DrawLine(Pen, SX(9.2), SY(3.6), SX(6.8), SY(12.4));
          end;

        ziEventLog:
          begin
            // Shield / monitor event log icon
            Path := CreateRoundedPath(SX(2), SY(2.4), SX(14) - SX(2), SY(10.6) - SY(2.4), 2.0);
            try
              G.DrawPath(Pen, Path);
            finally
              Path.Free;
            end;
            G.DrawLine(Pen, SX(5), SY(5.5), SX(11), SY(5.5));
            G.DrawLine(Pen, SX(5), SY(8.2), SX(9.5), SY(8.2));
            G.DrawLine(Pen, SX(6), SY(13.6), SX(10), SY(13.6));
            G.DrawLine(Pen, SX(8), SY(10.8), SX(8), SY(13.6));
          end;

        ziWrap:
          begin
            // Word wrap arrow
            G.DrawLine(Pen, SX(2.5), SY(4), SX(13.5), SY(4));
            G.DrawLine(Pen, SX(2.5), SY(8), SX(11.2), SY(8));
            G.DrawArc(Pen, SX(8.8), SY(8), SX(13.6) - SX(8.8), SY(12.4) - SY(8), 270, 180);
            G.DrawLine(Pen, SX(2.5), SY(12.4), SX(6.5), SY(12.4));
            P[0] := MakePoint(SX(10.8), SY(10.6));
            P[1] := MakePoint(SX(8.8), SY(12.4));
            P[2] := MakePoint(SX(10.8), SY(14));
            G.DrawLines(Pen, PGPPointF(@P[0]), 3);
          end;
      end;
    finally
      Brush.Free;
      Pen.Free;
    end;
  finally
    G.Free;
  end;
end;

end.
