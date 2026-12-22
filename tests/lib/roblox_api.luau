--!strict
-- Written by tools/roblox_api.py: do not edit by hand. What Roblox's own
-- classes and enums have, from @rbxts/types 1.0.966 (MIT). props can be set,
-- ro can only be read, old is deprecated, new is what Instance.new takes;
-- a type is an Enum, a value type, a class ("?" when it may be nil) or any.
local Api = { classes = {} :: { [string]: any }, enums = {} :: { [string]: any } }

Api.classes.AnalyticsService = {
	base = "Instance",
	methods = "FireCustomEvent FireEvent FireInGameEconomyEvent FireLogEvent FirePlayerProgressionEvent GetDurationLoggerTimestamp GetPlayerSegmentsAsync LogCustomEvent LogEconomyEvent LogFunnelStepEvent LogJourneyEvent LogOnboardingFunnelStepEvent LogProgressionCompleteEvent LogProgressionEvent LogProgressionFailEvent LogProgressionStartEvent",
	old = "FireCustomEvent FireEvent FireInGameEconomyEvent FireLogEvent FirePlayerProgressionEvent",
}
Api.classes.Atmosphere = {
	base = "Instance",
	new = true,
	props = "Color:Color3 Decay:Color3 Density:number Glare:number Haze:number Offset:number StartDistance:number",
}
Api.classes.Attachment = {
	base = "Instance",
	new = true,
	props = "Axis:Vector3 CFrame:CFrame Orientation:Vector3 Position:Vector3 Rotation:Vector3 SecondaryAxis:Vector3 Visible:boolean WorldAxis:Vector3 WorldCFrame:CFrame WorldOrientation:Vector3 WorldPosition:Vector3 WorldSecondaryAxis:Vector3",
	ro = "WorldRotation:Vector3",
	methods = "GetAxis GetConstraints GetSecondaryAxis SetAxis SetSecondaryAxis",
	old = "GetAxis GetSecondaryAxis Rotation SetAxis SetSecondaryAxis WorldRotation",
}
Api.classes.AudioDeviceOutput = {
	base = "Instance",
	new = true,
	props = "Player:Player?",
	methods = "GetConnectedWires GetInputPins GetOutputPins",
	events = "WiringChanged",
}
Api.classes.AudioEmitter = {
	base = "Instance",
	new = true,
	props = "AcousticSimulationEnabled:boolean AudioInteractionGroup:string DiffractionEnabled:Enum.SimulationMode DistanceAttenuationBounds:NumberRange DistanceAttenuationMode:Enum.DistanceAttenuationMode OcclusionEnabled:Enum.SimulationMode PositionInstance:Instance? PositionType:Enum.EmitterPositionType ReverbEnabled:Enum.SimulationMode SimulationFidelity:Enum.AudioSimulationFidelity",
	methods = "GetAngleAttenuation GetAudibilityFor GetConnectedWires GetDistanceAttenuation GetInputPins GetInteractingListeners GetOutputPins GetWorldCFrame SetAngleAttenuation SetDistanceAttenuation",
	events = "WiringChanged",
	old = "SimulationFidelity",
}
Api.classes.AudioListener = {
	base = "Instance",
	new = true,
	props = "AcousticSimulationEnabled:boolean AudioInteractionGroup:string DiffractionEnabled:Enum.SimulationMode OcclusionEnabled:Enum.SimulationMode PositionInstance:Instance? PositionType:Enum.ListenerPositionType ReverbEnabled:Enum.SimulationMode SimulationFidelity:Enum.AudioSimulationFidelity",
	methods = "GetAngleAttenuation GetAudibilityFor GetConnectedWires GetDistanceAttenuation GetInputPins GetInteractingEmitters GetOutputPins GetWorldCFrame SetAngleAttenuation SetDistanceAttenuation",
	events = "WiringChanged",
	old = "SimulationFidelity",
}
Api.classes.AudioPlayer = {
	base = "Instance",
	new = true,
	props = "Asset:any AssetId:string AudioContent:any AutoLoad:boolean AutoPlay:boolean LoopRegion:NumberRange Looping:boolean PlaybackRegion:NumberRange PlaybackSpeed:number TimePosition:number Volume:number",
	ro = "IsReady:boolean TimeLength:number",
	methods = "Cancel GetConnectedWires GetInputPins GetOutputPins GetWaveformAsync Play Stop",
	events = "Ended Looped WiringChanged",
	old = "AssetId",
}
Api.classes.BasePart = {
	base = "PVInstance",
	props = "Anchored:boolean AssemblyAngularVelocity:Vector3 AssemblyLinearVelocity:Vector3 AudioCanCollide:boolean BackParamA:number BackParamB:number BackSurface:Enum.SurfaceType BackSurfaceInput:Enum.InputType BottomParamA:number BottomParamB:number BottomSurface:Enum.SurfaceType BottomSurfaceInput:Enum.InputType BrickColor:BrickColor CFrame:CFrame CanCollide:boolean CanQuery:boolean CanTouch:boolean CastShadow:boolean CollisionGroup:string CollisionGroupId:number Color:Color3 CustomPhysicalProperties:any Elasticity:number EnableFluidForces:boolean Friction:number FrontParamA:number FrontParamB:number FrontSurface:Enum.SurfaceType FrontSurfaceInput:Enum.InputType LeftParamA:number LeftParamB:number LeftSurface:Enum.SurfaceType LeftSurfaceInput:Enum.InputType LocalTransparencyModifier:number Locked:boolean Massless:boolean Material:Enum.Material MaterialVariant:string Orientation:Vector3 PivotOffset:CFrame Position:Vector3 Reflectance:number RightParamA:number RightParamB:number RightSurface:Enum.SurfaceType RightSurfaceInput:Enum.InputType RootPriority:number RotVelocity:Vector3 Rotation:Vector3 Size:Vector3 TopParamA:number TopParamB:number TopSurface:Enum.SurfaceType TopSurfaceInput:Enum.InputType Transparency:number Velocity:Vector3",
	ro = "AssemblyCenterOfMass:Vector3 AssemblyMass:number AssemblyRootPart:BasePart? CenterOfMass:Vector3 CurrentPhysicalProperties:any ExtentsCFrame:CFrame ExtentsSize:Vector3 Mass:number ReceiveAge:number ResizeIncrement:number ResizeableFaces:any SpecificGravity:number",
	methods = "AngularAccelerationToTorque ApplyAngularImpulse ApplyImpulse ApplyImpulseAtPosition BindToCollisionSummaries BreakJoints CanCollideWith CanSetNetworkOwnership GetClosestPointOnSurface GetConnectedParts GetJoints GetMass GetNetworkOwner GetNetworkOwnershipAuto GetNoCollisionConstraints GetRenderCFrame GetRootPart GetTouchingParts GetVelocityAtPosition IntersectAsync IsGrounded MakeJoints Resize SetNetworkOwner SetNetworkOwnershipAuto SubtractAsync TorqueToAngularAcceleration UnionAsync",
	events = "LocalSimulationTouched OutfitChanged StoppedTouching TouchEnded Touched",
	old = "BackParamA BackParamB BackSurfaceInput BottomParamA BottomParamB BottomSurfaceInput BreakJoints CollisionGroupId Elasticity Friction FrontParamA FrontParamB FrontSurfaceInput GetRenderCFrame GetRootPart LeftParamA LeftParamB LeftSurfaceInput LocalSimulationTouched MakeJoints OutfitChanged RightParamA RightParamB RightSurfaceInput RotVelocity SpecificGravity StoppedTouching TopParamA TopParamB TopSurfaceInput Velocity",
}
Api.classes.BasePlayerGui = {
	base = "Instance",
	methods = "GetGuiObjectsAtPosition",
}
Api.classes.BaseRemoteEvent = {
	base = "Instance",
}
Api.classes.BaseScript = {
	base = "LuaSourceContainer",
	props = "Disabled:boolean Enabled:boolean LinkedSource:any RunContext:Enum.RunContext",
	old = "LinkedSource",
}
Api.classes.Beam = {
	base = "Instance",
	new = true,
	props = "Attachment0:Attachment? Attachment1:Attachment? Brightness:number Color:ColorSequence CurveSize0:number CurveSize1:number Enabled:boolean FaceCamera:boolean LightEmission:number LightInfluence:number LocalTransparencyModifier:number Segments:number Texture:any TextureContent:any TextureLength:number TextureMode:Enum.TextureMode TextureSpeed:number Transparency:NumberSequence Width0:number Width1:number ZOffset:number",
	methods = "SetTextureOffset",
}
Api.classes.BillboardGui = {
	base = "LayerCollector",
	new = true,
	props = "Active:boolean Adornee:any AlwaysOnTop:boolean Brightness:number ClipsDescendants:boolean DistanceLowerLimit:number DistanceStep:number DistanceUpperLimit:number ExtentsOffset:Vector3 ExtentsOffsetWorldSpace:Vector3 LightInfluence:number MaxDistance:number PlayerToHideFrom:Player? Size:UDim2 SizeOffset:Vector2 StudsOffset:Vector3 StudsOffsetWorldSpace:Vector3",
	ro = "CurrentDistance:number",
	old = "DistanceLowerLimit DistanceUpperLimit",
}
Api.classes.BloomEffect = {
	base = "PostEffect",
	new = true,
	props = "Intensity:number Size:number Threshold:number",
}
Api.classes.BlurEffect = {
	base = "PostEffect",
	new = true,
	props = "Size:number",
}
Api.classes.Bone = {
	base = "Attachment",
	new = true,
	props = "Transform:CFrame",
	ro = "TransformedCFrame:CFrame TransformedWorldCFrame:CFrame",
}
Api.classes.Camera = {
	base = "PVInstance",
	new = true,
	props = "CFrame:CFrame CameraSubject:any CameraType:Enum.CameraType CoordinateFrame:CFrame DiagonalFieldOfView:number FieldOfView:number FieldOfViewMode:Enum.FieldOfViewMode Focus:CFrame HeadLocked:boolean HeadScale:number MaxAxisFieldOfView:number OrthographicMode:Enum.OrthographicMode OrthographicSize:number ProjectionType:Enum.ProjectionType VRTiltAndRollEnabled:boolean ViewStretch:number",
	ro = "NearPlaneZ:number ViewportSize:Vector2",
	methods = "GetLargestCutoffDistance GetPanSpeed GetPartsObscuringTarget GetRenderCFrame GetRoll GetTiltSpeed Interpolate PanUnits ScreenPointToRay SetCameraPanMode SetRoll TiltUnits ViewportPointToRay WorldToScreenPoint WorldToViewportPoint ZoomToExtents",
	events = "InterpolationFinished",
	old = "CoordinateFrame GetLargestCutoffDistance GetPanSpeed GetTiltSpeed Interpolate PanUnits SetCameraPanMode TiltUnits",
}
Api.classes.Clouds = {
	base = "Instance",
	new = true,
	props = "Color:Color3 Cover:number Density:number Enabled:boolean",
}
Api.classes.ColorCorrectionEffect = {
	base = "PostEffect",
	new = true,
	props = "Brightness:number ColorLutContent:any ColorLutIntensity:number Contrast:number Saturation:number TintColor:Color3",
}
Api.classes.ConfigService = {
	base = "Instance",
	methods = "ClearTestingValue GetConfigAsync GetConfigForPlayerAsync SetTestingValue",
}
Api.classes.ConfigSnapshot = {
	base = "RBXObject",
	ro = "Error:Enum.ConfigSnapshotErrorState Outdated:boolean",
	methods = "GetValue GetValueChangedSignal Refresh",
	events = "UpdateAvailable",
}
Api.classes.ContentProvider = {
	base = "Instance",
	ro = "BaseUrl:string RequestQueueSize:number",
	methods = "GetAssetFetchStatus GetAssetFetchStatusChangedSignal ListEncryptedAssets Preload PreloadAsync RegisterDefaultEncryptionKey RegisterDefaultSessionKey RegisterEncryptedAsset RegisterSessionEncryptedAsset UnregisterDefaultEncryptionKey UnregisterEncryptedAsset",
	events = "AssetFetchFailed",
	old = "Preload",
}
Api.classes.ContextActionService = {
	base = "Instance",
	methods = "BindAction BindActionAtPriority BindActionToInputTypes BindActivate GetAllBoundActionInfo GetBoundActionInfo GetButton GetCurrentLocalToolIcon SetDescription SetImage SetPosition SetTitle UnbindAction UnbindActivate UnbindAllActions",
	events = "LocalToolEquipped LocalToolUnequipped",
	old = "BindActionToInputTypes",
}
Api.classes.DataModel = {
	base = "ServiceProvider",
	ro = "CreatorId:number CreatorType:Enum.CreatorType GameId:number GearGenreSetting:Enum.GearGenreSetting Genre:Enum.Genre JobId:string MatchmakingType:Enum.MatchmakingType PlaceId:number PlaceVersion:number PrivateServerId:string PrivateServerOwnerId:number RunService:RunService? ServerRegion:string VIPServerId:string VIPServerOwnerId:number Workspace:Workspace",
	methods = "BindToClose FindService GetMessage GetRemoteBuildMode GetService IsGearTypeAllowed IsLoaded OnClose SavePlace",
	events = "AllowedGearTypeChanged ClientMemoryPressureChanged GraphicsQualityChangeRequest ItemChanged Loaded ServerLifecycleChanged ServerLowMemoryWarning ServerRestartScheduled",
	old = "AllowedGearTypeChanged GearGenreSetting GetMessage GetRemoteBuildMode IsGearTypeAllowed ItemChanged OnClose SavePlace VIPServerId VIPServerOwnerId",
}
Api.classes.DataModelMesh = {
	base = "Instance",
	props = "Offset:Vector3 Scale:Vector3 VertexColor:Vector3",
}
Api.classes.DataStore = {
	base = "GlobalDataStore",
	methods = "GetAsync GetVersionAsync GetVersionAtTimeAsync IncrementAsync ListKeysAsync ListVersionsAsync RemoveAsync RemoveVersionAsync SetAsync UpdateAsync",
	old = "RemoveVersionAsync",
}
Api.classes.DataStoreService = {
	base = "Instance",
	methods = "GetDataStore GetGlobalDataStore GetOrderedDataStore GetRequestBudgetForRequestType ListDataStoresAsync SetRateLimitForRequestType",
}
Api.classes.Debris = {
	base = "Instance",
	methods = "AddItem",
}
Api.classes.DepthOfFieldEffect = {
	base = "PostEffect",
	new = true,
	props = "FarIntensity:number FocusDistance:number InFocusRadius:number NearIntensity:number",
}
Api.classes.ExperienceInviteOptions = {
	base = "Instance",
	new = true,
	props = "InviteMessageId:string InviteUser:number LaunchData:string PromptMessage:string",
}
Api.classes.FileMesh = {
	base = "DataModelMesh",
	new = true,
	props = "MeshContent:any MeshId:any TextureContent:any TextureId:any",
}
Api.classes.Fire = {
	base = "Instance",
	new = true,
	props = "Color:Color3 Enabled:boolean Heat:number LocalTransparencyModifier:number SecondaryColor:Color3 Size:number TimeScale:number",
}
Api.classes.Folder = {
	base = "Instance",
	new = true,
	props = "ExplorerIconContent:any IconTint:Color3",
}
Api.classes.FormFactorPart = {
	base = "BasePart",
	props = "FormFactor:Enum.FormFactor",
	old = "FormFactor",
}
Api.classes.Frame = {
	base = "GuiObject",
	new = true,
	props = "Style:Enum.FrameStyle",
}
Api.classes.GlobalDataStore = {
	base = "Instance",
	ro = "GetAsync:any IncrementAsync:any RemoveAsync:any SetAsync:any UpdateAsync:any",
	methods = "BatchGetAsync OnUpdate",
	old = "OnUpdate",
}
Api.classes.GuiBase = {
	base = "Instance",
}
Api.classes.GuiBase2d = {
	base = "GuiBase",
	props = "AutoLocalize:boolean Localize:boolean RootLocalizationTable:LocalizationTable? SelectionBehaviorDown:Enum.SelectionBehavior SelectionBehaviorLeft:Enum.SelectionBehavior SelectionBehaviorRight:Enum.SelectionBehavior SelectionBehaviorUp:Enum.SelectionBehavior SelectionGroup:boolean",
	ro = "AbsolutePosition:Vector2 AbsoluteRotation:number AbsoluteSize:Vector2",
	events = "SelectionChanged",
	old = "Localize",
}
Api.classes.GuiButton = {
	base = "GuiObject",
	props = "AutoButtonColor:boolean HoverHapticEffect:HapticEffect? Modal:boolean PressHapticEffect:HapticEffect? Selected:boolean Style:Enum.ButtonStyle",
	events = "Activated MouseButton1Click MouseButton1Down MouseButton1Up MouseButton2Click MouseButton2Down MouseButton2Up SecondaryActivated",
}
Api.classes.GuiLabel = {
	base = "GuiObject",
}
Api.classes.GuiObject = {
	base = "GuiBase2d",
	props = "Active:boolean AnchorPoint:Vector2 AutomaticSize:Enum.AutomaticSize BackgroundColor3:Color3 BackgroundColor:BrickColor BackgroundTransparency:number BorderColor3:Color3 BorderColor:BrickColor BorderMode:Enum.BorderMode BorderSizePixel:number ClipsDescendants:boolean Draggable:boolean InputSink:Enum.InputSink Interactable:boolean LayoutOrder:number NextSelectionDown:GuiObject? NextSelectionLeft:GuiObject? NextSelectionRight:GuiObject? NextSelectionUp:GuiObject? Position:UDim2 Rotation:number Selectable:boolean SelectionImageObject:GuiObject? SelectionOrder:number Size:UDim2 SizeConstraint:Enum.SizeConstraint Transparency:number Visible:boolean ZIndex:number",
	ro = "GuiState:Enum.GuiState",
	methods = "TweenPosition TweenSize TweenSizeAndPosition",
	events = "DragBegin DragStopped InputBegan InputChanged InputEnded MouseEnter MouseLeave MouseMoved MouseWheelBackward MouseWheelForward SelectionGained SelectionLost TouchLongPress TouchPan TouchPinch TouchRotate TouchSwipe TouchTap",
	old = "BackgroundColor BorderColor DragBegin DragStopped Draggable Transparency TweenPosition TweenSize TweenSizeAndPosition",
}
Api.classes.GuiService = {
	base = "Instance",
	props = "AutoSelectGuiEnabled:boolean CoreGuiNavigationEnabled:boolean GuiNavigationEnabled:boolean SelectedObject:GuiObject? TouchControlsEnabled:boolean",
	ro = "IsModalDialog:boolean IsWindows:boolean MenuIsOpen:boolean PreferredTextSize:Enum.PreferredTextSize PreferredTransparency:number ReducedMotionEnabled:boolean TopbarInset:Rect ViewportDisplaySize:Enum.DisplaySize",
	methods = "AddSelectionParent AddSelectionTuple CloseInspectMenu DismissNotification GetEmotesMenuOpen GetGameplayPausedNotificationEnabled GetGuiInset GetInsetArea GetInspectMenuEnabled InspectPlayerFromHumanoidDescription InspectPlayerFromUserId IsTenFootInterface RemoveSelectionGroup Select SendNotification SetEmotesMenuOpen SetGameplayPausedNotificationEnabled SetInspectMenuEnabled",
	events = "MenuClosed MenuOpened",
	old = "AddSelectionParent AddSelectionTuple IsModalDialog IsWindows RemoveSelectionGroup",
}
Api.classes.HapticService = {
	base = "Instance",
	methods = "GetMotor IsMotorSupported IsVibrationSupported SetMotor",
}
Api.classes.HttpService = {
	base = "Instance",
	methods = "CreateWebStreamClient GenerateGUID GetAsync GetSecret JSONDecode JSONEncode PostAsync RequestAccessTokenScopesAsync RequestAsync UrlEncode",
}
Api.classes.InputObject = {
	base = "Instance",
	props = "Delta:Vector3 KeyCode:Enum.KeyCode Position:Vector3 UserInputState:Enum.UserInputState UserInputType:Enum.UserInputType",
	methods = "IsModifierKeyDown",
}
Api.classes.Instance = {
	base = "RBXObject",
	props = "Archivable:boolean Capabilities:any Name:string Parent:Instance? Sandboxed:boolean",
	ro = "ClassName:string",
	methods = "AddTag ClearAllChildren Clone Destroy FindFirstAncestor FindFirstAncestorOfClass FindFirstAncestorWhichIsA FindFirstChild FindFirstChildOfClass FindFirstChildWhichIsA FindFirstDescendant GetActor GetAttribute GetAttributeChangedSignal GetAttributes GetChildren GetDescendants GetFullName GetStyled GetStyledPropertyChangedSignal GetTags HasTag IsAncestorOf IsDescendantOf IsPropertyModified QueryDescendants RemoveTag ResetPropertyToDefault SetAttribute WaitForChild",
	events = "AncestryChanged AttributeChanged ChildAdded ChildRemoved DescendantAdded DescendantRemoving Destroying StyledPropertiesChanged",
}
Api.classes.IntValue = {
	base = "ValueBase",
	new = true,
	props = "Value:number",
	events = "Changed",
}
Api.classes.LayerCollector = {
	base = "GuiBase2d",
	props = "Enabled:boolean InputSinkEnabled:Enum.RolloutState ResetOnSpawn:boolean ZIndexBehavior:Enum.ZIndexBehavior",
	methods = "GetGuiObjectsAtPosition",
}
Api.classes.Light = {
	base = "Instance",
	props = "Brightness:number Color:Color3 Enabled:boolean Shadows:boolean",
}
Api.classes.Lighting = {
	base = "Instance",
	props = "Ambient:Color3 AmbientOcclusionIntensity:number Brightness:number ClockTime:number ColorShift_Bottom:Color3 ColorShift_Top:Color3 EnvironmentDiffuseScale:number EnvironmentSpecularScale:number ExposureCompensation:number FogColor:Color3 FogEnd:number FogStart:number GeographicLatitude:number GlobalShadows:boolean LightAttenuationMode:Enum.LightAttenuationMode LightingStyle:Enum.LightingStyle OutdoorAmbient:Color3 Outlines:boolean PrioritizeLightingQuality:boolean ShadowColor:Color3 ShadowSoftness:number TimeOfDay:string",
	methods = "GetMinutesAfterMidnight GetMoonDirection GetMoonPhase GetSunDirection SetMinutesAfterMidnight",
	events = "LightingChanged",
	old = "Outlines ShadowColor",
}
Api.classes.LocalScript = {
	base = "Script",
	new = true,
}
Api.classes.LuaSourceContainer = {
	base = "Instance",
}
Api.classes.MarketplaceService = {
	base = "Instance",
	methods = "BindReceiptHandler CanUsersTransferRobuxAsync GetDeveloperProductsAsync GetPassOwnershipAsync GetProductInfo GetProductInfoAsync GetRobloxSubscriptionDetailsAsync GetSubscriptionProductInfoAsync GetUserSubscriptionDetailsAsync GetUserSubscriptionPaymentHistoryAsync GetUserSubscriptionStatusAsync GetUsersPriceLevelsAsync OpenShop PlayerOwnsAsset PlayerOwnsAssetAsync PlayerOwnsBundle PlayerOwnsBundleAsync ProcessReceipt PromptBulkPurchase PromptBundlePurchase PromptCancelSubscription PromptGamePassPurchase PromptPremiumPurchase PromptProductPurchase PromptPurchase PromptRobloxSubscriptionPurchase PromptRobuxTransferAsync PromptSubscriptionPurchase PromptVIPServerPurchase RankProductsAsync RecommendTopProductsAsync UserOwnsGamePassAsync",
	events = "PromptBulkPurchaseFinished PromptBundlePurchaseFinished PromptGamePassPurchaseFinished PromptPremiumPurchaseFinished PromptProductPurchaseFinished PromptPurchaseFinished PromptRobloxSubscriptionPurchaseFinished PromptSubscriptionPurchaseFinished",
	old = "GetProductInfo PlayerOwnsAsset PlayerOwnsBundle PromptPremiumPurchase",
}
Api.classes.Model = {
	base = "PVInstance",
	new = true,
	props = "ExplorerIconContent:any LevelOfDetail:Enum.ModelLevelOfDetail ModelStreamingMode:Enum.ModelStreamingMode PrimaryPart:BasePart? WorldPivot:CFrame",
	methods = "AddPersistentPlayer BreakJoints GetBoundingBox GetExtentsSize GetModelCFrame GetModelSize GetPersistentPlayers GetPrimaryPartCFrame GetScale MakeJoints MoveTo RemovePersistentPlayer ResetOrientationToIdentity ScaleTo SetIdentityOrientation SetPrimaryPartCFrame TranslateBy",
	old = "BreakJoints GetModelCFrame GetModelSize GetPrimaryPartCFrame MakeJoints ResetOrientationToIdentity SetIdentityOrientation SetPrimaryPartCFrame",
}
Api.classes.ModuleScript = {
	base = "LuaSourceContainer",
	new = true,
	props = "LinkedSource:any Source:any",
	old = "LinkedSource",
}
Api.classes.PVInstance = {
	base = "Instance",
	methods = "GetPivot PivotTo",
}
Api.classes.Pages = {
	base = "Instance",
	ro = "IsFinished:boolean",
	methods = "AdvanceToNextPageAsync GetCurrentPage",
}
Api.classes.Part = {
	base = "FormFactorPart",
	new = true,
	props = "Shape:Enum.PartType",
}
Api.classes.ParticleEmitter = {
	base = "Instance",
	new = true,
	props = "Acceleration:Vector3 AlphaErosion:NumberSequence BaseWarpStrength:NumberSequence Brightness:number Color:ColorSequence DetailContent:any DetailEnabled:boolean DetailRotSpeed:NumberRange DetailRotation:NumberRange DetailScrollSpeedX:NumberSequence DetailScrollSpeedY:NumberSequence DetailSize:NumberSequence DetailSquash:NumberSequence DetailWarpStrength:NumberSequence Drag:number EmissionDirection:Enum.NormalId Enabled:boolean FlipbookBlendFrames:boolean FlipbookFramerate:NumberRange FlipbookIncompatible:string FlipbookLayout:Enum.ParticleFlipbookLayout FlipbookMode:Enum.ParticleFlipbookMode FlipbookSizeX:number FlipbookSizeY:number FlipbookStartRandom:boolean Lifetime:NumberRange LightEmission:number LightInfluence:number LocalTransparencyModifier:number LockedToPart:boolean Orientation:Enum.ParticleOrientation Rate:number RotSpeed:NumberRange Rotation:NumberRange Shape:Enum.ParticleEmitterShape ShapeInOut:Enum.ParticleEmitterShapeInOut ShapePartial:number ShapeStyle:Enum.ParticleEmitterShapeStyle Size:NumberSequence Speed:NumberRange SpreadAngle:Vector2 Squash:NumberSequence Texture:any TextureContent:any TimeScale:number Transparency:NumberSequence VelocityInheritance:number VelocitySpread:number WarpContent:any WarpEnabled:boolean WarpRotSpeed:NumberRange WarpRotation:NumberRange WarpScrollSpeedX:NumberSequence WarpScrollSpeedY:NumberSequence WarpSize:NumberSequence WarpSquash:NumberSequence WindAffectsDrag:boolean ZOffset:number",
	methods = "Clear Emit",
	events = "OnClearRequested OnEmitRequested",
	old = "VelocitySpread",
}
Api.classes.Path = {
	base = "Instance",
	ro = "Status:Enum.PathStatus",
	methods = "CheckOcclusionAsync ComputeAsync GetPointCoordinates GetWaypoints",
	events = "Blocked Unblocked",
	old = "GetPointCoordinates",
}
Api.classes.Player = {
	base = "Instance",
	props = "AutoJumpEnabled:boolean CameraMaxZoomDistance:number CameraMinZoomDistance:number CameraMode:Enum.CameraMode CanLoadCharacterAppearance:boolean Character:Model? CharacterAppearance:string CharacterAppearanceId:number DevCameraOcclusionMode:Enum.DevCameraOcclusionMode DevComputerCameraMode:Enum.DevComputerCameraMovementMode DevComputerMovementMode:Enum.DevComputerMovementMode DevEnableMouseLock:boolean DevTouchCameraMode:Enum.DevTouchCameraMovementMode DevTouchMovementMode:Enum.DevTouchMovementMode DisplayName:string FrustumStreaming:Enum.FrustumStreamingMode HasVerifiedBadge:boolean HealthDisplayDistance:number NameDisplayDistance:number Neutral:boolean ReplicationFocus:BasePart? RespawnLocation:SpawnLocation? Team:Team? TeamColor:BrickColor",
	ro = "AccountAge:number DataComplexity:number DataReady:boolean DeviceTrustLevel:Enum.PlayerDeviceTrustLevel FollowUserId:number LocaleId:string MembershipType:Enum.MembershipType Name:string UserId:number",
	methods = "AddReplicationFocus ClearCachedAvatarAppearance ClearCharacterAppearance DistanceFromCharacter GetCameraState GetFriendsInServerAsync GetFriendsInUniverseAsync GetFriendsOnline GetFriendsOnlineAsync GetFriendsWhoPlayedAsync GetJoinData GetMouse GetNetworkPing GetRankInGroup GetRankInGroupAsync GetRoleInGroup GetRoleInGroupAsync HasAppearanceLoaded IsBestFriendsWith IsFriendsWith IsFriendsWithAsync IsInGroup IsInGroupAsync IsVerified Kick LoadBoolean LoadCharacter LoadCharacterAppearance LoadCharacterAsync LoadCharacterWithAvatarRulesAsync LoadCharacterWithHumanoidDescription LoadCharacterWithHumanoidDescriptionAsync LoadInstance LoadNumber LoadString Move PromptAgeCheck RemoveReplicationFocus RequestStreamAroundAsync SaveBoolean SaveInstance SaveNumber SaveString WaitForDataReady",
	events = "CharacterAdded CharacterAppearanceLoaded CharacterRemoving Chatted EmotesLoaded Idled OnTeleport",
	old = "CharacterAppearance DataComplexity DataReady GetFriendsOnline GetRankInGroup GetRankInGroupAsync GetRoleInGroup GetRoleInGroupAsync IsBestFriendsWith IsFriendsWith IsInGroup LoadBoolean LoadCharacter LoadCharacterAppearance LoadCharacterWithHumanoidDescription LoadInstance LoadNumber LoadString SaveBoolean SaveInstance SaveNumber SaveString WaitForDataReady",
}
Api.classes.PlayerGui = {
	base = "BasePlayerGui",
	props = "ScreenOrientation:Enum.ScreenOrientation SelectionImageObject:GuiObject?",
	ro = "CurrentScreenOrientation:Enum.ScreenOrientation",
	methods = "GetTopbarTransparency SetTopbarTransparency",
	events = "TopbarTransparencyChangedSignal",
	old = "GetTopbarTransparency SetTopbarTransparency TopbarTransparencyChangedSignal",
}
Api.classes.PlayerScripts = {
	base = "Instance",
	methods = "ClearComputerCameraMovementModes ClearComputerMovementModes ClearTouchCameraMovementModes ClearTouchMovementModes RegisterComputerCameraMovementMode RegisterComputerMovementMode RegisterTouchCameraMovementMode RegisterTouchMovementMode",
}
Api.classes.Players = {
	base = "Instance",
	props = "BanningEnabled:boolean CharacterAutoLoads:boolean RespawnTime:number UseStrafingAnimations:boolean",
	ro = "BubbleChat:boolean ClassicChat:boolean LocalPlayer:Player MaxPlayers:number NumPlayers:number PreferredPlayers:number",
	methods = "BanAsync CreateHumanoidModelFromDescription CreateHumanoidModelFromDescriptionAsync CreateHumanoidModelFromUserId CreateHumanoidModelFromUserIdAsync GetBanHistoryAsync GetCharacterAppearanceAsync GetCharacterAppearanceInfoAsync GetFriendsAsync GetHumanoidDescriptionFromOutfitId GetHumanoidDescriptionFromOutfitIdAsync GetHumanoidDescriptionFromUserId GetHumanoidDescriptionFromUserIdAsync GetNameFromUserIdAsync GetPlayerByUserId GetPlayerFromCharacter GetPlayers GetProfileConfigurationFromUserIdAsync GetUserIdFromNameAsync GetUserThumbnailAsync UnbanAsync",
	events = "PlayerAdded PlayerMembershipChanged PlayerRemoving UserSubscriptionStatusChanged",
	old = "CreateHumanoidModelFromDescription CreateHumanoidModelFromUserId GetCharacterAppearanceAsync GetHumanoidDescriptionFromOutfitId GetHumanoidDescriptionFromUserId NumPlayers",
}
Api.classes.PointLight = {
	base = "Light",
	new = true,
	props = "Range:number",
}
Api.classes.Pose = {
	base = "PoseBase",
	new = true,
	props = "CFrame:CFrame MaskWeight:number",
	methods = "AddSubPose GetSubPoses RemoveSubPose",
	old = "MaskWeight",
}
Api.classes.PoseBase = {
	base = "Instance",
	props = "EasingDirection:Enum.PoseEasingDirection EasingStyle:Enum.PoseEasingStyle Weight:number",
}
Api.classes.PostEffect = {
	base = "Instance",
	props = "Enabled:boolean",
}
Api.classes.RBXObject = {
	ro = "ClassName:string",
	methods = "GetPropertyChangedSignal IsA",
	events = "Changed",
}
Api.classes.RemoteEvent = {
	base = "BaseRemoteEvent",
	new = true,
	methods = "FireAllClients FireClient FireServer",
	events = "OnClientEvent OnServerEvent",
}
Api.classes.ReplicatedStorage = {
	base = "Instance",
}
Api.classes.RunService = {
	base = "Instance",
	ro = "FrameNumber:number",
	methods = "BindToAnimation BindToAnimationParallel BindToRenderStep BindToSimulation BindToSimulationParallel GetPredictionStatus IsClient IsEdit IsResimulating IsRunMode IsRunning IsServer IsStudio SetPredictionMode UnbindFromRenderStep",
	events = "Heartbeat Misprediction PostSimulation PreAnimation PreRender PreSimulation RenderStepped Rollback Stepped",
}
Api.classes.ScreenGui = {
	base = "LayerCollector",
	new = true,
	props = "ClipToDeviceSafeArea:boolean DisplayOrder:number IgnoreGuiInset:boolean SafeAreaCompatibility:Enum.SafeAreaCompatibility ScreenInsets:Enum.ScreenInsets",
}
Api.classes.Script = {
	base = "BaseScript",
	new = true,
	props = "Source:any",
}
Api.classes.Seat = {
	base = "Part",
	new = true,
	props = "Disabled:boolean",
	ro = "Occupant:Humanoid?",
	methods = "Sit",
	events = "RemoteCreateSeatWeld RemoteDestroySeatWeld",
}
Api.classes.ServerScriptService = {
	base = "Instance",
}
Api.classes.ServiceProvider = {
	base = "Instance",
	methods = "FindService GetService",
	events = "Close ServiceAdded ServiceRemoving",
}
Api.classes.Sky = {
	base = "Instance",
	new = true,
	props = "CelestialBodiesShown:boolean MoonAngularSize:number MoonTextureContent:any MoonTextureId:any SkyboxBackContent:any SkyboxBk:any SkyboxDn:any SkyboxDownContent:any SkyboxFrontContent:any SkyboxFt:any SkyboxLeftContent:any SkyboxLf:any SkyboxOrientation:Vector3 SkyboxRightContent:any SkyboxRt:any SkyboxUp:any SkyboxUpContent:any StarCount:number SunAngularSize:number SunTextureContent:any SunTextureId:any",
}
Api.classes.SocialService = {
	base = "Instance",
	methods = "CanSendCallInviteAsync CanSendGameInviteAsync GetEventRsvpStatusAsync GetExperienceEventAsync GetPartyAsync GetPlayersByPartyId GetUpcomingExperienceEventsAsync HideSelfView OnCallInviteInvoked PromptFeedbackSubmissionAsync PromptGameInvite PromptLinkSharing PromptLinkSharingAsync PromptPhoneBook PromptRateExperienceAsync PromptRsvpToEventAsync ShowSelfView",
	events = "CallInviteStateChanged GameInvitePromptClosed PhoneBookPromptClosed ShareSheetClosed",
	old = "CallInviteStateChanged CanSendCallInviteAsync OnCallInviteInvoked PhoneBookPromptClosed PromptLinkSharing PromptPhoneBook",
}
Api.classes.Sound = {
	base = "Instance",
	new = true,
	props = "AcousticSimulationEnabled:boolean AudioContent:any EmitterSize:number LoopRegion:NumberRange Looped:boolean MaxDistance:number MinDistance:number Pitch:number PlayOnRemove:boolean PlaybackRegion:NumberRange PlaybackRegionsEnabled:boolean PlaybackSpeed:number Playing:boolean RollOffMaxDistance:number RollOffMinDistance:number RollOffMode:Enum.RollOffMode SoundGroup:SoundGroup? SoundId:any TimePosition:number Volume:number",
	ro = "IsLoaded:boolean IsPaused:boolean IsPlaying:boolean PlaybackLoudness:number TimeLength:number",
	methods = "Pause Play Resume Stop",
	events = "DidLoop Ended Loaded Paused Played Resumed Stopped",
	old = "EmitterSize MaxDistance MinDistance Pitch",
}
Api.classes.SoundService = {
	base = "Instance",
	props = "AcousticSimulationEnabled:boolean AmbientReverb:Enum.ReverbType DefaultListenerLocation:Enum.ListenerLocation DiffractionEnabled:boolean DistanceFactor:number DopplerScale:number ListenerCFrame:CFrame ListenerObject:Instance? ListenerType:Enum.ListenerType OcclusionEnabled:boolean RespectFilteringEnabled:boolean ReverbEnabled:boolean RolloffScale:number",
	methods = "GetInputDevice GetListener GetMixerTime PlayLocalSound SetInputDevice SetListener",
}
Api.classes.SpawnLocation = {
	base = "Part",
	new = true,
	props = "AllowTeamChangeOnTouch:boolean Duration:number Enabled:boolean Neutral:boolean TeamColor:BrickColor",
}
Api.classes.SpecialMesh = {
	base = "FileMesh",
	new = true,
	props = "MeshType:Enum.MeshType",
}
Api.classes.StarterGui = {
	base = "BasePlayerGui",
	props = "InteractionMode:Enum.UIInteractionMode ResetPlayerGuiOnSpawn:boolean ScreenOrientation:Enum.ScreenOrientation ShowDevelopmentGui:boolean VirtualCursorMode:Enum.VirtualCursorMode",
	methods = "GetCore GetCoreGuiEnabled SetCore SetCoreGuiEnabled",
	old = "ResetPlayerGuiOnSpawn",
}
Api.classes.Stats = {
	base = "Instance",
	ro = "ContactsCount:number DataReceiveKbps:number DataSendKbps:number FrameTime:number HeartbeatTime:number HeartbeatTimeMs:number InstanceCount:number MemoryTrackingEnabled:boolean MovingPrimitivesCount:number PhysicsReceiveKbps:number PhysicsSendKbps:number PhysicsStepTime:number PhysicsStepTimeMs:number PrimitivesCount:number RenderCPUFrameTime:number RenderGPUFrameTime:number SceneDrawcallCount:number SceneTriangleCount:number ShadowsDrawcallCount:number ShadowsTriangleCount:number UI2DDrawcallCount:number UI2DTriangleCount:number UI3DDrawcallCount:number UI3DTriangleCount:number",
	methods = "GetHarmonyQualityLevel GetMemoryCategoryNames GetMemoryUsageMbAllCategories GetMemoryUsageMbAllCategoriesFiltered GetMemoryUsageMbFiltered GetMemoryUsageMbForTag GetTotalMemoryUsageMb ResetHarmonyMemoryTarget SetHarmonyMemoryTarget",
	old = "HeartbeatTimeMs PhysicsStepTimeMs",
}
Api.classes.SunRaysEffect = {
	base = "PostEffect",
	new = true,
	props = "Intensity:number Spread:number",
}
Api.classes.SurfaceGui = {
	base = "SurfaceGuiBase",
	new = true,
	props = "AlwaysOnTop:boolean Brightness:number CanvasSize:Vector2 ClipsDescendants:boolean LightInfluence:number MaxDistance:number PixelsPerStud:number SizingMode:Enum.SurfaceGuiSizingMode ToolPunchThroughDistance:number ZOffset:number",
}
Api.classes.SurfaceGuiBase = {
	base = "LayerCollector",
	props = "Active:boolean Adornee:BasePart? Face:Enum.NormalId",
}
Api.classes.Team = {
	base = "Instance",
	new = true,
	props = "AutoAssignable:boolean AutoColorCharacters:boolean Score:number TeamColor:BrickColor",
	methods = "GetPlayers",
	events = "PlayerAdded PlayerRemoved",
	old = "AutoColorCharacters Score",
}
Api.classes.Terrain = {
	base = "BasePart",
	props = "Decoration:boolean GrassLength:number WaterColor:Color3 WaterReflectance:number WaterTransparency:number WaterWaveSize:number WaterWaveSpeed:number",
	ro = "IsSmooth:boolean MaxExtents:any",
	methods = "AutowedgeCell AutowedgeCells CellCenterToWorld CellCornerToWorld Clear ClearVoxelsAsync_beta CopyRegion CountCells FillBall FillBlock FillCylinder FillRegion FillWedge GetCell GetMaterialColor GetMaterialSlot GetWaterCell IterateVoxelsAsync_beta ModifyVoxelsAsync_beta PasteRegion ReadVoxelChannels ReadVoxels ReadVoxelsAsync_beta ReplaceMaterial ResetMaterialSlot SetCell SetCells SetMaterialColor SetMaterialSlot SetWaterCell WorldToCell WorldToCellPreferEmpty WorldToCellPreferSolid WriteVoxelChannels WriteVoxels WriteVoxelsAsync_beta",
	old = "AutowedgeCell AutowedgeCells GetCell GetWaterCell IsSmooth SetCell SetCells SetWaterCell",
}
Api.classes.TextBox = {
	base = "GuiObject",
	new = true,
	props = "ClearTextOnFocus:boolean CursorPosition:number Font:Enum.Font FontFace:Font FontSize:Enum.FontSize LineHeight:number MaxVisibleGraphemes:number MultiLine:boolean OpenTypeFeatures:string PlaceholderColor3:Color3 PlaceholderText:string RichText:boolean SelectionStart:number ShowNativeInput:boolean Text:string TextColor3:Color3 TextColor:BrickColor TextDirection:Enum.TextDirection TextEditable:boolean TextScaled:boolean TextSize:number TextStrokeColor3:Color3 TextStrokeTransparency:number TextTransparency:number TextTruncate:Enum.TextTruncate TextWrap:boolean TextWrapped:boolean TextXAlignment:Enum.TextXAlignment TextYAlignment:Enum.TextYAlignment",
	ro = "ContentText:string OpenTypeFeaturesError:string TextBounds:Vector2 TextFits:boolean",
	methods = "CaptureFocus IsFocused ReleaseFocus",
	events = "FocusLost Focused ReturnPressedFromOnScreenKeyboard",
	old = "FontSize TextColor TextWrap",
}
Api.classes.TextButton = {
	base = "GuiButton",
	new = true,
	props = "Font:Enum.Font FontFace:Font FontSize:Enum.FontSize LineHeight:number MaxVisibleGraphemes:number OpenTypeFeatures:string RichText:boolean Text:string TextColor3:Color3 TextColor:BrickColor TextDirection:Enum.TextDirection TextScaled:boolean TextSize:number TextStrokeColor3:Color3 TextStrokeTransparency:number TextTransparency:number TextTruncate:Enum.TextTruncate TextWrap:boolean TextWrapped:boolean TextXAlignment:Enum.TextXAlignment TextYAlignment:Enum.TextYAlignment",
	ro = "ContentText:string LocalizedText:string OpenTypeFeaturesError:string TextBounds:Vector2 TextFits:boolean",
	old = "FontSize TextColor TextWrap",
}
Api.classes.TextChatService = {
	base = "Instance",
	props = "ChatTranslationEnabled:boolean CreateDefaultCommands:boolean CreateDefaultTextChannels:boolean",
	methods = "CanUserChatAsync CanUsersChatAsync CanUsersDirectChatAsync DisplayBubble GetChatGroupsAsync OnBubbleAdded OnChatWindowAdded OnIncomingMessage",
	events = "BubbleDisplayed MessageReceived SendingMessage",
}
Api.classes.TextLabel = {
	base = "GuiLabel",
	new = true,
	props = "Font:Enum.Font FontFace:Font FontSize:Enum.FontSize LineHeight:number MaxVisibleGraphemes:number OpenTypeFeatures:string RichText:boolean Text:string TextColor3:Color3 TextColor:BrickColor TextDirection:Enum.TextDirection TextScaled:boolean TextSize:number TextStrokeColor3:Color3 TextStrokeTransparency:number TextTransparency:number TextTruncate:Enum.TextTruncate TextWrap:boolean TextWrapped:boolean TextXAlignment:Enum.TextXAlignment TextYAlignment:Enum.TextYAlignment",
	ro = "ContentText:string LocalizedText:string OpenTypeFeaturesError:string TextBounds:Vector2 TextFits:boolean",
	old = "FontSize TextColor TextWrap",
}
Api.classes.TextService = {
	base = "Instance",
	methods = "FilterAndTranslateStringAsync FilterStringAsync GetFamilyInfoAsync GetTextBoundsAsync GetTextSize GetTextSizeOffsetAsync",
}
Api.classes.Tween = {
	base = "TweenBase",
	ro = "Instance:Instance? TweenInfo:any",
}
Api.classes.TweenBase = {
	base = "Instance",
	ro = "PlaybackState:Enum.PlaybackState",
	methods = "Cancel Pause Play",
	events = "Completed",
}
Api.classes.TweenService = {
	base = "Instance",
	methods = "Create GetValue SmoothDamp",
}
Api.classes.UIBase = {
	base = "Instance",
}
Api.classes.UIComponent = {
	base = "UIBase",
}
Api.classes.UIConstraint = {
	base = "UIComponent",
}
Api.classes.UICorner = {
	base = "UIComponent",
	new = true,
	props = "BottomLeftRadius:UDim BottomRightRadius:UDim CornerRadius:UDim TopLeftRadius:UDim TopRightRadius:UDim",
}
Api.classes.UIGridLayout = {
	base = "UIGridStyleLayout",
	new = true,
	props = "CellPadding:UDim2 CellSize:UDim2 FillDirectionMaxCells:number StartCorner:Enum.StartCorner",
	ro = "AbsoluteCellCount:Vector2 AbsoluteCellSize:Vector2",
}
Api.classes.UIGridStyleLayout = {
	base = "UILayout",
	props = "FillDirection:Enum.FillDirection HorizontalAlignment:Enum.HorizontalAlignment SortOrder:Enum.SortOrder VerticalAlignment:Enum.VerticalAlignment",
	ro = "AbsoluteContentSize:Vector2",
	methods = "ApplyLayout SetCustomSortFunction",
	old = "ApplyLayout SetCustomSortFunction",
}
Api.classes.UILayout = {
	base = "UIComponent",
}
Api.classes.UIListLayout = {
	base = "UIGridStyleLayout",
	new = true,
	props = "HorizontalFlex:Enum.UIFlexAlignment ItemLineAlignment:Enum.ItemLineAlignment Padding:UDim VerticalFlex:Enum.UIFlexAlignment Wraps:boolean",
}
Api.classes.UIPadding = {
	base = "UIComponent",
	new = true,
	props = "PaddingBottom:UDim PaddingLeft:UDim PaddingRight:UDim PaddingTop:UDim",
}
Api.classes.UIScale = {
	base = "UIComponent",
	new = true,
	props = "Scale:number",
}
Api.classes.UIStroke = {
	base = "UIComponent",
	new = true,
	props = "ApplyStrokeMode:Enum.ApplyStrokeMode BorderOffset:UDim BorderStrokePosition:Enum.BorderStrokePosition Color:Color3 Enabled:boolean LineJoinMode:Enum.LineJoinMode StrokeSizingMode:Enum.StrokeSizingMode Thickness:number Transparency:number ZIndex:number",
}
Api.classes.UITextSizeConstraint = {
	base = "UIConstraint",
	new = true,
	props = "MaxTextSize:number MinTextSize:number",
}
Api.classes.UserInputService = {
	base = "Instance",
	props = "ModalEnabled:boolean MouseBehavior:Enum.MouseBehavior MouseDeltaSensitivity:number MouseIcon:any MouseIconContent:any MouseIconEnabled:boolean",
	ro = "AccelerometerEnabled:boolean GamepadEnabled:boolean GyroscopeEnabled:boolean KeyboardEnabled:boolean MouseEnabled:boolean OnScreenKeyboardPosition:Vector2 OnScreenKeyboardSize:Vector2 OnScreenKeyboardVisible:boolean PreferredInput:Enum.PreferredInput TouchEnabled:boolean UserHeadCFrame:CFrame VREnabled:boolean",
	methods = "CreateVirtualInput GamepadSupports GetConnectedGamepads GetDeviceAcceleration GetDeviceGravity GetDeviceRotation GetFocusedTextBox GetGamepadConnected GetGamepadState GetImageForKeyCode GetKeysPressed GetLastInputType GetMouseButtonsPressed GetMouseDelta GetMouseLocation GetNavigationGamepads GetStringForKeyCode GetSupportedGamepadKeyCodes GetUserCFrame IsGamepadButtonDown IsKeyDown IsMouseButtonPressed IsNavigationGamepad RecenterUserHeadCFrame SetNavigationGamepad",
	events = "DeviceAccelerationChanged DeviceGravityChanged DeviceRotationChanged GamepadConnected GamepadDisconnected InputBegan InputChanged InputEnded JumpRequest LastInputTypeChanged PointerAction TextBoxFocusReleased TextBoxFocused TouchDrag TouchEnded TouchLongPress TouchMoved TouchPan TouchPinch TouchRotate TouchStarted TouchSwipe TouchTap TouchTapInWorld UserCFrameChanged WindowFocusReleased WindowFocused",
	old = "GetUserCFrame ModalEnabled UserCFrameChanged UserHeadCFrame",
}
Api.classes.VRService = {
	base = "Instance",
	props = "AutomaticScaling:Enum.VRScaling AvatarGestures:boolean ControllerModels:Enum.VRControllerModelMode FadeOutViewOnCollision:boolean GuiInputUserCFrame:Enum.UserCFrame LaserPointer:Enum.VRLaserPointerMode",
	ro = "ThirdPersonFollowCamEnabled:boolean VREnabled:boolean",
	methods = "GetTouchpadMode GetUserCFrame GetUserCFrameEnabled RecenterUserHeadCFrame RequestNavigation SetTouchpadMode",
	events = "NavigationRequested TouchpadModeChanged UserCFrameChanged UserCFrameEnabled",
}
Api.classes.ValueBase = {
	base = "Instance",
	props = "Value:any",
	events = "Changed",
}
Api.classes.ViewportFrame = {
	base = "GuiObject",
	new = true,
	props = "Ambient:Color3 CurrentCamera:Camera? ImageColor3:Color3 ImageTransparency:number LightColor:Color3 LightDirection:Vector3",
}
Api.classes.WedgePart = {
	base = "FormFactorPart",
	new = true,
}
Api.classes.Wire = {
	base = "Instance",
	new = true,
	props = "SourceInstance:Instance? SourceName:string TargetInstance:Instance? TargetName:string",
	ro = "Connected:boolean",
}
Api.classes.Workspace = {
	base = "WorldRoot",
	props = "AirDensity:number AirTurbulenceIntensity:number AllowThirdPartySales:boolean AuthorityMode:Enum.AuthorityMode ClientAnimatorThrottling:Enum.ClientAnimatorThrottlingMode CurrentCamera:Camera? DistributedGameTime:number FallHeightEnabled:boolean FallenPartsDestroyHeight:number GlobalWind:Vector3 Gravity:number InsertPoint:Vector3 LuauTypeCheckMode:Enum.LuauTypeCheckMode NextGenerationPhysicsSolver:Enum.RolloutState PredictiveStreamingMode:Enum.PredictiveStreamingMode ReplicationFrequency:Enum.ReplicationMode ReplicationThroughput:Enum.ReplicationMode Retargeting:Enum.AnimatorRetargetingMode StreamOutBehavior:Enum.StreamOutBehavior StreamingAdaptiveRadius:boolean StreamingEnabled:boolean StreamingIntegrityMode:Enum.StreamingIntegrityMode StreamingMinRadius:number StreamingTargetRadius:number",
	ro = "Terrain:Terrain",
	methods = "GetNumAwakeParts GetPhysicsThrottling GetRealPhysicsFPS GetServerTimeNow JoinToOutsiders PGSIsEnabled UnjoinFromOutsiders",
	events = "PersistentLoaded",
}
Api.classes.WorldRoot = {
	base = "Model",
	methods = "ArePartsTouchingOthers Blockcast BulkMoveTo CollisionGroupSetCollidable CollisionGroupsAreCollidable FindPartOnRay FindPartOnRayWithIgnoreList FindPartOnRayWithWhitelist FindPartsInRegion3 FindPartsInRegion3WithIgnoreList FindPartsInRegion3WithWhiteList GetMaxCollisionGroups GetPartBoundsInBox GetPartBoundsInRadius GetPartsInPart GetRegisteredCollisionGroups IsCollisionGroupRegistered IsRegion3Empty IsRegion3EmptyWithIgnoreList Raycast RegisterCollisionGroup RenameCollisionGroup Shapecast Spherecast UnregisterCollisionGroup",
	old = "FindPartOnRay FindPartOnRayWithIgnoreList FindPartOnRayWithWhitelist FindPartsInRegion3 FindPartsInRegion3WithIgnoreList FindPartsInRegion3WithWhiteList IsRegion3Empty IsRegion3EmptyWithIgnoreList",
}

