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
