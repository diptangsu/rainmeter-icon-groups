[Rainmeter]
OnRefreshAction=[!KeepOnScreen 0]
OnUnfocusAction=[!CommandMeasure MeasureToggle "ClosePanel()"]
MouseLeaveAction=[!CommandMeasure MeasureToggle "SkinMouseLeave()"]

[Variables]
IsOpen=0
AnimScale=1
AnimAlpha=255
AnimShiftX=0
AnimShiftY=0
PanelMatrix=1;0;0;1;0;0
SelX=0
SelY=0
SelW=96
SelH=84
SelFrameX=0
SelFrameY=0
SelFrameS=52
SelSpotX=0
SelSpotY=0
SelSpotR=38
SelHaloCY=26
SelHaloR=26
SelPillW=88
SelPillY=49
SelPillH=22
OrigX=0
OrigY=0
PanelX=18
PanelY=104
IconOffsetX=0
IconOffsetY=0
HoverX=0
HoverY=0
HoverW=98
HoverH=88
HoverAlpha=0
HoverSpotX=0
HoverSpotY=0
HoverSpotR=36
HoverLiftX=0
HoverLiftY=0
HoverLiftW=48
PageText=1 / 1
PagerY=0
PagerBarW=116
PagerBarH=24
PagerBarR=12
PagerPrevAlpha=95
PagerNextAlpha=235

[MeasureToggle]
Measure=Script
ScriptFile=#@#Scripts\FolderPopup.lua
UpdateDivider=-1