Api.enums.AnalyticsCustomFieldKeys = "CustomField01=0 CustomField02=1 CustomField03=2"
Api.enums.ApplyStrokeMode = "Contextual=0 Border=1"
Api.enums.BulkMoveMode = "FireAllEvents=0 FireCFrameChanged=1"
Api.enums.CameraType = "Fixed=0 Attach=1 Watch=2 Track=3 Follow=4 Custom=5 Scriptable=6 Orbital=7"
Api.enums.EasingDirection = "In=0 Out=1 InOut=2"
Api.enums.EasingStyle =
	"Linear=0 Sine=1 Back=2 Quad=3 Quart=4 Quint=5 Bounce=6 Elastic=7 Exponential=8 Circular=9 Cubic=10 Bezier=11 Spring=12"
Api.enums.FillDirection = "Horizontal=0 Vertical=1"
Api.enums.Font =
	"Legacy=0 Arial=1 ArialBold=2 SourceSans=3 SourceSansBold=4 SourceSansLight=5 SourceSansItalic=6 Bodoni=7 Garamond=8 Cartoon=9 Code=10 Highway=11 SciFi=12 Arcade=13 Fantasy=14 Antique=15 SourceSansSemibold=16 Gotham=17 GothamMedium=18 GothamBold=19 GothamBlack=20 AmaticSC=21 Bangers=22 Creepster=23 DenkOne=24 Fondamento=25 FredokaOne=26 GrenzeGotisch=27 IndieFlower=28 JosefinSans=29 Jura=30 Kalam=31 LuckiestGuy=32 Merriweather=33 Michroma=34 Nunito=35 Oswald=36 PatrickHand=37 PermanentMarker=38 Roboto=39 RobotoCondensed=40 RobotoMono=41 Sarpanch=42 SpecialElite=43 TitilliumWeb=44 Ubuntu=45 BuilderSans=46 BuilderSansMedium=47 BuilderSansBold=48 BuilderSansExtraBold=49 Arimo=50 ArimoBold=51 Unknown=100"
