#!/usr/bin/env python3
"""Сжимает официальный API-дамп Roblox до того, что нужно тестовому стенду.
   python3 gen_api.py Full-API-Dump.json > api.json"""
import json, sys
d = json.load(open(sys.argv[1]))
C = {c['Name']: c for c in d['Classes']}
want = """Instance ServiceProvider DataModel Workspace WorldRoot WorldModel Model PVInstance BasePart FormFactorPart Part WedgePart CornerWedgePart TrussPart MeshPart TriangleMeshPart
PartOperation UnionOperation SpawnLocation Seat Folder Configuration Terrain Camera Attachment Bone Weld WeldConstraint JointInstance Motor6D Motor ManualWeld Constraint AlignPosition AlignOrientation LinearVelocity AngularVelocity
VectorForce BodyMover BodyVelocity BodyGyro BodyPosition Humanoid HumanoidDescription Animator Animation AnimationTrack AnimationController Accessory Accoutrement Hat Shirt Pants CharacterAppearance BodyColors Clothing ShirtGraphic
SpecialMesh FileMesh DataModelMesh BlockMesh CylinderMesh Decal Texture FaceInstance SurfaceAppearance Highlight SelectionBox ParticleEmitter Trail Beam Fire Smoke Sparkles PointLight SpotLight SurfaceLight Light
Sound SoundGroup SoundEffect ReverbSoundEffect EqualizerSoundEffect CompressorSoundEffect SoundService Lighting Atmosphere Sky Clouds PostEffect BloomEffect BlurEffect ColorCorrectionEffect SunRaysEffect DepthOfFieldEffect
GuiBase GuiBase2d GuiBase3d GuiObject GuiButton Frame ScrollingFrame TextLabel TextButton TextBox ImageLabel ImageButton ViewportFrame CanvasGroup LayerCollector ScreenGui BillboardGui SurfaceGui SurfaceGuiBase PluginGui GuiLabel VideoFrame
UIBase UIComponent UILayout UIListLayout UIGridLayout UIGridStyleLayout UIPageLayout UITableLayout UICorner UIStroke UIGradient UIPadding UIScale UIConstraint UIAspectRatioConstraint UISizeConstraint UITextSizeConstraint UIFlexItem UIDragDetector
BaseRemoteEvent RemoteEvent UnreliableRemoteEvent RemoteFunction BindableEvent BindableFunction ValueBase StringValue IntValue NumberValue BoolValue ObjectValue CFrameValue Vector3Value Color3Value
LuaSourceContainer BaseScript Script LocalScript ModuleScript Players Player PlayerGui BasePlayerGui PlayerScripts Backpack StarterGui StarterPack StarterPlayer StarterPlayerScripts StarterCharacterScripts StarterGear Team Teams
ReplicatedStorage ReplicatedFirst ServerStorage ServerScriptService RunService TweenService Tween TweenBase UserInputService InputObject ContextActionService GuiService HapticService ProximityPrompt ProximityPromptService ClickDetector
DataStoreService GlobalDataStore DataStore OrderedDataStore Pages DataStorePages DataStoreKeyInfo DataStoreSetOptions DataStoreGetOptions DataStoreIncrementOptions DataStoreOptions MessagingService MemoryStoreService MemoryStoreSortedMap MemoryStoreQueue HttpService CollectionService Debris PhysicsService PathfindingService Path
TextService TextFilterResult GetTextBoundsParams MarketplaceService TeleportService TeleportOptions BadgeService PolicyService LocalizationService LocalizationTable Translator ContentProvider AssetService EditableImage EditableMesh Object SocialService GroupService InsertService VRService Stats LogService ScriptContext AnalyticsService
TextChatService TextChannel TextChatCommand TextChatMessage TextSource Chat TextChatConfigurations ChatWindowConfiguration ChatInputBarConfiguration BubbleChatConfiguration ChannelTabsConfiguration TextChatMessageProperties ChatWindowMessageProperties MaterialService MaterialVariant ForceField Explosion Tool BackpackItem Keyframe KeyframeSequence Pose
UserGameSettings UserSettings Mouse PlayerMouse RenderSettings CustomEvent Actor PathfindingModifier PathfindingLink NoCollisionConstraint RopeConstraint RodConstraint SpringConstraint HingeConstraint BallSocketConstraint WireframeHandleAdornment HandleAdornment PVAdornment CylinderHandleAdornment SphereHandleAdornment BoxHandleAdornment LineHandleAdornment ConeHandleAdornment InstanceAdornment ControllerManager ControllerPartSensor UIShadow UIBlur Path2D""".split()
out = {}
def add(n):
    if n in out or n not in C: return
    c = C[n]; o = {'s': c['Superclass'], 'p': {}, 'm': {}, 'e': [], 'c': []}
    if 'NotCreatable' in (c.get('Tags') or []): o['nc'] = 1
    if 'Service' in (c.get('Tags') or []): o['svc'] = 1
    out[n] = o
    for m in c['Members']:
        t = m['MemberType']; tags = m.get('Tags') or []
        sec = m.get('Security')
        if t == 'Property':
            v = m['ValueType']; r = sec['Read'] if isinstance(sec, dict) else sec; w = sec['Write'] if isinstance(sec, dict) else sec
            f = ''
            if 'ReadOnly' in tags or w not in ('None', None): f += 'r'
            if 'NotScriptable' in tags or r not in ('None', None): f += 'x'
            if 'Deprecated' in tags: f += 'd'
            o['p'][m['Name']] = [v['Category'][0], v['Name'], f]
        elif t == 'Function':
            if sec in ('None', None): o['m'][m['Name']] = 1 if 'Deprecated' not in tags else 2
        elif t == 'Event':
            if sec in ('None', None): o['e'].append(m['Name'])
        elif t == 'Callback': o['c'].append(m['Name'])
    if c['Superclass'] != '<<<ROOT>>>': add(c['Superclass'])
for n in want: add(n)
enums = {e['Name']: {i['Name']: i['Value'] for i in e['Items']} for e in d['Enums']}
used = {p[1] for c in out.values() for p in c['p'].values() if p[0] == 'E'} | {'EasingStyle','EasingDirection','KeyCode','UserInputType','UserInputState','PlaybackState','RaycastFilterType','NormalId','CoreGuiType','HumanoidStateType','RenderPriority','DataStoreRequestType','TeleportResult','ContextActionResult','PathStatus','PathWaypointAction','ProductPurchaseDecision','InfoType','Platform','SwipeDirection','DragDetectorDragStyle','ThumbnailType','ThumbnailSize','TextFilterContext','ChatVersion','AssetType','MembershipType','ConnectionState','MouseBehavior','PreferredInput','SavedQualitySetting','ExitReason'}
json.dump({'classes': out, 'enums': {k: v for k, v in enums.items() if k in used}, 'allEnums': sorted(enums)}, sys.stdout, separators=(',', ':'), sort_keys=True)
missing = [n for n in want if n not in C]
print('missing', missing, file=sys.stderr)