; --- DIAGONAL STACKED GLASS DECK CARDS (SHOWN WHEN FolderStyle=StackedDeck) ---
[FolderStackDeck]
Meter=Shape
X=((Max(42, Round(56 * #FolderSizeScale#)) - Round(24 * #FolderSizeScale#) - Round(1 + (10 * #FolderSizeScale#))) + #IconOffsetX#)
Y=((Max(14, Round(18 * #FolderSizeScale#)) - Round(1 + (8 * #FolderSizeScale#))) + #IconOffsetY#)
Shape=Rectangle 1,1,(Round(48 * #FolderSizeScale#)),(Round(48 * #FolderSizeScale#)),(Round(13 * #FolderSizeScale#)) | Fill LinearGradient BackDeckFill | StrokeWidth 1.1 | Stroke LinearGradient BackDeckRim
Shape2=Rectangle (Round(1 + (5 * #FolderSizeScale#))),(Round(1 + (4 * #FolderSizeScale#))),(Round(48 * #FolderSizeScale#)),(Round(48 * #FolderSizeScale#)),(Round(13 * #FolderSizeScale#))
Shape3=Combine Shape | Exclude Shape2
Shape4=Rectangle (Round(1 + (5 * #FolderSizeScale#))),(Round(1 + (4 * #FolderSizeScale#))),(Round(48 * #FolderSizeScale#)),(Round(48 * #FolderSizeScale#)),(Round(13 * #FolderSizeScale#)) | Fill LinearGradient MidDeckFill | StrokeWidth 1.2 | Stroke LinearGradient MidDeckRim
Shape5=Rectangle (Round(1 + (10 * #FolderSizeScale#))),(Round(1 + (8 * #FolderSizeScale#))),(Round(48 * #FolderSizeScale#)),(Round(48 * #FolderSizeScale#)),(Round(13 * #FolderSizeScale#))
Shape6=Combine Shape4 | Exclude Shape5
BackDeckFill=135 | #FolderFillTopRGB#,(Round(125 * #FolderAlphaScale#)) ; 0.0 | #FolderFillBotRGB#,(Round(105 * #FolderAlphaScale#)) ; 1.0
MidDeckFill=135 | #FolderFillTopRGB#,(Round(165 * #FolderAlphaScale#)) ; 0.0 | #FolderFillRGB#,(Round(145 * #FolderAlphaScale#)) ; 1.0
BackDeckRim=135 | #FolderGlowRGB#,(Min(215, Round((#FolderBorderAlpha# + 65) * #FolderAlphaScale#))) ; 0.0 | #FolderBorderRGB#,(Min(175, Round((#FolderBorderAlpha# + 25) * #FolderAlphaScale#))) ; 0.45 | #FolderBorderRGB#,(Round(#FolderBorderAlpha# * 0.55 * #FolderAlphaScale#)) ; 1.0
MidDeckRim=135 | #FolderGlowRGB#,(Min(245, Round((#FolderBorderAlpha# + 95) * #FolderAlphaScale#))) ; 0.0 | #FolderBorderRGB#,(Min(210, Round((#FolderBorderAlpha# + 55) * #FolderAlphaScale#))) ; 0.45 | #FolderBorderRGB#,(Round(#FolderBorderAlpha# * 0.75 * #FolderAlphaScale#)) ; 1.0
Hidden=(1 - #ShowStackDeck#)
DynamicVariables=1
MouseActionCursorName=HAND
MouseOverAction=[!CommandMeasure MeasureToggle "FolderMouseOver()"]
MouseLeaveAction=[!CommandMeasure MeasureToggle "FolderMouseLeave()"]
LeftMouseUpAction=[!CommandMeasure MeasureToggle "TogglePanel()"]

; --- SUBTLE AMBIENT OUTER HALO / DEPTH SEPARATION BEHIND FRONT SQUIRCLE ---
[FolderIconGlow]
Meter=Shape
X=((Max(42, Round(56 * #FolderSizeScale#)) - Round(24 * #FolderSizeScale#) - 3) + #IconOffsetX#)
Y=((Max(14, Round(18 * #FolderSizeScale#)) - 3) + #IconOffsetY#)
Shape=Rectangle 2,2.5,(Round(48 * #FolderSizeScale#) + 2),(Round(48 * #FolderSizeScale#) + 2),(Round(13 * #FolderSizeScale#) + 1) | Fill Color 0,0,0,0 | StrokeWidth 2.4 | Stroke Color #PopupGlowRGB#,(Round(#FolderOuterGlowA1# * #FolderAlphaScale#))
Shape2=Rectangle 0.8,1.5,(Round(48 * #FolderSizeScale#) + 4.4),(Round(48 * #FolderSizeScale#) + 4.4),(Round(13 * #FolderSizeScale#) + 2) | Fill Color 0,0,0,0 | StrokeWidth 1.6 | Stroke Color #PopupGlowRGB#,(Round(#FolderOuterGlowA2# * #FolderAlphaScale#))
Hidden=(1 - #ShowShapeRect#)
DynamicVariables=1

; --- UNIFIED LIQUID GLASS FOLDER SQUIRCLE (SCALABLE) ---
[FolderIcon]
Meter=Shape
X=((Max(42, Round(56 * #FolderSizeScale#)) - Round(24 * #FolderSizeScale#)) + #IconOffsetX#)
Y=(Max(14, Round(18 * #FolderSizeScale#)) + #IconOffsetY#)
Shape=Rectangle 0,0,(Round(48 * #FolderSizeScale#)),(Round(48 * #FolderSizeScale#)),(Round(13 * #FolderSizeScale#)) | Fill LinearGradient FolderGlassFill | StrokeWidth 1.25 | Stroke LinearGradient FolderFrontRim
Shape2=Rectangle 1,1,(Max(1, Round(48 * #FolderSizeScale#) - 2)),(Max(1, Round(48 * #FolderSizeScale#) - 2)),(Max(1, Round(13 * #FolderSizeScale#) - 1)) | Fill Color 0,0,0,0 | StrokeWidth 1 | Stroke LinearGradient UnifiedInnerGlow
FolderGlassFill=135 | #FolderFillTopRGB#,(Round(195 * #FolderAlphaScale#)) ; 0.0 | #FolderFillRGB#,(Round(185 * #FolderAlphaScale#)) ; 0.55 | #FolderFillBotRGB#,(Round(198 * #FolderAlphaScale#)) ; 1.0
FolderFrontRim=135 | #FolderGlowRGB#,(Min(245, Round((#FolderBorderAlpha# + (65 * #ShowStackDeck#)) * #FolderAlphaScale#))) ; 0.0 | #FolderBorderRGB#,(Min(220, Round((#FolderBorderAlpha# + (20 * #ShowStackDeck#)) * #FolderAlphaScale#))) ; 0.5 | #FolderBorderRGB#,(Round(#FolderBorderAlpha# * #FolderAlphaScale#)) ; 1.0
UnifiedInnerGlow=135 | #FolderGlowRGB#,(Min(240, Round((#FolderGlowAlpha# + (55 * #ShowStackDeck#)) * #FolderAlphaScale#))) ; 0.0 | #FolderGlowRGB#,0 ; 0.65
Hidden=(1 - #ShowShapeRect#)
DynamicVariables=1
MouseActionCursorName=HAND
MouseOverAction=[!CommandMeasure MeasureToggle "FolderMouseOver()"]
MouseLeaveAction=[!CommandMeasure MeasureToggle "FolderMouseLeave()"]
LeftMouseUpAction=[!CommandMeasure MeasureToggle "TogglePanel()"]

; --- CIRCLE GLASS FOLDER SHAPE (FolderStyle=Circle) ---
[FolderIconGlowCircle]
Meter=Shape
X=((Max(42, Round(56 * #FolderSizeScale#)) - Round(32 * #FolderSizeScale#)) + #IconOffsetX#)
Y=((Max(14, Round(18 * #FolderSizeScale#)) + Round(24 * #FolderSizeScale#) - Round(32 * #FolderSizeScale#)) + #IconOffsetY#)
Shape=Ellipse (32 * #FolderSizeScale#),(32.4 * #FolderSizeScale#),(26.3 * #FolderSizeScale#),(26.3 * #FolderSizeScale#) | Fill Color 0,0,0,0 | StrokeWidth 2.4 | Stroke Color #PopupGlowRGB#,(Round(#FolderOuterGlowA1# * #FolderAlphaScale#))
Shape2=Ellipse (32 * #FolderSizeScale#),(32.8 * #FolderSizeScale#),(27.6 * #FolderSizeScale#),(27.6 * #FolderSizeScale#) | Fill Color 0,0,0,0 | StrokeWidth 1.6 | Stroke Color #PopupGlowRGB#,(Round(#FolderOuterGlowA2# * #FolderAlphaScale#))
Hidden=(1 - #ShowShapeCircle#)
DynamicVariables=1

[FolderIconCircle]
Meter=Shape
X=((Max(42, Round(56 * #FolderSizeScale#)) - Round(32 * #FolderSizeScale#)) + #IconOffsetX#)
Y=((Max(14, Round(18 * #FolderSizeScale#)) + Round(24 * #FolderSizeScale#) - Round(32 * #FolderSizeScale#)) + #IconOffsetY#)
Shape=Ellipse (32 * #FolderSizeScale#),(32 * #FolderSizeScale#),(25 * #FolderSizeScale#),(25 * #FolderSizeScale#) | Fill LinearGradient FolderGlassFill | StrokeWidth 1.25 | Stroke LinearGradient FolderFrontRim
Shape2=Ellipse (32 * #FolderSizeScale#),(32 * #FolderSizeScale#),(23.7 * #FolderSizeScale#),(23.7 * #FolderSizeScale#) | Fill Color 0,0,0,0 | StrokeWidth 1 | Stroke LinearGradient UnifiedInnerGlow
FolderGlassFill=135 | #FolderFillTopRGB#,(Round(195 * #FolderAlphaScale#)) ; 0.0 | #FolderFillRGB#,(Round(185 * #FolderAlphaScale#)) ; 0.55 | #FolderFillBotRGB#,(Round(198 * #FolderAlphaScale#)) ; 1.0
FolderFrontRim=135 | #FolderGlowRGB#,(Min(245, Round(#FolderBorderAlpha# * #FolderAlphaScale#))) ; 0.0 | #FolderBorderRGB#,(Min(220, Round(#FolderBorderAlpha# * #FolderAlphaScale#))) ; 0.5 | #FolderBorderRGB#,(Round(#FolderBorderAlpha# * #FolderAlphaScale#)) ; 1.0
UnifiedInnerGlow=135 | #FolderGlowRGB#,(Min(240, Round(#FolderGlowAlpha# * #FolderAlphaScale#))) ; 0.0 | #FolderGlowRGB#,0 ; 0.65
Hidden=(1 - #ShowShapeCircle#)
DynamicVariables=1
MouseActionCursorName=HAND
MouseOverAction=[!CommandMeasure MeasureToggle "FolderMouseOver()"]
MouseLeaveAction=[!CommandMeasure MeasureToggle "FolderMouseLeave()"]
LeftMouseUpAction=[!CommandMeasure MeasureToggle "TogglePanel()"]

; --- STAR GLASS FOLDER SHAPE (FolderStyle=Star) ---
[FolderIconGlowStar]
Meter=Shape
X=((Max(42, Round(56 * #FolderSizeScale#)) - Round(32 * #FolderSizeScale#)) + #IconOffsetX#)
Y=((Max(14, Round(18 * #FolderSizeScale#)) + Round(24 * #FolderSizeScale#) - Round(32 * #FolderSizeScale#)) + #IconOffsetY#)
Shape=Path StarGlow1 | Fill Color 0,0,0,0 | StrokeWidth 2.4 | StrokeLineJoin Round | Stroke Color #PopupGlowRGB#,(Round(#FolderOuterGlowA1# * #FolderAlphaScale#))
Shape2=Path StarGlow2 | Fill Color 0,0,0,0 | StrokeWidth 1.6 | StrokeLineJoin Round | Stroke Color #PopupGlowRGB#,(Round(#FolderOuterGlowA2# * #FolderAlphaScale#))
StarGlow1=(30.7 * #FolderSizeScale#),(7.4 * #FolderSizeScale#) | CurveTo (33.3 * #FolderSizeScale#),(7.4 * #FolderSizeScale#),(32 * #FolderSizeScale#),(5.38 * #FolderSizeScale#) | LineTo (40.4 * #FolderSizeScale#),(18.42 * #FolderSizeScale#) | CurveTo (44.03 * #FolderSizeScale#),(21.06 * #FolderSizeScale#),(41.7 * #FolderSizeScale#),(20.44 * #FolderSizeScale#) | LineTo (56.71 * #FolderSizeScale#),(24.4 * #FolderSizeScale#) | CurveTo (57.51 * #FolderSizeScale#),(26.88 * #FolderSizeScale#),(59.03 * #FolderSizeScale#),(25.02 * #FolderSizeScale#) | LineTo (49.22 * #FolderSizeScale#),(37.04 * #FolderSizeScale#) | CurveTo (47.84 * #FolderSizeScale#),(41.3 * #FolderSizeScale#),(47.7 * #FolderSizeScale#),(38.9 * #FolderSizeScale#) | LineTo (48.57 * #FolderSizeScale#),(54.4 * #FolderSizeScale#) | CurveTo (46.47 * #FolderSizeScale#),(55.93 * #FolderSizeScale#),(48.71 * #FolderSizeScale#),(56.8 * #FolderSizeScale#) | LineTo (34.24 * #FolderSizeScale#),(51.18 * #FolderSizeScale#) | CurveTo (29.76 * #FolderSizeScale#),(51.18 * #FolderSizeScale#),(32 * #FolderSizeScale#),(50.31 * #FolderSizeScale#) | LineTo (17.53 * #FolderSizeScale#),(55.93 * #FolderSizeScale#) | CurveTo (15.43 * #FolderSizeScale#),(54.4 * #FolderSizeScale#),(15.29 * #FolderSizeScale#),(56.8 * #FolderSizeScale#) | LineTo (16.16 * #FolderSizeScale#),(41.3 * #FolderSizeScale#) | CurveTo (14.78 * #FolderSizeScale#),(37.04 * #FolderSizeScale#),(16.3 * #FolderSizeScale#),(38.9 * #FolderSizeScale#) | LineTo (6.49 * #FolderSizeScale#),(26.88 * #FolderSizeScale#) | CurveTo (7.29 * #FolderSizeScale#),(24.4 * #FolderSizeScale#),(4.97 * #FolderSizeScale#),(25.02 * #FolderSizeScale#) | LineTo (19.97 * #FolderSizeScale#),(21.06 * #FolderSizeScale#) | CurveTo (23.6 * #FolderSizeScale#),(18.42 * #FolderSizeScale#),(22.3 * #FolderSizeScale#),(20.44 * #FolderSizeScale#) | ClosePath 1
StarGlow2=(30.64 * #FolderSizeScale#),(6.66 * #FolderSizeScale#) | CurveTo (33.36 * #FolderSizeScale#),(6.66 * #FolderSizeScale#),(32 * #FolderSizeScale#),(4.55 * #FolderSizeScale#) | LineTo (40.77 * #FolderSizeScale#),(18.16 * #FolderSizeScale#) | CurveTo (44.55 * #FolderSizeScale#),(20.91 * #FolderSizeScale#),(42.12 * #FolderSizeScale#),(20.27 * #FolderSizeScale#) | LineTo (57.77 * #FolderSizeScale#),(24.4 * #FolderSizeScale#) | CurveTo (58.61 * #FolderSizeScale#),(26.98 * #FolderSizeScale#),(60.2 * #FolderSizeScale#),(25.04 * #FolderSizeScale#) | LineTo (49.96 * #FolderSizeScale#),(37.58 * #FolderSizeScale#) | CurveTo (48.52 * #FolderSizeScale#),(42.02 * #FolderSizeScale#),(48.38 * #FolderSizeScale#),(39.52 * #FolderSizeScale#) | LineTo (49.29 * #FolderSizeScale#),(55.68 * #FolderSizeScale#) | CurveTo (47.09 * #FolderSizeScale#),(57.28 * #FolderSizeScale#),(49.43 * #FolderSizeScale#),(58.19 * #FolderSizeScale#) | LineTo (34.34 * #FolderSizeScale#),(52.33 * #FolderSizeScale#) | CurveTo (29.66 * #FolderSizeScale#),(52.33 * #FolderSizeScale#),(32 * #FolderSizeScale#),(51.42 * #FolderSizeScale#) | LineTo (16.91 * #FolderSizeScale#),(57.28 * #FolderSizeScale#) | CurveTo (14.71 * #FolderSizeScale#),(55.68 * #FolderSizeScale#),(14.57 * #FolderSizeScale#),(58.19 * #FolderSizeScale#) | LineTo (15.48 * #FolderSizeScale#),(42.02 * #FolderSizeScale#) | CurveTo (14.04 * #FolderSizeScale#),(37.58 * #FolderSizeScale#),(15.62 * #FolderSizeScale#),(39.52 * #FolderSizeScale#) | LineTo (5.39 * #FolderSizeScale#),(26.98 * #FolderSizeScale#) | CurveTo (6.23 * #FolderSizeScale#),(24.4 * #FolderSizeScale#),(3.8 * #FolderSizeScale#),(25.04 * #FolderSizeScale#) | LineTo (19.45 * #FolderSizeScale#),(20.91 * #FolderSizeScale#) | CurveTo (23.23 * #FolderSizeScale#),(18.16 * #FolderSizeScale#),(21.88 * #FolderSizeScale#),(20.27 * #FolderSizeScale#) | ClosePath 1
Hidden=(1 - #ShowShapeStar#)
DynamicVariables=1

[FolderIconStar]
Meter=Shape
X=((Max(42, Round(56 * #FolderSizeScale#)) - Round(32 * #FolderSizeScale#)) + #IconOffsetX#)
Y=((Max(14, Round(18 * #FolderSizeScale#)) + Round(24 * #FolderSizeScale#) - Round(32 * #FolderSizeScale#)) + #IconOffsetY#)
Shape=Path StarMain | Fill LinearGradient FolderGlassFill | StrokeWidth 1.25 | StrokeLineJoin Round | Stroke LinearGradient FolderFrontRim
Shape2=Path StarInner | Fill Color 0,0,0,0 | StrokeWidth 1 | StrokeLineJoin Round | Stroke LinearGradient UnifiedInnerGlow
StarMain=(30.75 * #FolderSizeScale#),(8.13 * #FolderSizeScale#) | CurveTo (33.25 * #FolderSizeScale#),(8.13 * #FolderSizeScale#),(32 * #FolderSizeScale#),(6.2 * #FolderSizeScale#) | LineTo (40.04 * #FolderSizeScale#),(18.68 * #FolderSizeScale#) | CurveTo (43.51 * #FolderSizeScale#),(21.2 * #FolderSizeScale#),(41.29 * #FolderSizeScale#),(20.62 * #FolderSizeScale#) | LineTo (55.64 * #FolderSizeScale#),(24.41 * #FolderSizeScale#) | CurveTo (56.41 * #FolderSizeScale#),(26.78 * #FolderSizeScale#),(57.87 * #FolderSizeScale#),(24.99 * #FolderSizeScale#) | LineTo (48.48 * #FolderSizeScale#),(36.5 * #FolderSizeScale#) | CurveTo (47.16 * #FolderSizeScale#),(40.58 * #FolderSizeScale#),(47.03 * #FolderSizeScale#),(38.28 * #FolderSizeScale#) | LineTo (47.86 * #FolderSizeScale#),(53.11 * #FolderSizeScale#) | CurveTo (45.84 * #FolderSizeScale#),(54.57 * #FolderSizeScale#),(47.99 * #FolderSizeScale#),(55.41 * #FolderSizeScale#) | LineTo (34.14 * #FolderSizeScale#),(50.03 * #FolderSizeScale#) | CurveTo (29.86 * #FolderSizeScale#),(50.03 * #FolderSizeScale#),(32 * #FolderSizeScale#),(49.2 * #FolderSizeScale#) | LineTo (18.16 * #FolderSizeScale#),(54.57 * #FolderSizeScale#) | CurveTo (16.14 * #FolderSizeScale#),(53.11 * #FolderSizeScale#),(16.01 * #FolderSizeScale#),(55.41 * #FolderSizeScale#) | LineTo (16.84 * #FolderSizeScale#),(40.58 * #FolderSizeScale#) | CurveTo (15.52 * #FolderSizeScale#),(36.5 * #FolderSizeScale#),(16.97 * #FolderSizeScale#),(38.28 * #FolderSizeScale#) | LineTo (7.59 * #FolderSizeScale#),(26.78 * #FolderSizeScale#) | CurveTo (8.36 * #FolderSizeScale#),(24.41 * #FolderSizeScale#),(6.13 * #FolderSizeScale#),(24.99 * #FolderSizeScale#) | LineTo (20.49 * #FolderSizeScale#),(21.2 * #FolderSizeScale#) | CurveTo (23.96 * #FolderSizeScale#),(18.68 * #FolderSizeScale#),(22.71 * #FolderSizeScale#),(20.62 * #FolderSizeScale#) | ClosePath 1
StarInner=(30.83 * #FolderSizeScale#),(9.65 * #FolderSizeScale#) | CurveTo (33.17 * #FolderSizeScale#),(9.65 * #FolderSizeScale#),(32 * #FolderSizeScale#),(7.83 * #FolderSizeScale#) | LineTo (39.56 * #FolderSizeScale#),(19.57 * #FolderSizeScale#) | CurveTo (42.82 * #FolderSizeScale#),(21.94 * #FolderSizeScale#),(40.73 * #FolderSizeScale#),(21.38 * #FolderSizeScale#) | LineTo (54.23 * #FolderSizeScale#),(24.95 * #FolderSizeScale#) | CurveTo (54.95 * #FolderSizeScale#),(27.17 * #FolderSizeScale#),(56.32 * #FolderSizeScale#),(25.5 * #FolderSizeScale#) | LineTo (47.49 * #FolderSizeScale#),(36.31 * #FolderSizeScale#) | CurveTo (46.25 * #FolderSizeScale#),(40.15 * #FolderSizeScale#),(46.13 * #FolderSizeScale#),(37.99 * #FolderSizeScale#) | LineTo (46.91 * #FolderSizeScale#),(51.93 * #FolderSizeScale#) | CurveTo (45.01 * #FolderSizeScale#),(53.3 * #FolderSizeScale#),(47.03 * #FolderSizeScale#),(54.08 * #FolderSizeScale#) | LineTo (34.02 * #FolderSizeScale#),(49.03 * #FolderSizeScale#) | CurveTo (29.98 * #FolderSizeScale#),(49.03 * #FolderSizeScale#),(32 * #FolderSizeScale#),(48.25 * #FolderSizeScale#) | LineTo (18.99 * #FolderSizeScale#),(53.3 * #FolderSizeScale#) | CurveTo (17.09 * #FolderSizeScale#),(51.93 * #FolderSizeScale#),(16.97 * #FolderSizeScale#),(54.08 * #FolderSizeScale#) | LineTo (17.75 * #FolderSizeScale#),(40.15 * #FolderSizeScale#) | CurveTo (16.51 * #FolderSizeScale#),(36.31 * #FolderSizeScale#),(17.87 * #FolderSizeScale#),(37.99 * #FolderSizeScale#) | LineTo (9.05 * #FolderSizeScale#),(27.17 * #FolderSizeScale#) | CurveTo (9.77 * #FolderSizeScale#),(24.95 * #FolderSizeScale#),(7.68 * #FolderSizeScale#),(25.5 * #FolderSizeScale#) | LineTo (21.18 * #FolderSizeScale#),(21.94 * #FolderSizeScale#) | CurveTo (24.44 * #FolderSizeScale#),(19.57 * #FolderSizeScale#),(23.27 * #FolderSizeScale#),(21.38 * #FolderSizeScale#) | ClosePath 1
FolderGlassFill=135 | #FolderFillTopRGB#,(Round(195 * #FolderAlphaScale#)) ; 0.0 | #FolderFillRGB#,(Round(185 * #FolderAlphaScale#)) ; 0.55 | #FolderFillBotRGB#,(Round(198 * #FolderAlphaScale#)) ; 1.0
FolderFrontRim=135 | #FolderGlowRGB#,(Min(245, Round(#FolderBorderAlpha# * #FolderAlphaScale#))) ; 0.0 | #FolderBorderRGB#,(Min(220, Round(#FolderBorderAlpha# * #FolderAlphaScale#))) ; 0.5 | #FolderBorderRGB#,(Round(#FolderBorderAlpha# * #FolderAlphaScale#)) ; 1.0
UnifiedInnerGlow=135 | #FolderGlowRGB#,(Min(240, Round(#FolderGlowAlpha# * #FolderAlphaScale#))) ; 0.0 | #FolderGlowRGB#,0 ; 0.65
Hidden=(1 - #ShowShapeStar#)
DynamicVariables=1
MouseActionCursorName=HAND
MouseOverAction=[!CommandMeasure MeasureToggle "FolderMouseOver()"]
MouseLeaveAction=[!CommandMeasure MeasureToggle "FolderMouseLeave()"]
LeftMouseUpAction=[!CommandMeasure MeasureToggle "TogglePanel()"]

; --- HEART GLASS FOLDER SHAPE (FolderStyle=Heart) ---
[FolderIconGlowHeart]
Meter=Shape
X=((Max(42, Round(56 * #FolderSizeScale#)) - Round(32 * #FolderSizeScale#)) + #IconOffsetX#)
Y=((Max(14, Round(18 * #FolderSizeScale#)) + Round(24 * #FolderSizeScale#) - Round(32 * #FolderSizeScale#)) + #IconOffsetY#)
Shape=Path HeartGlow1 | Fill Color 0,0,0,0 | StrokeWidth 2.4 | StrokeLineJoin Round | Stroke Color #PopupGlowRGB#,(Round(#FolderOuterGlowA1# * #FolderAlphaScale#))
Shape2=Path HeartGlow2 | Fill Color 0,0,0,0 | StrokeWidth 1.6 | StrokeLineJoin Round | Stroke Color #PopupGlowRGB#,(Round(#FolderOuterGlowA2# * #FolderAlphaScale#))
HeartGlow1=(32 * #FolderSizeScale#),(16.25 * #FolderSizeScale#) | CurveTo (54.15 * #FolderSizeScale#),(13.43 * #FolderSizeScale#),(32 * #FolderSizeScale#),(7.37 * #FolderSizeScale#),(47.15 * #FolderSizeScale#),(5.07 * #FolderSizeScale#) | CurveTo (32 * #FolderSizeScale#),(57.32 * #FolderSizeScale#),(60.42 * #FolderSizeScale#),(21.16 * #FolderSizeScale#),(57.08 * #FolderSizeScale#),(38.19 * #FolderSizeScale#) | CurveTo (9.85 * #FolderSizeScale#),(13.43 * #FolderSizeScale#),(6.92 * #FolderSizeScale#),(38.19 * #FolderSizeScale#),(3.58 * #FolderSizeScale#),(21.16 * #FolderSizeScale#) | CurveTo (32 * #FolderSizeScale#),(16.25 * #FolderSizeScale#),(16.85 * #FolderSizeScale#),(5.07 * #FolderSizeScale#),(32 * #FolderSizeScale#),(7.37 * #FolderSizeScale#) | ClosePath 1
HeartGlow2=(32 * #FolderSizeScale#),(15.99 * #FolderSizeScale#) | CurveTo (55.11 * #FolderSizeScale#),(13.05 * #FolderSizeScale#),(32 * #FolderSizeScale#),(6.73 * #FolderSizeScale#),(47.8 * #FolderSizeScale#),(4.33 * #FolderSizeScale#) | CurveTo (32 * #FolderSizeScale#),(58.83 * #FolderSizeScale#),(61.65 * #FolderSizeScale#),(21.12 * #FolderSizeScale#),(58.16 * #FolderSizeScale#),(38.88 * #FolderSizeScale#) | CurveTo (8.89 * #FolderSizeScale#),(13.05 * #FolderSizeScale#),(5.84 * #FolderSizeScale#),(38.88 * #FolderSizeScale#),(2.35 * #FolderSizeScale#),(21.12 * #FolderSizeScale#) | CurveTo (32 * #FolderSizeScale#),(15.99 * #FolderSizeScale#),(16.2 * #FolderSizeScale#),(4.33 * #FolderSizeScale#),(32 * #FolderSizeScale#),(6.73 * #FolderSizeScale#) | ClosePath 1
Hidden=(1 - #ShowShapeHeart#)
DynamicVariables=1

[FolderIconHeart]
Meter=Shape
X=((Max(42, Round(56 * #FolderSizeScale#)) - Round(32 * #FolderSizeScale#)) + #IconOffsetX#)
Y=((Max(14, Round(18 * #FolderSizeScale#)) + Round(24 * #FolderSizeScale#) - Round(32 * #FolderSizeScale#)) + #IconOffsetY#)
Shape=Path HeartMain | Fill LinearGradient FolderGlassFill | StrokeWidth 1.25 | StrokeLineJoin Round | Stroke LinearGradient FolderFrontRim
Shape2=Path HeartInner | Fill Color 0,0,0,0 | StrokeWidth 1 | StrokeLineJoin Round | Stroke LinearGradient UnifiedInnerGlow
HeartMain=(32 * #FolderSizeScale#),(16.5 * #FolderSizeScale#) | CurveTo (53.2 * #FolderSizeScale#),(13.8 * #FolderSizeScale#),(32 * #FolderSizeScale#),(8 * #FolderSizeScale#),(46.5 * #FolderSizeScale#),(5.8 * #FolderSizeScale#) | CurveTo (32 * #FolderSizeScale#),(55.8 * #FolderSizeScale#),(59.2 * #FolderSizeScale#),(21.2 * #FolderSizeScale#),(56 * #FolderSizeScale#),(37.5 * #FolderSizeScale#) | CurveTo (10.8 * #FolderSizeScale#),(13.8 * #FolderSizeScale#),(8 * #FolderSizeScale#),(37.5 * #FolderSizeScale#),(4.8 * #FolderSizeScale#),(21.2 * #FolderSizeScale#) | CurveTo (32 * #FolderSizeScale#),(16.5 * #FolderSizeScale#),(17.5 * #FolderSizeScale#),(5.8 * #FolderSizeScale#),(32 * #FolderSizeScale#),(8 * #FolderSizeScale#) | ClosePath 1
HeartInner=(32 * #FolderSizeScale#),(17.37 * #FolderSizeScale#) | CurveTo (51.93 * #FolderSizeScale#),(14.83 * #FolderSizeScale#),(32 * #FolderSizeScale#),(9.38 * #FolderSizeScale#),(45.63 * #FolderSizeScale#),(7.31 * #FolderSizeScale#) | CurveTo (32 * #FolderSizeScale#),(54.31 * #FolderSizeScale#),(57.57 * #FolderSizeScale#),(21.79 * #FolderSizeScale#),(54.56 * #FolderSizeScale#),(37.11 * #FolderSizeScale#) | CurveTo (12.07 * #FolderSizeScale#),(14.83 * #FolderSizeScale#),(9.44 * #FolderSizeScale#),(37.11 * #FolderSizeScale#),(6.43 * #FolderSizeScale#),(21.79 * #FolderSizeScale#) | CurveTo (32 * #FolderSizeScale#),(17.37 * #FolderSizeScale#),(18.37 * #FolderSizeScale#),(7.31 * #FolderSizeScale#),(32 * #FolderSizeScale#),(9.38 * #FolderSizeScale#) | ClosePath 1
FolderGlassFill=135 | #FolderFillTopRGB#,(Round(195 * #FolderAlphaScale#)) ; 0.0 | #FolderFillRGB#,(Round(185 * #FolderAlphaScale#)) ; 0.55 | #FolderFillBotRGB#,(Round(198 * #FolderAlphaScale#)) ; 1.0
FolderFrontRim=135 | #FolderGlowRGB#,(Min(245, Round(#FolderBorderAlpha# * #FolderAlphaScale#))) ; 0.0 | #FolderBorderRGB#,(Min(220, Round(#FolderBorderAlpha# * #FolderAlphaScale#))) ; 0.5 | #FolderBorderRGB#,(Round(#FolderBorderAlpha# * #FolderAlphaScale#)) ; 1.0
UnifiedInnerGlow=135 | #FolderGlowRGB#,(Min(240, Round(#FolderGlowAlpha# * #FolderAlphaScale#))) ; 0.0 | #FolderGlowRGB#,0 ; 0.65
Hidden=(1 - #ShowShapeHeart#)
DynamicVariables=1
MouseActionCursorName=HAND
MouseOverAction=[!CommandMeasure MeasureToggle "FolderMouseOver()"]
MouseLeaveAction=[!CommandMeasure MeasureToggle "FolderMouseLeave()"]
LeftMouseUpAction=[!CommandMeasure MeasureToggle "TogglePanel()"]

; --- HEXAGON GLASS FOLDER SHAPE (FolderStyle=Hexagon) ---
[FolderIconGlowHexagon]
Meter=Shape
X=((Max(42, Round(56 * #FolderSizeScale#)) - Round(32 * #FolderSizeScale#)) + #IconOffsetX#)
Y=((Max(14, Round(18 * #FolderSizeScale#)) + Round(24 * #FolderSizeScale#) - Round(32 * #FolderSizeScale#)) + #IconOffsetY#)
Shape=Path HexagonGlow1 | Fill Color 0,0,0,0 | StrokeWidth 2.4 | StrokeLineJoin Round | Stroke Color #PopupGlowRGB#,(Round(#FolderOuterGlowA1# * #FolderAlphaScale#))
Shape2=Path HexagonGlow2 | Fill Color 0,0,0,0 | StrokeWidth 1.6 | StrokeLineJoin Round | Stroke Color #PopupGlowRGB#,(Round(#FolderOuterGlowA2# * #FolderAlphaScale#))
HexagonGlow1=(28.56 * #FolderSizeScale#),(7.22 * #FolderSizeScale#) | CurveTo (35.44 * #FolderSizeScale#),(7.22 * #FolderSizeScale#),(32 * #FolderSizeScale#),(5.23 * #FolderSizeScale#) | LineTo (52.09 * #FolderSizeScale#),(16.83 * #FolderSizeScale#) | CurveTo (55.53 * #FolderSizeScale#),(22.79 * #FolderSizeScale#),(55.53 * #FolderSizeScale#),(18.81 * #FolderSizeScale#) | LineTo (55.53 * #FolderSizeScale#),(42.01 * #FolderSizeScale#) | CurveTo (52.09 * #FolderSizeScale#),(47.97 * #FolderSizeScale#),(55.53 * #FolderSizeScale#),(45.98 * #FolderSizeScale#) | LineTo (35.44 * #FolderSizeScale#),(57.58 * #FolderSizeScale#) | CurveTo (28.56 * #FolderSizeScale#),(57.58 * #FolderSizeScale#),(32 * #FolderSizeScale#),(59.57 * #FolderSizeScale#) | LineTo (11.91 * #FolderSizeScale#),(47.97 * #FolderSizeScale#) | CurveTo (8.47 * #FolderSizeScale#),(42.01 * #FolderSizeScale#),(8.47 * #FolderSizeScale#),(45.98 * #FolderSizeScale#) | LineTo (8.47 * #FolderSizeScale#),(22.79 * #FolderSizeScale#) | CurveTo (11.91 * #FolderSizeScale#),(16.83 * #FolderSizeScale#),(8.47 * #FolderSizeScale#),(18.81 * #FolderSizeScale#) | ClosePath 1
HexagonGlow2=(28.41 * #FolderSizeScale#),(6.53 * #FolderSizeScale#) | CurveTo (35.59 * #FolderSizeScale#),(6.53 * #FolderSizeScale#),(32 * #FolderSizeScale#),(4.46 * #FolderSizeScale#) | LineTo (52.96 * #FolderSizeScale#),(16.56 * #FolderSizeScale#) | CurveTo (56.54 * #FolderSizeScale#),(22.77 * #FolderSizeScale#),(56.54 * #FolderSizeScale#),(18.63 * #FolderSizeScale#) | LineTo (56.54 * #FolderSizeScale#),(42.83 * #FolderSizeScale#) | CurveTo (52.96 * #FolderSizeScale#),(49.04 * #FolderSizeScale#),(56.54 * #FolderSizeScale#),(46.97 * #FolderSizeScale#) | LineTo (35.59 * #FolderSizeScale#),(59.07 * #FolderSizeScale#) | CurveTo (28.41 * #FolderSizeScale#),(59.07 * #FolderSizeScale#),(32 * #FolderSizeScale#),(61.14 * #FolderSizeScale#) | LineTo (11.04 * #FolderSizeScale#),(49.04 * #FolderSizeScale#) | CurveTo (7.46 * #FolderSizeScale#),(42.83 * #FolderSizeScale#),(7.46 * #FolderSizeScale#),(46.97 * #FolderSizeScale#) | LineTo (7.46 * #FolderSizeScale#),(22.77 * #FolderSizeScale#) | CurveTo (11.04 * #FolderSizeScale#),(16.56 * #FolderSizeScale#),(7.46 * #FolderSizeScale#),(18.63 * #FolderSizeScale#) | ClosePath 1
Hidden=(1 - #ShowShapeHexagon#)
DynamicVariables=1

[FolderIconHexagon]
Meter=Shape
X=((Max(42, Round(56 * #FolderSizeScale#)) - Round(32 * #FolderSizeScale#)) + #IconOffsetX#)
Y=((Max(14, Round(18 * #FolderSizeScale#)) + Round(24 * #FolderSizeScale#) - Round(32 * #FolderSizeScale#)) + #IconOffsetY#)
Shape=Path HexagonMain | Fill LinearGradient FolderGlassFill | StrokeWidth 1.25 | StrokeLineJoin Round | Stroke LinearGradient FolderFrontRim
Shape2=Path HexagonInner | Fill Color 0,0,0,0 | StrokeWidth 1 | StrokeLineJoin Round | Stroke LinearGradient UnifiedInnerGlow
HexagonMain=(28.71 * #FolderSizeScale#),(7.9 * #FolderSizeScale#) | CurveTo (35.29 * #FolderSizeScale#),(7.9 * #FolderSizeScale#),(32 * #FolderSizeScale#),(6 * #FolderSizeScale#) | LineTo (51.23 * #FolderSizeScale#),(17.1 * #FolderSizeScale#) | CurveTo (54.52 * #FolderSizeScale#),(22.8 * #FolderSizeScale#),(54.52 * #FolderSizeScale#),(19 * #FolderSizeScale#) | LineTo (54.52 * #FolderSizeScale#),(41.2 * #FolderSizeScale#) | CurveTo (51.23 * #FolderSizeScale#),(46.9 * #FolderSizeScale#),(54.52 * #FolderSizeScale#),(45 * #FolderSizeScale#) | LineTo (35.29 * #FolderSizeScale#),(56.1 * #FolderSizeScale#) | CurveTo (28.71 * #FolderSizeScale#),(56.1 * #FolderSizeScale#),(32 * #FolderSizeScale#),(58 * #FolderSizeScale#) | LineTo (12.77 * #FolderSizeScale#),(46.9 * #FolderSizeScale#) | CurveTo (9.48 * #FolderSizeScale#),(41.2 * #FolderSizeScale#),(9.48 * #FolderSizeScale#),(45 * #FolderSizeScale#) | LineTo (9.48 * #FolderSizeScale#),(22.8 * #FolderSizeScale#) | CurveTo (12.77 * #FolderSizeScale#),(17.1 * #FolderSizeScale#),(9.48 * #FolderSizeScale#),(19 * #FolderSizeScale#) | ClosePath 1
HexagonInner=(28.91 * #FolderSizeScale#),(9.35 * #FolderSizeScale#) | CurveTo (35.09 * #FolderSizeScale#),(9.35 * #FolderSizeScale#),(32 * #FolderSizeScale#),(7.56 * #FolderSizeScale#) | LineTo (50.07 * #FolderSizeScale#),(17.99 * #FolderSizeScale#) | CurveTo (53.17 * #FolderSizeScale#),(23.35 * #FolderSizeScale#),(53.17 * #FolderSizeScale#),(19.78 * #FolderSizeScale#) | LineTo (53.17 * #FolderSizeScale#),(40.65 * #FolderSizeScale#) | CurveTo (50.07 * #FolderSizeScale#),(46.01 * #FolderSizeScale#),(53.17 * #FolderSizeScale#),(44.22 * #FolderSizeScale#) | LineTo (35.09 * #FolderSizeScale#),(54.65 * #FolderSizeScale#) | CurveTo (28.91 * #FolderSizeScale#),(54.65 * #FolderSizeScale#),(32 * #FolderSizeScale#),(56.44 * #FolderSizeScale#) | LineTo (13.93 * #FolderSizeScale#),(46.01 * #FolderSizeScale#) | CurveTo (10.83 * #FolderSizeScale#),(40.65 * #FolderSizeScale#),(10.83 * #FolderSizeScale#),(44.22 * #FolderSizeScale#) | LineTo (10.83 * #FolderSizeScale#),(23.35 * #FolderSizeScale#) | CurveTo (13.93 * #FolderSizeScale#),(17.99 * #FolderSizeScale#),(10.83 * #FolderSizeScale#),(19.78 * #FolderSizeScale#) | ClosePath 1
FolderGlassFill=135 | #FolderFillTopRGB#,(Round(195 * #FolderAlphaScale#)) ; 0.0 | #FolderFillRGB#,(Round(185 * #FolderAlphaScale#)) ; 0.55 | #FolderFillBotRGB#,(Round(198 * #FolderAlphaScale#)) ; 1.0
FolderFrontRim=135 | #FolderGlowRGB#,(Min(245, Round(#FolderBorderAlpha# * #FolderAlphaScale#))) ; 0.0 | #FolderBorderRGB#,(Min(220, Round(#FolderBorderAlpha# * #FolderAlphaScale#))) ; 0.5 | #FolderBorderRGB#,(Round(#FolderBorderAlpha# * #FolderAlphaScale#)) ; 1.0
UnifiedInnerGlow=135 | #FolderGlowRGB#,(Min(240, Round(#FolderGlowAlpha# * #FolderAlphaScale#))) ; 0.0 | #FolderGlowRGB#,0 ; 0.65
Hidden=(1 - #ShowShapeHexagon#)
DynamicVariables=1
MouseActionCursorName=HAND
MouseOverAction=[!CommandMeasure MeasureToggle "FolderMouseOver()"]
MouseLeaveAction=[!CommandMeasure MeasureToggle "FolderMouseLeave()"]
LeftMouseUpAction=[!CommandMeasure MeasureToggle "TogglePanel()"]

; --- SHIELD GLASS FOLDER SHAPE (FolderStyle=Shield) ---
[FolderIconGlowShield]
Meter=Shape
X=((Max(42, Round(56 * #FolderSizeScale#)) - Round(32 * #FolderSizeScale#)) + #IconOffsetX#)
Y=((Max(14, Round(18 * #FolderSizeScale#)) + Round(24 * #FolderSizeScale#) - Round(32 * #FolderSizeScale#)) + #IconOffsetY#)
Shape=Path ShieldGlow1 | Fill Color 0,0,0,0 | StrokeWidth 2.4 | StrokeLineJoin Round | Stroke Color #PopupGlowRGB#,(Round(#FolderOuterGlowA1# * #FolderAlphaScale#))
Shape2=Path ShieldGlow2 | Fill Color 0,0,0,0 | StrokeWidth 1.6 | StrokeLineJoin Round | Stroke Color #PopupGlowRGB#,(Round(#FolderOuterGlowA2# * #FolderAlphaScale#))
ShieldGlow1=(32 * #FolderSizeScale#),(6.8 * #FolderSizeScale#) | CurveTo (55.51 * #FolderSizeScale#),(12.55 * #FolderSizeScale#),(39.84 * #FolderSizeScale#),(7.01 * #FolderSizeScale#),(48.72 * #FolderSizeScale#),(9.41 * #FolderSizeScale#) | CurveTo (32 * #FolderSizeScale#),(58.32 * #FolderSizeScale#),(56.03 * #FolderSizeScale#),(33.97 * #FolderSizeScale#),(51.33 * #FolderSizeScale#),(47.87 * #FolderSizeScale#) | CurveTo (8.49 * #FolderSizeScale#),(12.55 * #FolderSizeScale#),(12.67 * #FolderSizeScale#),(47.87 * #FolderSizeScale#),(7.97 * #FolderSizeScale#),(33.97 * #FolderSizeScale#) | CurveTo (32 * #FolderSizeScale#),(6.8 * #FolderSizeScale#),(15.28 * #FolderSizeScale#),(9.41 * #FolderSizeScale#),(24.16 * #FolderSizeScale#),(7.01 * #FolderSizeScale#) | ClosePath 1
ShieldGlow2=(32 * #FolderSizeScale#),(6.09 * #FolderSizeScale#) | CurveTo (56.53 * #FolderSizeScale#),(12.09 * #FolderSizeScale#),(40.17 * #FolderSizeScale#),(6.31 * #FolderSizeScale#),(49.44 * #FolderSizeScale#),(8.82 * #FolderSizeScale#) | CurveTo (32 * #FolderSizeScale#),(59.83 * #FolderSizeScale#),(57.07 * #FolderSizeScale#),(34.43 * #FolderSizeScale#),(52.17 * #FolderSizeScale#),(48.93 * #FolderSizeScale#) | CurveTo (7.47 * #FolderSizeScale#),(12.09 * #FolderSizeScale#),(11.83 * #FolderSizeScale#),(48.93 * #FolderSizeScale#),(6.93 * #FolderSizeScale#),(34.43 * #FolderSizeScale#) | CurveTo (32 * #FolderSizeScale#),(6.09 * #FolderSizeScale#),(14.56 * #FolderSizeScale#),(8.82 * #FolderSizeScale#),(23.82 * #FolderSizeScale#),(6.31 * #FolderSizeScale#) | ClosePath 1
Hidden=(1 - #ShowShapeShield#)
DynamicVariables=1

[FolderIconShield]
Meter=Shape
X=((Max(42, Round(56 * #FolderSizeScale#)) - Round(32 * #FolderSizeScale#)) + #IconOffsetX#)
Y=((Max(14, Round(18 * #FolderSizeScale#)) + Round(24 * #FolderSizeScale#) - Round(32 * #FolderSizeScale#)) + #IconOffsetY#)
Shape=Path ShieldMain | Fill LinearGradient FolderGlassFill | StrokeWidth 1.25 | StrokeLineJoin Round | Stroke LinearGradient FolderFrontRim
Shape2=Path ShieldInner | Fill Color 0,0,0,0 | StrokeWidth 1 | StrokeLineJoin Round | Stroke LinearGradient UnifiedInnerGlow
ShieldMain=(32 * #FolderSizeScale#),(7.5 * #FolderSizeScale#) | CurveTo (54.5 * #FolderSizeScale#),(13 * #FolderSizeScale#),(39.5 * #FolderSizeScale#),(7.7 * #FolderSizeScale#),(48 * #FolderSizeScale#),(10 * #FolderSizeScale#) | CurveTo (32 * #FolderSizeScale#),(56.8 * #FolderSizeScale#),(55 * #FolderSizeScale#),(33.5 * #FolderSizeScale#),(50.5 * #FolderSizeScale#),(46.8 * #FolderSizeScale#) | CurveTo (9.5 * #FolderSizeScale#),(13 * #FolderSizeScale#),(13.5 * #FolderSizeScale#),(46.8 * #FolderSizeScale#),(9 * #FolderSizeScale#),(33.5 * #FolderSizeScale#) | CurveTo (32 * #FolderSizeScale#),(7.5 * #FolderSizeScale#),(16 * #FolderSizeScale#),(10 * #FolderSizeScale#),(24.5 * #FolderSizeScale#),(7.7 * #FolderSizeScale#) | ClosePath 1
ShieldInner=(32 * #FolderSizeScale#),(8.97 * #FolderSizeScale#) | CurveTo (53.15 * #FolderSizeScale#),(14.14 * #FolderSizeScale#),(39.05 * #FolderSizeScale#),(9.16 * #FolderSizeScale#),(47.04 * #FolderSizeScale#),(11.32 * #FolderSizeScale#) | CurveTo (32 * #FolderSizeScale#),(55.31 * #FolderSizeScale#),(53.62 * #FolderSizeScale#),(33.41 * #FolderSizeScale#),(49.39 * #FolderSizeScale#),(45.91 * #FolderSizeScale#) | CurveTo (10.85 * #FolderSizeScale#),(14.14 * #FolderSizeScale#),(14.61 * #FolderSizeScale#),(45.91 * #FolderSizeScale#),(10.38 * #FolderSizeScale#),(33.41 * #FolderSizeScale#) | CurveTo (32 * #FolderSizeScale#),(8.97 * #FolderSizeScale#),(16.96 * #FolderSizeScale#),(11.32 * #FolderSizeScale#),(24.95 * #FolderSizeScale#),(9.16 * #FolderSizeScale#) | ClosePath 1
FolderGlassFill=135 | #FolderFillTopRGB#,(Round(195 * #FolderAlphaScale#)) ; 0.0 | #FolderFillRGB#,(Round(185 * #FolderAlphaScale#)) ; 0.55 | #FolderFillBotRGB#,(Round(198 * #FolderAlphaScale#)) ; 1.0
FolderFrontRim=135 | #FolderGlowRGB#,(Min(245, Round(#FolderBorderAlpha# * #FolderAlphaScale#))) ; 0.0 | #FolderBorderRGB#,(Min(220, Round(#FolderBorderAlpha# * #FolderAlphaScale#))) ; 0.5 | #FolderBorderRGB#,(Round(#FolderBorderAlpha# * #FolderAlphaScale#)) ; 1.0
UnifiedInnerGlow=135 | #FolderGlowRGB#,(Min(240, Round(#FolderGlowAlpha# * #FolderAlphaScale#))) ; 0.0 | #FolderGlowRGB#,0 ; 0.65
Hidden=(1 - #ShowShapeShield#)
DynamicVariables=1
MouseActionCursorName=HAND
MouseOverAction=[!CommandMeasure MeasureToggle "FolderMouseOver()"]
MouseLeaveAction=[!CommandMeasure MeasureToggle "FolderMouseLeave()"]
LeftMouseUpAction=[!CommandMeasure MeasureToggle "TogglePanel()"]

[FolderLabel]
Meter=String
X=(Max(42, Round(56 * #FolderSizeScale#)) + #IconOffsetX#)
Y=((Max(14, Round(18 * #FolderSizeScale#)) + Round(48 * #FolderSizeScale#) + Max(5, Round(6 * #FolderSizeScale#))) + #IconOffsetY#)
W=(Max(76, Round(90 * #FolderSizeScale#)))
H=(Max(24, Round(32 * #FolderSizeScale#)))
Text=#FolderName#
FontFace=Segoe UI Variable Text
FontSize=(Max(7, Round(9 * #FolderSizeScale#)))
FontWeight=500
FontColor=255,255,255,#FolderLabelAlpha#
StringAlign=Center
StringEffect=Shadow
FontEffectColor=0,0,0,(Round(165 * #FolderLabelAlpha# / 255))
Hidden=#FolderLabelHidden#
ClipString=2
AntiAlias=1
DynamicVariables=1
MouseActionCursorName=HAND
LeftMouseUpAction=[!CommandMeasure MeasureToggle "TogglePanel()"]

; --- EXPANDED TINTED OUTER DROP-SHADOW GLOW (HOLLOW CONCENTRIC RINGS) ---
[PanelGlow]
Meter=Shape
Group=PanelContent
X=((#PanelX# + #AnimShiftX# - 11) * #IsOpen#)
Y=((#PanelY# + #AnimShiftY# - 11) * #IsOpen#)
Shape=Rectangle 11.5,11.5,(((#PanelWidth# * #AnimScale#) + 3) * #IsOpen#),(((#PanelHeight# * #AnimScale#) + 3) * #IsOpen#),((Round(18 * #PopupSizeScale#) * #AnimScale#) + 1.5) | Fill Color 0,0,0,0 | StrokeWidth (3.2 * #IsOpen#) | Stroke Color #PopupGlowRGB#,(Round(#PopupGlowA1# * #PopupAlphaScale# * #AnimAlpha# / 255))
Shape2=Rectangle 8.5,9.0,(((#PanelWidth# * #AnimScale#) + 9) * #IsOpen#),(((#PanelHeight# * #AnimScale#) + 9) * #IsOpen#),((Round(18 * #PopupSizeScale#) * #AnimScale#) + 4.5) | Fill Color 0,0,0,0 | StrokeWidth (3.2 * #IsOpen#) | Stroke Color #PopupGlowRGB#,(Round(#PopupGlowA2# * #PopupAlphaScale# * #AnimAlpha# / 255))
Shape3=Rectangle 5.5,6.5,(((#PanelWidth# * #AnimScale#) + 15) * #IsOpen#),(((#PanelHeight# * #AnimScale#) + 15) * #IsOpen#),((Round(18 * #PopupSizeScale#) * #AnimScale#) + 7.5) | Fill Color 0,0,0,0 | StrokeWidth (3.2 * #IsOpen#) | Stroke Color #PopupGlowRGB#,(Round(#PopupGlowA3# * #PopupAlphaScale# * #AnimAlpha# / 255))
Shape4=Rectangle 2.5,4.0,(((#PanelWidth# * #AnimScale#) + 21) * #IsOpen#),(((#PanelHeight# * #AnimScale#) + 21) * #IsOpen#),((Round(18 * #PopupSizeScale#) * #AnimScale#) + 10.5) | Fill Color 0,0,0,0 | StrokeWidth (3.2 * #IsOpen#) | Stroke Color #PopupGlowRGB#,(Round(#PopupGlowA4# * #PopupAlphaScale# * #AnimAlpha# / 255))
Hidden=1
DynamicVariables=1

; --- ANIMATED LIQUID GLASS POPUP PANEL ---
[PanelBackground]
Meter=Shape
Padding=2,2,2,2
Group=PanelContent
X=((#PanelX# + #AnimShiftX#) * #IsOpen#)
Y=((#PanelY# + #AnimShiftY#) * #IsOpen#)
Shape=Rectangle 0,0,(#PanelWidth# * #AnimScale# * #IsOpen#),(#PanelHeight# * #AnimScale# * #IsOpen#),(Round(18 * #PopupSizeScale#) * #AnimScale#) | Fill LinearGradient PopupGlassFill | StrokeWidth (Max(0.8, 1.2 * #PopupSizeScale#) * #IsOpen#) | Stroke Color #PopupBorderRGB#,(Round(#PopupBorderAlpha# * #PopupAlphaScale# * #AnimAlpha# / 255))
Shape2=Rectangle 1,1,(Max(0, (#PanelWidth# * #AnimScale#) - 2) * #IsOpen#),(Max(0, (#PanelHeight# * #AnimScale#) - 2) * #IsOpen#),(Round(13 * #PopupSizeScale#) * #AnimScale#) | Fill Color 0,0,0,0 | StrokeWidth (#IsOpen#) | Stroke LinearGradient UnifiedInnerGlow
PopupGlassFill=135 | #PopupFillTopRGB#,(Round(236 * #PopupAlphaScale# * #AnimAlpha# / 255)) ; 0.0 | #PopupFillRGB#,(Round(232 * #PopupAlphaScale# * #AnimAlpha# / 255)) ; 0.55 | #PopupFillBotRGB#,(Round(238 * #PopupAlphaScale# * #AnimAlpha# / 255)) ; 1.0
UnifiedInnerGlow=135 | #PopupInnerGlowRGB#,(Round(#PopupInnerGlowAlpha# * #PopupAlphaScale# * #AnimAlpha# / 255)) ; 0.0 | #PopupInnerGlowRGB#,0 ; 0.65
Hidden=1
DynamicVariables=1
LeftMouseUpAction=[!CommandMeasure MeasureToggle "ClearSelection()"]
MouseScrollUpAction=[!CommandMeasure MeasureToggle "PrevPage()"]
MouseScrollDownAction=[!CommandMeasure MeasureToggle "NextPage()"]

; Idle-only hover feedback meters (excluded from PanelContent so they skip animation ticks)
[HoverHighlight]
Meter=Shape
Group=HoverMeters
X=(#PanelX# + #HoverX#)
Y=(#PanelY# + #HoverY#)
Shape=Rectangle 0,0,#HoverW#,#HoverH#,(Max(4, Round(10 * #PopupSizeScale#))) | Fill Color 255,255,255,(Round(28 * #HoverAlpha#)) | StrokeWidth (Max(0.7, 1 * #PopupSizeScale#)) | Stroke Color 255,255,255,(Round(55 * #HoverAlpha#))
Hidden=1
DynamicVariables=1
UpdateDivider=-1

[HoverSheen]
Meter=Shape
Group=HoverMeters
X=(#PanelX# + #HoverX#)
Y=(#PanelY# + #HoverY#)
Shape=Rectangle 0,0,#HoverW#,#HoverH#,(Max(4, Round(10 * #PopupSizeScale#))) | Fill LinearGradient HoverSheenFill | StrokeWidth (Max(0.8, 1.25 * #PopupSizeScale#)) | Stroke LinearGradient HoverSheenRim
Shape2=Rectangle (Max(1, Round(1 * #PopupSizeScale#))),(Max(1, Round(1 * #PopupSizeScale#))),(Max(0, #HoverW# - (2 * Max(1, Round(1 * #PopupSizeScale#))))),(Max(0, #HoverH# - (2 * Max(1, Round(1 * #PopupSizeScale#))))),(Max(3, Round(9 * #PopupSizeScale#))) | Fill Color 0,0,0,0 | StrokeWidth (Max(0.7, 1 * #PopupSizeScale#)) | Stroke LinearGradient HoverSheenInner
HoverSheenFill=135 | #SelFillRGB#,(Round(48 * #HoverAlpha#)) ; 0.0 | #FolderGlowRGB#,(Round(22 * #HoverAlpha#)) ; 0.55 | #SelFillRGB#,(Round(10 * #HoverAlpha#)) ; 1.0
HoverSheenRim=135 | #FolderGlowRGB#,(Round(185 * #HoverAlpha#)) ; 0.0 | #SelBorderRGB#,(Round(135 * #HoverAlpha#)) ; 0.45 | #SelBorderRGB#,(Round(45 * #HoverAlpha#)) ; 1.0
HoverSheenInner=135 | 255,255,255,(Round(75 * #HoverAlpha#)) ; 0.0 | 255,255,255,0 ; 0.65
Hidden=1
DynamicVariables=1
UpdateDivider=-1

[HoverSpotlight]
Meter=Shape
Group=HoverMeters
X=(#PanelX# + #HoverSpotX#)
Y=(#PanelY# + #HoverSpotY#)
Shape=Ellipse #HoverSpotR#,#HoverSpotR#,#HoverSpotR#,#HoverSpotR# | Fill RadialGradient HoverSpotGrad | StrokeWidth 0
HoverSpotGrad=0,0,0,0,#HoverSpotR#,#HoverSpotR# | #FolderGlowRGB#,(Round(135 * #HoverAlpha#)) ; 0.0 | #SelBorderRGB#,(Round(88 * #HoverAlpha#)) ; 0.42 | #SelFillRGB#,(Round(24 * #HoverAlpha#)) ; 0.75 | #SelFillRGB#,0 ; 1.0
Hidden=1
DynamicVariables=1
UpdateDivider=-1

[HoverLift]
Meter=Shape
Group=HoverMeters
X=(#PanelX# + #HoverLiftX#)
Y=(#PanelY# + #HoverLiftY#)
Shape=Ellipse (#HoverLiftW# / 2),(Max(3, Round(7 * #PopupSizeScale#))),(#HoverLiftW# / 2),(Max(3, Round(6 * #PopupSizeScale#))) | Fill RadialGradient HoverLiftGrad | StrokeWidth 0
HoverLiftGrad=0,0,0,0,(#HoverLiftW# / 2),(Max(3, Round(6 * #PopupSizeScale#))) | 0,0,0,(Round(155 * #HoverAlpha#)) ; 0.0 | 0,0,0,(Round(75 * #HoverAlpha#)) ; 0.55 | 0,0,0,0 ; 1.0
Hidden=1
DynamicVariables=1
UpdateDivider=-1

[HoverBrackets]
Meter=Shape
Group=HoverMeters
X=(#PanelX# + #HoverX#)
Y=(#PanelY# + #HoverY#)
Shape=Line (1.5 * #PopupSizeScale#),(1.5 * #PopupSizeScale#),(Max(6, 12.5 * #PopupSizeScale#)),(1.5 * #PopupSizeScale#) | StrokeWidth (Max(1.1, 1.8 * #PopupSizeScale#)) | StrokeStartCap Round | StrokeEndCap Round | Stroke Color #FolderGlowRGB#,(Round(235 * #HoverAlpha#))
Shape2=Line (1.5 * #PopupSizeScale#),(1.5 * #PopupSizeScale#),(1.5 * #PopupSizeScale#),(Max(6, 12.5 * #PopupSizeScale#)) | StrokeWidth (Max(1.1, 1.8 * #PopupSizeScale#)) | StrokeStartCap Round | StrokeEndCap Round | Stroke Color #FolderGlowRGB#,(Round(235 * #HoverAlpha#))
Shape3=Line (#HoverW# - Max(6, 12.5 * #PopupSizeScale#)),(1.5 * #PopupSizeScale#),(#HoverW# - (1.5 * #PopupSizeScale#)),(1.5 * #PopupSizeScale#) | StrokeWidth (Max(1.1, 1.8 * #PopupSizeScale#)) | StrokeStartCap Round | StrokeEndCap Round | Stroke Color #SelBorderRGB#,(Round(230 * #HoverAlpha#))
Shape4=Line (#HoverW# - (1.5 * #PopupSizeScale#)),(1.5 * #PopupSizeScale#),(#HoverW# - (1.5 * #PopupSizeScale#)),(Max(6, 12.5 * #PopupSizeScale#)) | StrokeWidth (Max(1.1, 1.8 * #PopupSizeScale#)) | StrokeStartCap Round | StrokeEndCap Round | Stroke Color #SelBorderRGB#,(Round(230 * #HoverAlpha#))
Shape5=Line (1.5 * #PopupSizeScale#),(#HoverH# - (1.5 * #PopupSizeScale#)),(Max(6, 12.5 * #PopupSizeScale#)),(#HoverH# - (1.5 * #PopupSizeScale#)) | StrokeWidth (Max(1.1, 1.8 * #PopupSizeScale#)) | StrokeStartCap Round | StrokeEndCap Round | Stroke Color #SelBorderRGB#,(Round(220 * #HoverAlpha#))
Shape6=Line (1.5 * #PopupSizeScale#),(#HoverH# - Max(6, 12.5 * #PopupSizeScale#)),(1.5 * #PopupSizeScale#),(#HoverH# - (1.5 * #PopupSizeScale#)) | StrokeWidth (Max(1.1, 1.8 * #PopupSizeScale#)) | StrokeStartCap Round | StrokeEndCap Round | Stroke Color #SelBorderRGB#,(Round(220 * #HoverAlpha#))
Shape7=Line (#HoverW# - Max(6, 12.5 * #PopupSizeScale#)),(#HoverH# - (1.5 * #PopupSizeScale#)),(#HoverW# - (1.5 * #PopupSizeScale#)),(#HoverH# - (1.5 * #PopupSizeScale#)) | StrokeWidth (Max(1.1, 1.8 * #PopupSizeScale#)) | StrokeStartCap Round | StrokeEndCap Round | Stroke Color #SelBorderRGB#,(Round(215 * #HoverAlpha#))
Shape8=Line (#HoverW# - (1.5 * #PopupSizeScale#)),(#HoverH# - Max(6, 12.5 * #PopupSizeScale#)),(#HoverW# - (1.5 * #PopupSizeScale#)),(#HoverH# - (1.5 * #PopupSizeScale#)) | StrokeWidth (Max(1.1, 1.8 * #PopupSizeScale#)) | StrokeStartCap Round | StrokeEndCap Round | Stroke Color #SelBorderRGB#,(Round(215 * #HoverAlpha#))
Hidden=1
DynamicVariables=1
UpdateDivider=-1

; Idle-only single-click selection meters (excluded from PanelContent so they skip animation ticks)
[SelectionHighlight]
Meter=Shape
Group=SelectionMeters
X=(#PanelX# + #SelX#)
Y=(#PanelY# + #SelY#)
Shape=Rectangle 0,0,#SelW#,#SelH#,(Max(4, Round(10 * #PopupSizeScale#))) | Fill Color #SelFillRGB#,36 | StrokeWidth (Max(0.8, 1.2 * #PopupSizeScale#)) | Stroke Color #SelBorderRGB#,165
Hidden=1
DynamicVariables=1
UpdateDivider=-1

[SelElevated]
Meter=Shape
Group=SelectionMeters
X=(#PanelX# + #SelX# - Max(2, Round(4 * #PopupSizeScale#)))
Y=(#PanelY# + #SelY# - Max(2, Round(3 * #PopupSizeScale#)))
Shape=Rectangle (Max(2, Round(4 * #PopupSizeScale#))),(Max(3, Round(6 * #PopupSizeScale#))),#SelW#,#SelH#,(Max(4, Round(10 * #PopupSizeScale#))) | Fill Color 0,0,0,78 | StrokeWidth (Max(1.8, 3 * #PopupSizeScale#)) | Stroke Color 0,0,0,42
Shape2=Rectangle (Max(2, Round(4 * #PopupSizeScale#))),(Max(1, Round(2 * #PopupSizeScale#))),#SelW#,#SelH#,(Max(4, Round(10 * #PopupSizeScale#))) | Fill LinearGradient SelElevFill | StrokeWidth (Max(0.8, 1.3 * #PopupSizeScale#)) | Stroke LinearGradient SelElevRim
Shape3=Rectangle (Max(3, Round(5 * #PopupSizeScale#))),(Max(2, Round(3 * #PopupSizeScale#))),(Max(0, #SelW# - (2 * Max(1, Round(1 * #PopupSizeScale#))))),(Max(0, #SelH# - (2 * Max(1, Round(1 * #PopupSizeScale#))))),(Max(3, Round(9 * #PopupSizeScale#))) | Fill Color 0,0,0,0 | StrokeWidth (Max(0.7, 1 * #PopupSizeScale#)) | Stroke LinearGradient SelElevInner
SelElevFill=135 | #SelFillRGB#,66 ; 0.0 | #FolderFillTopRGB#,130 ; 0.55 | #FolderFillBotRGB#,150 ; 1.0
SelElevRim=135 | #FolderGlowRGB#,235 ; 0.0 | #SelBorderRGB#,175 ; 0.45 | #SelBorderRGB#,75 ; 1.0
SelElevInner=135 | 255,255,255,115 ; 0.0 | 255,255,255,0 ; 0.55
Hidden=1
DynamicVariables=1
UpdateDivider=-1

[SelIconFrame]
Meter=Shape
Group=SelectionMeters
X=(#PanelX# + #SelFrameX# - Max(2, Round(3 * #PopupSizeScale#)))
Y=(#PanelY# + #SelFrameY# - Max(2, Round(3 * #PopupSizeScale#)))
Shape=Rectangle (Max(1, Round(2 * #PopupSizeScale#))),(Max(1, Round(2 * #PopupSizeScale#))),(#SelFrameS# + Max(1, Round(2 * #PopupSizeScale#))),(#SelFrameS# + Max(1, Round(2 * #PopupSizeScale#))),(Max(5, Round(13 * #PopupSizeScale#))) | Fill Color 0,0,0,0 | StrokeWidth (Max(1.4, 2.4 * #PopupSizeScale#)) | Stroke Color #SelBorderRGB#,58
Shape2=Rectangle (Max(2, Round(3 * #PopupSizeScale#))),(Max(2, Round(3 * #PopupSizeScale#))),#SelFrameS#,#SelFrameS#,(Max(5, Round(12 * #PopupSizeScale#))) | Fill LinearGradient SelFrameFill | StrokeWidth (Max(0.9, 1.4 * #PopupSizeScale#)) | Stroke LinearGradient SelFrameRim
Shape3=Rectangle (Max(2, Round(4 * #PopupSizeScale#))),(Max(2, Round(4 * #PopupSizeScale#))),(Max(0, #SelFrameS# - (2 * Max(1, Round(1 * #PopupSizeScale#))))),(Max(0, #SelFrameS# - (2 * Max(1, Round(1 * #PopupSizeScale#))))),(Max(4, Round(11 * #PopupSizeScale#))) | Fill Color 0,0,0,0 | StrokeWidth (Max(0.7, 1 * #PopupSizeScale#)) | Stroke LinearGradient SelFrameInner
SelFrameFill=135 | #SelFillRGB#,58 ; 0.0 | #FolderFillRGB#,118 ; 1.0
SelFrameRim=135 | #FolderGlowRGB#,235 ; 0.0 | #SelBorderRGB#,195 ; 0.5 | #SelBorderRGB#,110 ; 1.0
SelFrameInner=135 | 255,255,255,105 ; 0.0 | 255,255,255,0 ; 0.65
Hidden=1
DynamicVariables=1
UpdateDivider=-1

[SelFocusGlow]
Meter=Shape
Group=SelectionMeters
X=(#PanelX# + #SelSpotX#)
Y=(#PanelY# + #SelSpotY#)
Shape=Ellipse #SelSpotR#,#SelSpotR#,#SelSpotR#,#SelSpotR# | Fill RadialGradient SelFocusGrad | StrokeWidth 0
SelFocusGrad=0,0,0,0,#SelSpotR#,#SelSpotR# | #FolderGlowRGB#,155 ; 0.0 | #SelBorderRGB#,95 ; 0.45 | #SelFillRGB#,26 ; 0.78 | #SelFillRGB#,0 ; 1.0
Hidden=1
DynamicVariables=1
UpdateDivider=-1

[SelDoubleNeon]
Meter=Shape
Group=SelectionMeters
X=(#PanelX# + #SelX# - Max(3, Round(5 * #PopupSizeScale#)))
Y=(#PanelY# + #SelY# - Max(3, Round(5 * #PopupSizeScale#)))
Shape=Rectangle (1.5 * #PopupSizeScale#),(1.5 * #PopupSizeScale#),(#SelW# + Max(4, Round(7 * #PopupSizeScale#))),(#SelH# + Max(4, Round(7 * #PopupSizeScale#))),(Max(5, 13.5 * #PopupSizeScale#)) | Fill Color 0,0,0,0 | StrokeWidth (Max(1.6, 2.8 * #PopupSizeScale#)) | Stroke Color #SelBorderRGB#,58
Shape2=Rectangle (1.5 * #PopupSizeScale#),(1.5 * #PopupSizeScale#),(#SelW# + Max(4, Round(7 * #PopupSizeScale#))),(#SelH# + Max(4, Round(7 * #PopupSizeScale#))),(Max(5, 13.5 * #PopupSizeScale#)) | Fill Color 0,0,0,0 | StrokeWidth (Max(0.8, 1.25 * #PopupSizeScale#)) | Stroke LinearGradient SelNeonOuter
Shape3=Rectangle (Max(3, Round(6 * #PopupSizeScale#))),(Max(3, Round(6 * #PopupSizeScale#))),(Max(0, #SelW# - (2 * Max(1, Round(1 * #PopupSizeScale#))))),(Max(0, #SelH# - (2 * Max(1, Round(1 * #PopupSizeScale#))))),(Max(4, Round(9 * #PopupSizeScale#))) | Fill Color #SelFillRGB#,24 | StrokeWidth (Max(1.4, 2.4 * #PopupSizeScale#)) | Stroke Color #SelBorderRGB#,60
Shape4=Rectangle (Max(3, Round(6 * #PopupSizeScale#))),(Max(3, Round(6 * #PopupSizeScale#))),(Max(0, #SelW# - (2 * Max(1, Round(1 * #PopupSizeScale#))))),(Max(0, #SelH# - (2 * Max(1, Round(1 * #PopupSizeScale#))))),(Max(4, Round(9 * #PopupSizeScale#))) | Fill Color 0,0,0,0 | StrokeWidth (Max(0.8, 1.25 * #PopupSizeScale#)) | Stroke LinearGradient SelNeonInner
SelNeonOuter=135 | #SelBorderRGB#,245 ; 0.0 | #FolderGlowRGB#,215 ; 0.5 | #SelBorderRGB#,235 ; 1.0
SelNeonInner=135 | #FolderGlowRGB#,250 ; 0.0 | #SelBorderRGB#,225 ; 0.5 | #FolderGlowRGB#,215 ; 1.0
Hidden=1
DynamicVariables=1
UpdateDivider=-1

[SelFinderPill]
Meter=Shape
Group=SelectionMeters
X=(#PanelX# + #SelX#)
Y=(#PanelY# + #SelY#)
Shape=Ellipse (#SelW# / 2),#SelHaloCY#,#SelHaloR#,#SelHaloR# | Fill RadialGradient SelFinderHalo | StrokeWidth 0
Shape2=Rectangle ((#SelW# - #SelPillW#) / 2),#SelPillY#,#SelPillW#,#SelPillH#,(Max(3, Round(8 * #PopupSizeScale#))) | Fill LinearGradient SelFinderFill | StrokeWidth (Max(0.7, 1 * #PopupSizeScale#)) | Stroke Color #FolderGlowRGB#,165
SelFinderHalo=0,0,0,0,#SelHaloR#,#SelHaloR# | #FolderGlowRGB#,90 ; 0.0 | #SelBorderRGB#,35 ; 0.55 | #SelBorderRGB#,0 ; 1.0
SelFinderFill=180 | #SelPillTopRGB#,242 ; 0.0 | #SelPillBotRGB#,248 ; 1.0
Hidden=1
DynamicVariables=1
UpdateDivider=-1

[PanelTitle]
Meter=String
Group=PanelContent
X=(#PanelX# + Round(16 * #PopupSizeScale#))
Y=(#PanelY# + Round(14 * #PopupSizeScale#))
W=(#PanelWidth# - Round(60 * #PopupSizeScale#))
H=(Max(18, Round(24 * #PopupSizeScale#)))
Text=#FolderName#
FontFace=Segoe UI Variable Text
FontSize=(Max(8, Round(12 * #PopupSizeScale#)))
FontWeight=700
FontColor=245,247,255,#AnimAlpha#
AntiAlias=1
Hidden=1
DynamicVariables=1
TransformationMatrix=#PanelMatrix#

[PanelClose]
Meter=String
Group=PanelContent
X=(#PanelX# + #PanelWidth# - Round(24 * #PopupSizeScale#))
Y=(#PanelY# + Round(12 * #PopupSizeScale#))
W=(Max(18, Round(24 * #PopupSizeScale#)))
H=(Max(18, Round(24 * #PopupSizeScale#)))
Text=[\x00D7]
FontFace=Segoe UI
FontSize=(Max(9, Round(14 * #PopupSizeScale#)))
FontColor=175,185,205,#AnimAlpha#
StringAlign=Center
AntiAlias=1
Hidden=1
MouseActionCursorName=HAND
LeftMouseUpAction=[!CommandMeasure MeasureToggle "ClosePanel()"]
DynamicVariables=1
TransformationMatrix=#PanelMatrix#

; --- OVERFLOW PAGINATION CONTROLS (SHOWN ONLY WHEN SHORTCUTS EXCEED MONITOR HEIGHT) ---
[PanelPageBar]
Meter=Shape
Group=PagerMeters
X=(#PanelX# + Floor(#PanelWidth# / 2) - Floor(#PagerBarW# / 2))
Y=(#PanelY# + #PagerY# - Floor(#PagerBarH# / 2))
Shape=Rectangle 0,0,#PagerBarW#,#PagerBarH#,#PagerBarR# | Fill Color 255,255,255,(Round(18 * #AnimAlpha# / 255)) | StrokeWidth (Max(0.7, 1 * #PopupSizeScale#)) | Stroke Color #PopupBorderRGB#,(Round(48 * #AnimAlpha# / 255))
Hidden=1
DynamicVariables=1
LeftMouseUpAction=[!CommandMeasure MeasureToggle "ClearSelection()"]
MouseScrollUpAction=[!CommandMeasure MeasureToggle "PrevPage()"]
MouseScrollDownAction=[!CommandMeasure MeasureToggle "NextPage()"]
TransformationMatrix=#PanelMatrix#

[PanelPagePrev]
Meter=String
Group=PagerMeters
X=(#PanelX# + Floor(#PanelWidth# / 2) - Round(40 * #PopupSizeScale#))
Y=(#PanelY# + #PagerY#)
W=(Max(24, Round(28 * #PopupSizeScale#)))
H=(Max(18, Round(22 * #PopupSizeScale#)))
Text=[\x2039]
FontFace=Segoe UI
FontSize=(Max(10, Round(14 * #PopupSizeScale#)))
FontWeight=700
FontColor=235,240,252,(Round(#PagerPrevAlpha# * #AnimAlpha# / 255))
StringAlign=CenterCenter
AntiAlias=1
Hidden=1
DynamicVariables=1
MouseActionCursorName=HAND
LeftMouseUpAction=[!CommandMeasure MeasureToggle "PrevPage()"]
MouseScrollUpAction=[!CommandMeasure MeasureToggle "PrevPage()"]
MouseScrollDownAction=[!CommandMeasure MeasureToggle "NextPage()"]
TransformationMatrix=#PanelMatrix#

[PanelPageIndicator]
Meter=String
Group=PagerMeters
X=(#PanelX# + Floor(#PanelWidth# / 2))
Y=(#PanelY# + #PagerY#)
W=(Max(44, Round(56 * #PopupSizeScale#)))
H=(Max(18, Round(22 * #PopupSizeScale#)))
Text=#PageText#
FontFace=Segoe UI Variable Text
FontSize=(Max(8, Round(9.5 * #PopupSizeScale#)))
FontWeight=600
FontColor=220,228,245,(Round(225 * #AnimAlpha# / 255))
StringAlign=CenterCenter
AntiAlias=1
Hidden=1
DynamicVariables=1
MouseScrollUpAction=[!CommandMeasure MeasureToggle "PrevPage()"]
MouseScrollDownAction=[!CommandMeasure MeasureToggle "NextPage()"]
TransformationMatrix=#PanelMatrix#

[PanelPageNext]
Meter=String
Group=PagerMeters
X=(#PanelX# + Floor(#PanelWidth# / 2) + Round(40 * #PopupSizeScale#))
Y=(#PanelY# + #PagerY#)
W=(Max(24, Round(28 * #PopupSizeScale#)))
H=(Max(18, Round(22 * #PopupSizeScale#)))
Text=[\x203A]
FontFace=Segoe UI
FontSize=(Max(10, Round(14 * #PopupSizeScale#)))
FontWeight=700
FontColor=235,240,252,(Round(#PagerNextAlpha# * #AnimAlpha# / 255))
StringAlign=CenterCenter
AntiAlias=1
Hidden=1
DynamicVariables=1
MouseActionCursorName=HAND
LeftMouseUpAction=[!CommandMeasure MeasureToggle "NextPage()"]
MouseScrollUpAction=[!CommandMeasure MeasureToggle "PrevPage()"]
MouseScrollDownAction=[!CommandMeasure MeasureToggle "NextPage()"]
TransformationMatrix=#PanelMatrix#