Api.enums.HorizontalAlignment = "Center=0 Left=1 Right=2"
Api.enums.KeyCode =
	"None=0 Backspace=8 Tab=9 Clear=12 Return=13 Pause=19 Escape=27 Space=32 QuotedDouble=34 Hash=35 Dollar=36 Percent=37 Ampersand=38 Quote=39 LeftParenthesis=40 RightParenthesis=41 Asterisk=42 Plus=43 Comma=44 Minus=45 Period=46 Slash=47 Zero=48 One=49 Two=50 Three=51 Four=52 Five=53 Six=54 Seven=55 Eight=56 Nine=57 Colon=58 Semicolon=59 LessThan=60 Equals=61 GreaterThan=62 Question=63 At=64 LeftBracket=91 BackSlash=92 RightBracket=93 Caret=94 Underscore=95 Backquote=96 A=97 B=98 C=99 D=100 E=101 F=102 G=103 H=104 I=105 J=106 K=107 L=108 M=109 N=110 O=111 P=112 Q=113 R=114 S=115 T=116 U=117 V=118 W=119 X=120 Y=121 Z=122 LeftCurly=123 Pipe=124 RightCurly=125 Tilde=126 Delete=127 World0=160 World1=161 World2=162 World3=163 World4=164 World5=165 World6=166 World7=167 World8=168 World9=169 World10=170 World11=171 World12=172 World13=173 World14=174 World15=175 World16=176 World17=177 World18=178 World19=179 World20=180 World21=181 World22=182 World23=183 World24=184 World25=185 World26=186 World27=187 World28=188 World29=189 World30=190 World31=191 World32=192 World33=193 World34=194 World35=195 World36=196 World37=197 World38=198 World39=199 World40=200 World41=201 World42=202 World43=203 World44=204 World45=205 World46=206 World47=207 World48=208 World49=209 World50=210 World51=211 World52=212 World53=213 World54=214 World55=215 World56=216 World57=217 World58=218 World59=219 World60=220 World61=221 World62=222 World63=223 World64=224 World65=225 World66=226 World67=227 World68=228 World69=229 World70=230 World71=231 World72=232 World73=233 World74=234 World75=235 World76=236 World77=237 World78=238 World79=239 World80=240 World81=241 World82=242 World83=243 World84=244 World85=245 World86=246 World87=247 World88=248 World89=249 World90=250 World91=251 World92=252 World93=253 World94=254 World95=255 KeypadZero=256 KeypadOne=257 KeypadTwo=258 KeypadThree=259 KeypadFour=260 KeypadFive=261 KeypadSix=262 KeypadSeven=263 KeypadEight=264 KeypadNine=265 KeypadPeriod=266 KeypadDivide=267 KeypadMultiply=268 KeypadMinus=269 KeypadPlus=270 KeypadEnter=271 KeypadEquals=272 Up=273 Down=274 Right=275 Left=276 Insert=277 Home=278 End=279 PageUp=280 PageDown=281 F1=282 F2=283 F3=284 F4=285 F5=286 F6=287 F7=288 F8=289 F9=290 F10=291 F11=292 F12=293 F13=294 F14=295 F15=296 NumLock=300 CapsLock=301 ScrollLock=302 RightShift=303 LeftShift=304 RightControl=305 LeftControl=306 RightAlt=307 LeftAlt=308 RightMeta=309 LeftMeta=310 LeftSuper=311 RightSuper=312 Mode=313 Compose=314 Help=315 Print=316 SysReq=317 Break=318 Menu=319 Power=320 Euro=321 Undo=322 ButtonX=1000 ButtonY=1001 ButtonA=1002 ButtonB=1003 ButtonR1=1004 ButtonL1=1005 ButtonR2=1006 ButtonL2=1007 ButtonR3=1008 ButtonL3=1009 ButtonStart=1010 ButtonSelect=1011 DPadLeft=1012 DPadRight=1013 DPadUp=1014 DPadDown=1015 Thumbstick1=1016 Thumbstick2=1017 Thumbstick1Up=1018 Thumbstick1Down=1019 Thumbstick1Left=1020 Thumbstick1Right=1021 Thumbstick2Up=1022 Thumbstick2Down=1023 Thumbstick2Left=1024 Thumbstick2Right=1025 MouseLeftButton=1026 MouseRightButton=1027 MouseMiddleButton=1028 MouseBackButton=1029 MouseNoButton=1030 MouseX=1031 MouseY=1032 MousePosition=1033 TouchPosition=1034 MouseWheel=1035 TrackpadPan=1040 TrackpadPinch=1045 MouseDelta=1048 TouchDelta=1049 TouchPinch=1050 ButtonCenter=1051 ButtonBack=1052 ButtonUp=1053 ButtonDown=1054 ButtonLeft=1055 ButtonRight=1056 RotationRate=1061 PitchRate=1062 YawRate=1063 RollRate=1064 LinearAcceleration=1070 Gravity=1075 PitchTilt=1080 RollTilt=1081 SpatialOrientation=1082"
Api.enums.LineJoinMode = "Round=0 Bevel=1 Miter=2"
Api.enums.Material =
	"Plastic=256 SmoothPlastic=272 Neon=288 Wood=512 WoodPlanks=528 Marble=784 Basalt=788 Slate=800 CrackedLava=804 Concrete=816 Limestone=820 Granite=832 Pavement=836 Brick=848 Pebble=864 Cobblestone=880 Rock=896 Sandstone=912 CorrodedMetal=1040 DiamondPlate=1056 Foil=1072 Metal=1088 Grass=1280 LeafyGrass=1284 Sand=1296 Fabric=1312 Snow=1328 Mud=1344 Ground=1360 Asphalt=1376 Salt=1392 Ice=1536 Glacier=1552 Glass=1568 ForceField=1584 Air=1792 Water=2048 Cardboard=2304 Carpet=2305 CeramicTiles=2306 ClayRoofTiles=2307 RoofShingles=2308 Leather=2309 Plaster=2310 Rubber=2311"
Api.enums.MeshType =
	"Head=0 Torso=1 Wedge=2 Sphere=3 Cylinder=4 FileMesh=5 Brick=6 Prism=7 Pyramid=8 ParallelRamp=9 RightAngleRamp=10 CornerWedge=11"
Api.enums.MouseBehavior = "Default=0 LockCenter=1 LockCurrentPosition=2"
Api.enums.NormalId = "Right=0 Top=1 Back=2 Left=3 Bottom=4 Front=5"
Api.enums.PartType = "Ball=0 Block=1 Cylinder=2 Wedge=3 CornerWedge=4 Capsule=5"
Api.enums.PlaybackState = "Begin=0 Delayed=1 Playing=2 Paused=3 Completed=4 Cancelled=5"
Api.enums.PreferredInput = "KeyboardAndMouse=0 Gamepad=1 Touch=2 MicroGamepad=3"
Api.enums.RenderPriority = "First=0 Input=100 Camera=200 Character=300 Last=2000"
Api.enums.ScreenInsets = "None=0 DeviceSafeInsets=1 CoreUISafeInsets=2 TopbarSafeInsets=3"
Api.enums.SortOrder = "Name=0 Custom=1 LayoutOrder=2"
Api.enums.SurfaceGuiSizingMode = "FixedSize=0 PixelsPerStud=1"
Api.enums.SurfaceType =
	"Smooth=0 Glue=1 Weld=2 Studs=3 Inlet=4 Universal=5 Hinge=6 Motor=7 SteppingMotor=8 SmoothNoOutlines=10"
Api.enums.TextTruncate = "None=0 AtEnd=1 SplitWord=2"
Api.enums.TextXAlignment = "Left=0 Right=1 Center=2"
Api.enums.TextYAlignment = "Top=0 Center=1 Bottom=2"
Api.enums.UserInputState = "Begin=0 Change=1 End=2 Cancel=3 None=4"
Api.enums.UserInputType =
	"MouseButton1=0 MouseButton2=1 MouseButton3=2 MouseWheel=3 MouseMovement=4 Touch=7 Keyboard=8 Focus=9 Accelerometer=10 Gyro=11 Gamepad1=12 Gamepad2=13 Gamepad3=14 Gamepad4=15 Gamepad5=16 Gamepad6=17 Gamepad7=18 Gamepad8=19 TextInput=20 InputMethod=21 None=22"
Api.enums.VerticalAlignment = "Center=0 Top=1 Bottom=2"
Api.enums.ZIndexBehavior = "Global=0 Sibling=1"

return Api
