extends CanvasLayer

const PENGUIN_SCRIPT: GDScript = preload("res://scripts/penguin_player.gd")
const PENGUIN_GLB: PackedScene = preload("res://assets/models/penguin.glb")
const FISH_GLB: PackedScene = preload("res://assets/models/fish_grenade.glb")

var _display_font: FontVariation
var _body_font: FontVariation
var _is_touch: bool = false
var _strafe_callback: Callable
var _cutscene_advance_cb: Callable
var _cutscene_skip_cb: Callable
var _shop_return_target: String = "title"

@onready var screen_flash: ColorRect = $ScreenFlash
@onready var root_margin: MarginContainer = $RootMargin
@onready var hud_bar: HBoxContainer = $RootMargin/MainVBox/TopBar
@onready var score_panel: PanelContainer = $RootMargin/MainVBox/TopBar/ScorePanel
@onready var score_label: Label = $RootMargin/MainVBox/TopBar/ScorePanel/ScoreHBox/ScoreValue
@onready var best_label: Label = $RootMargin/MainVBox/TopBar/ScorePanel/ScoreHBox/BestValue
@onready var pearl_panel: PanelContainer = $RootMargin/MainVBox/TopBar/PearlPanel
@onready var pearl_label: Label = $RootMargin/MainVBox/TopBar/PearlPanel/PearlHBox/PearlValue
@onready var wave_label: Label = $RootMargin/MainVBox/TopBar/WavePanel/WaveHBox/WaveValue
@onready var seals_label: Label = $RootMargin/MainVBox/TopBar/SealsPanel/SealsHBox/SealsValue
@onready var health_panel: PanelContainer = $RootMargin/MainVBox/TopBar/HealthPanel
@onready var hp_bar: ProgressBar = $RootMargin/MainVBox/TopBar/HealthPanel/HealthVBox/HpRow/HpBar
@onready var hp_value_label: Label = $RootMargin/MainVBox/TopBar/HealthPanel/HealthVBox/HpRow/HpValue
@onready var mute_btn: Button = $RootMargin/MainVBox/TopBar/MuteButton
@onready var pause_btn: Button = $RootMargin/MainVBox/TopBar/PauseButton

@onready var story_objective_holder: CenterContainer = $RootMargin/MainVBox/StoryObjectiveHolder
@onready var story_objective_panel: PanelContainer = $RootMargin/MainVBox/StoryObjectiveHolder/StoryObjectivePanel
@onready var story_chapter_lbl: Label = $RootMargin/MainVBox/StoryObjectiveHolder/StoryObjectivePanel/StoryObjVBox/StoryObjTopRow/StoryChapterLbl
@onready var story_stage_lbl: Label = $RootMargin/MainVBox/StoryObjectiveHolder/StoryObjectivePanel/StoryObjVBox/StoryObjTopRow/StoryStageLbl
@onready var story_progress_lbl: Label = $RootMargin/MainVBox/StoryObjectiveHolder/StoryObjectivePanel/StoryObjVBox/StoryObjTopRow/StoryProgressLbl
@onready var story_goal_lbl: Label = $RootMargin/MainVBox/StoryObjectiveHolder/StoryObjectivePanel/StoryObjVBox/StoryGoalLbl

@onready var powerup_bar: HBoxContainer = $RootMargin/MainVBox/BottomHudRow/BottomLeftVBox/PowerUpBar
@onready var triple_pill: PanelContainer = $RootMargin/MainVBox/BottomHudRow/BottomLeftVBox/PowerUpBar/TriplePill
@onready var triple_label: Label = $RootMargin/MainVBox/BottomHudRow/BottomLeftVBox/PowerUpBar/TriplePill/TripleHBox/Label
@onready var multi_pill: PanelContainer = $RootMargin/MainVBox/BottomHudRow/BottomLeftVBox/PowerUpBar/MultiPill
@onready var multi_label: Label = $RootMargin/MainVBox/BottomHudRow/BottomLeftVBox/PowerUpBar/MultiPill/MultiHBox/Label
@onready var cluster_pill: PanelContainer = $RootMargin/MainVBox/BottomHudRow/BottomLeftVBox/PowerUpBar/ClusterPill
@onready var cluster_label: Label = $RootMargin/MainVBox/BottomHudRow/BottomLeftVBox/PowerUpBar/ClusterPill/ClusterHBox/Label
@onready var cryo_pill: PanelContainer = $RootMargin/MainVBox/BottomHudRow/BottomLeftVBox/PowerUpBar/CryoPill
@onready var cryo_label: Label = $RootMargin/MainVBox/BottomHudRow/BottomLeftVBox/PowerUpBar/CryoPill/CryoHBox/Label
@onready var mega_pill: PanelContainer = $RootMargin/MainVBox/BottomHudRow/BottomLeftVBox/PowerUpBar/MegaPill
@onready var mega_label: Label = $RootMargin/MainVBox/BottomHudRow/BottomLeftVBox/PowerUpBar/MegaPill/MegaHBox/Label
@onready var freeze_pill: PanelContainer = $RootMargin/MainVBox/BottomHudRow/BottomLeftVBox/PowerUpBar/FreezePill
@onready var freeze_label: Label = $RootMargin/MainVBox/BottomHudRow/BottomLeftVBox/PowerUpBar/FreezePill/FreezeHBox/Label

@onready var fever_holder: HBoxContainer = $RootMargin/MainVBox/BottomHudRow/BottomLeftVBox/FeverHolder
@onready var fever_panel: PanelContainer = $RootMargin/MainVBox/BottomHudRow/BottomLeftVBox/FeverHolder/FeverPanel
@onready var fever_label: Label = $RootMargin/MainVBox/BottomHudRow/BottomLeftVBox/FeverHolder/FeverPanel/FeverHBox/FeverLabel
@onready var fever_bar: ProgressBar = $RootMargin/MainVBox/BottomHudRow/BottomLeftVBox/FeverHolder/FeverPanel/FeverHBox/FeverBar

@onready var boss_holder: CenterContainer = $RootMargin/MainVBox/BossBarHolder
@onready var boss_panel: PanelContainer = $RootMargin/MainVBox/BossBarHolder/BossPanel
@onready var boss_name_label: Label = $RootMargin/MainVBox/BossBarHolder/BossPanel/BossVBox/BossName
@onready var boss_hp_bar: ProgressBar = $RootMargin/MainVBox/BossBarHolder/BossPanel/BossVBox/BossHpBar

@onready var combo_box: VBoxContainer = $RootMargin/MainVBox/ComboHolder/ComboBox
@onready var combo_label: Label = $RootMargin/MainVBox/ComboHolder/ComboBox/ComboLabel
@onready var combo_bar: ProgressBar = $RootMargin/MainVBox/ComboHolder/ComboBox/ComboBar

@onready var announcer_label: Label = $RootMargin/MainVBox/AnnouncerHolder/AnnouncerLabel

@onready var event_panel: PanelContainer = $RootMargin/MainVBox/EventBannerHolder/EventPanel
@onready var event_title_label: Label = $RootMargin/MainVBox/EventBannerHolder/EventPanel/EventVBox/EventTitle
@onready var event_sub_label: Label = $RootMargin/MainVBox/EventBannerHolder/EventPanel/EventVBox/EventSub

@onready var radio_panel: PanelContainer = $RootMargin/MainVBox/BottomHudRow/BottomLeftVBox/RadioPanel
@onready var radio_badge: PanelContainer = $RootMargin/MainVBox/BottomHudRow/BottomLeftVBox/RadioPanel/RadioHBox/RadioBadge
@onready var radio_badge_label: Label = $RootMargin/MainVBox/BottomHudRow/BottomLeftVBox/RadioPanel/RadioHBox/RadioBadge/RadioBadgeLabel
@onready var radio_speaker: Label = $RootMargin/MainVBox/BottomHudRow/BottomLeftVBox/RadioPanel/RadioHBox/RadioTextVBox/RadioHeaderRow/RadioSpeaker
@onready var radio_role: Label = $RootMargin/MainVBox/BottomHudRow/BottomLeftVBox/RadioPanel/RadioHBox/RadioTextVBox/RadioHeaderRow/RadioRole
@onready var radio_line: Label = $RootMargin/MainVBox/BottomHudRow/BottomLeftVBox/RadioPanel/RadioHBox/RadioTextVBox/RadioLine
@onready var ammo_panel: PanelContainer = $RootMargin/MainVBox/BottomHudRow/AmmoPanel
@onready var ammo_label: Label = $RootMargin/MainVBox/BottomHudRow/AmmoPanel/AmmoHBox/AmmoVBox/AmmoLabel
@onready var reload_bar: ProgressBar = $RootMargin/MainVBox/BottomHudRow/AmmoPanel/AmmoHBox/AmmoVBox/ReloadBar
@onready var reload_sweet_spot: ColorRect = $RootMargin/MainVBox/BottomHudRow/AmmoPanel/AmmoHBox/AmmoVBox/ReloadBar/SweetSpot
@onready var reload_btn: Button = $RootMargin/MainVBox/BottomHudRow/AmmoPanel/AmmoHBox/ReloadButton
@onready var orbital_btn: Button = $RootMargin/MainVBox/BottomHudRow/OrbitalButton
@onready var touch_controls: HBoxContainer = $RootMargin/MainVBox/TouchControls
@onready var btn_left: Button = $RootMargin/MainVBox/TouchControls/LeftBtn
@onready var btn_right: Button = $RootMargin/MainVBox/TouchControls/RightBtn

@onready var popup_layer: Control = $PopupLayer
@onready var title_overlay: CenterContainer = $TitleOverlay
@onready var rank_banner_label: Label = $TitleOverlay/TitlePanel/TitleVBox/RankBannerLabel
@onready var world_antarctic_btn: Button = $TitleOverlay/TitlePanel/TitleVBox/WorldRow/WorldAntarcticBtn
@onready var world_volcanic_btn: Button = $TitleOverlay/TitlePanel/TitleVBox/WorldRow/WorldVolcanicBtn
@onready var world_neon_btn: Button = $TitleOverlay/TitlePanel/TitleVBox/WorldRow/WorldNeonBtn
@onready var world_desc_label: Label = $TitleOverlay/TitlePanel/TitleVBox/WorldDescLabel
@onready var mode_classic_btn: Button = $TitleOverlay/TitlePanel/TitleVBox/ModeRow/ModeClassicBtn
@onready var mode_blitz_btn: Button = $TitleOverlay/TitlePanel/TitleVBox/ModeRow/ModeBlitzBtn
@onready var mode_boss_btn: Button = $TitleOverlay/TitlePanel/TitleVBox/ModeRow/ModeBossBtn
@onready var mode_endless_btn: Button = $TitleOverlay/TitlePanel/TitleVBox/ModeRow2/ModeEndlessBtn
@onready var mode_daily_btn: Button = $TitleOverlay/TitlePanel/TitleVBox/ModeRow2/ModeDailyBtn
@onready var mode_story_btn: Button = $TitleOverlay/TitlePanel/TitleVBox/ModeRow2/ModeStoryBtn
@onready var mode_desc_label: Label = $TitleOverlay/TitlePanel/TitleVBox/ModeDescLabel
@onready var title_shop_btn: Button = $TitleOverlay/TitlePanel/TitleVBox/TitleActions/TitleShopBtn
@onready var title_skins_btn: Button = $TitleOverlay/TitlePanel/TitleVBox/TitleActions/TitleSkinsBtn
@onready var title_ranks_btn: Button = $TitleOverlay/TitlePanel/TitleVBox/TitleActions/TitleRanksBtn
@onready var title_daily_board_btn: Button = $TitleOverlay/TitlePanel/TitleVBox/TitleActions/TitleDailyBoardBtn
@onready var title_lore_btn: Button = $TitleOverlay/TitlePanel/TitleVBox/TitleActions/TitleLoreBtn
@onready var title_how_to_btn: Button = $TitleOverlay/TitlePanel/TitleVBox/TitleActions/TitleHowToBtn
@onready var start_btn: Button = $TitleOverlay/TitlePanel/TitleVBox/StartButton
@onready var controls_hint: Label = $TitleOverlay/TitlePanel/TitleVBox/ControlsHint

@onready var story_overlay: CenterContainer = $StoryOverlay
@onready var story_list: VBoxContainer = $StoryOverlay/StoryPanel/StoryVBox/StoryScroll/StoryList
@onready var story_back_btn: Button = $StoryOverlay/StoryPanel/StoryVBox/StoryBackBtn

@onready var daily_overlay: CenterContainer = $DailyOverlay
@onready var daily_date_mod_label: Label = $DailyOverlay/DailyPanel/DailyVBox/DailyDateModLabel
@onready var daily_mod_desc_label: Label = $DailyOverlay/DailyPanel/DailyVBox/DailyModDescLabel
@onready var daily_medals_label: Label = $DailyOverlay/DailyPanel/DailyVBox/DailyMedalsLabel
@onready var daily_status_label: Label = $DailyOverlay/DailyPanel/DailyVBox/DailyStatusPanel/DailyStatusLabel
@onready var daily_play_btn: Button = $DailyOverlay/DailyPanel/DailyVBox/DailyButtons/DailyPlayBtn
@onready var daily_reload_btn: Button = $DailyOverlay/DailyPanel/DailyVBox/DailyButtons/DailyReloadBtn
@onready var daily_back_btn: Button = $DailyOverlay/DailyPanel/DailyVBox/DailyButtons/DailyBackBtn

@onready var ranks_overlay: CenterContainer = $RanksOverlay
@onready var ranks_header_label: Label = $RanksOverlay/RanksPanel/RanksVBox/RanksHeaderLabel
@onready var ranks_xp_bar: ProgressBar = $RanksOverlay/RanksPanel/RanksVBox/RanksXpBar
@onready var ranks_stats_label: Label = $RanksOverlay/RanksPanel/RanksVBox/RanksStatsLabel
@onready var badges_grid: GridContainer = $RanksOverlay/RanksPanel/RanksVBox/BadgesScroll/BadgesGrid
@onready var ranks_back_btn: Button = $RanksOverlay/RanksPanel/RanksVBox/RanksBackBtn

@onready var skins_overlay: CenterContainer = $SkinsOverlay
@onready var skins_pearl_val: Label = $SkinsOverlay/SkinsPanel/SkinsVBox/SkinsHeaderRow/SkinsPearlVal
@onready var skin_preview_viewport: SubViewport = $SkinsOverlay/SkinsPanel/SkinsVBox/SkinsBodyHBox/SkinsPreviewVBox/PreviewBox/PreviewSubContainer/SkinPreviewViewport
@onready var preview_name_label: Label = $SkinsOverlay/SkinsPanel/SkinsVBox/SkinsBodyHBox/SkinsPreviewVBox/PreviewNameLabel
@onready var preview_desc_label: Label = $SkinsOverlay/SkinsPanel/SkinsVBox/SkinsBodyHBox/SkinsPreviewVBox/PreviewDescLabel
@onready var preview_action_btn: Button = $SkinsOverlay/SkinsPanel/SkinsVBox/SkinsBodyHBox/SkinsPreviewVBox/PreviewActionBtn
@onready var skins_grid: GridContainer = $SkinsOverlay/SkinsPanel/SkinsVBox/SkinsBodyHBox/SkinsScroll/SkinsGrid
@onready var skins_back_btn: Button = $SkinsOverlay/SkinsPanel/SkinsVBox/SkinsBackBtn

@onready var lore_overlay: CenterContainer = $LoreOverlay
@onready var lore_list: VBoxContainer = $LoreOverlay/LorePanel/LoreVBox/LoreScroll/LoreList
@onready var lore_back_btn: Button = $LoreOverlay/LorePanel/LoreVBox/LoreBackBtn

@onready var shop_overlay: CenterContainer = $ShopOverlay
@onready var shop_pearl_val: Label = $ShopOverlay/ShopPanel/ShopVBox/ShopHeaderRow/ShopPearlVal
@onready var upgrade_grid: GridContainer = $ShopOverlay/ShopPanel/ShopVBox/ShopScroll/ShopScrollVBox/UpgradeGrid
@onready var abilities_grid: GridContainer = $ShopOverlay/ShopPanel/ShopVBox/ShopScroll/ShopScrollVBox/AbilitiesGrid
@onready var shop_back_btn: Button = $ShopOverlay/ShopPanel/ShopVBox/ShopBackBtn

@onready var streak_overlay: CenterContainer = $StreakOverlay
@onready var streak_body: Label = $StreakOverlay/StreakPanel/StreakVBox/StreakBody
@onready var streak_claim_btn: Button = $StreakOverlay/StreakPanel/StreakVBox/StreakClaimBtn

@onready var game_over_overlay: CenterContainer = $GameOverOverlay
@onready var over_title: Label = $GameOverOverlay/OverPanel/OverVBox/OverTitle
@onready var extra_result_label: Label = $GameOverOverlay/OverPanel/OverVBox/ExtraResultLabel
@onready var final_score_label: Label = $GameOverOverlay/OverPanel/OverVBox/StatsGrid/FinalScoreVal
@onready var final_best_label: Label = $GameOverOverlay/OverPanel/OverVBox/StatsGrid/BestScoreVal
@onready var final_wave_lbl: Label = $GameOverOverlay/OverPanel/OverVBox/StatsGrid/WaveLbl
@onready var final_wave_label: Label = $GameOverOverlay/OverPanel/OverVBox/StatsGrid/WaveVal
@onready var final_combo_label: Label = $GameOverOverlay/OverPanel/OverVBox/StatsGrid/ComboVal
@onready var final_pearls_label: Label = $GameOverOverlay/OverPanel/OverVBox/StatsGrid/PearlsVal
@onready var next_chapter_btn: Button = $GameOverOverlay/OverPanel/OverVBox/OverButtons/NextChapterButton
@onready var retry_btn: Button = $GameOverOverlay/OverPanel/OverVBox/OverButtons/RetryButton
@onready var over_shop_btn: Button = $GameOverOverlay/OverPanel/OverVBox/OverButtons/OverShopButton
@onready var menu_btn: Button = $GameOverOverlay/OverPanel/OverVBox/OverButtons/MenuButton

@onready var cutscene_overlay: Control = $CutsceneOverlay
@onready var skip_cutscene_btn: Button = $CutsceneOverlay/SkipCutsceneBtn
@onready var dialogue_panel: PanelContainer = $CutsceneOverlay/DialogueMargin/DialoguePanel
@onready var cutscene_badge: PanelContainer = $CutsceneOverlay/DialogueMargin/DialoguePanel/DialogueVBox/SpeakerRow/CutsceneBadge
@onready var cutscene_badge_label: Label = $CutsceneOverlay/DialogueMargin/DialoguePanel/DialogueVBox/SpeakerRow/CutsceneBadge/CutsceneBadgeLabel
@onready var speaker_label: Label = $CutsceneOverlay/DialogueMargin/DialoguePanel/DialogueVBox/SpeakerRow/SpeakerLabel
@onready var mood_label: Label = $CutsceneOverlay/DialogueMargin/DialoguePanel/DialogueVBox/SpeakerRow/MoodLabel
@onready var beat_count_label: Label = $CutsceneOverlay/DialogueMargin/DialoguePanel/DialogueVBox/SpeakerRow/BeatCountLabel
@onready var dialogue_text: Label = $CutsceneOverlay/DialogueMargin/DialoguePanel/DialogueVBox/DialogueText
@onready var continue_hint: Label = $CutsceneOverlay/DialogueMargin/DialoguePanel/DialogueVBox/ContinueHint

@onready var pause_overlay: Control = $PauseOverlay
@onready var resume_btn: Button = $PauseOverlay/PauseCenter/PausePanel/PauseVBox/ResumeBtn
@onready var restart_btn: Button = $PauseOverlay/PauseCenter/PausePanel/PauseVBox/RestartBtn
@onready var pause_mute_btn: Button = $PauseOverlay/PauseCenter/PausePanel/PauseVBox/PauseMuteBtn
@onready var pause_how_to_btn: Button = $PauseOverlay/PauseCenter/PausePanel/PauseVBox/PauseHowToBtn
@onready var pause_menu_btn: Button = $PauseOverlay/PauseCenter/PausePanel/PauseVBox/PauseMenuBtn

@onready var how_to_overlay: Control = $HowToPlayOverlay
@onready var how_to_cards: VBoxContainer = $HowToPlayOverlay/HowToCenter/HowToPanel/HowToVBox/HowToScroll/HowToCards
@onready var how_to_play_now_btn: Button = $HowToPlayOverlay/HowToCenter/HowToPanel/HowToVBox/HowToButtons/HowToPlayNowBtn
@onready var how_to_close_btn: Button = $HowToPlayOverlay/HowToCenter/HowToPanel/HowToVBox/HowToButtons/HowToCloseBtn

const MAX_ACTIVE_POPUPS := 10
var _how_to_return_target: String = "title"

var _active_popups: Array[Dictionary] = []
var _banner_timer: float = 0.0
var _announcer_timer: float = 0.0
var _announcer_duration: float = 1.45
var _fever_pulse_t: float = 0.0
var _fever_ui_accum: float = 0.0
var _orbital_pulse_t: float = 0.0
var _low_ammo_pulse_t: float = 0.0
var _last_orbital_ready: int = -1
var _last_score: int = 0
var _last_pearls: int = -1
var _last_combo: int = 0
var _last_hp: int = 100
var _last_mag: int = -1
var _score_pop: float = 1.0
var _pearl_pop: float = 1.0
var _combo_pop: float = 1.0
var _hp_pop: float = 1.0
var _ammo_pop: float = 1.0
var _fever_fill_sb: StyleBoxFlat
var _fever_panel_sb: StyleBoxFlat
var _boss_fill_sb: StyleBoxFlat
var _reload_fill_sb: StyleBoxFlat
var _flash_alpha: float = 0.0
var _flash_color: Color = Color.WHITE
var _shop_cards: Dictionary = {}
var _ability_cards: Dictionary = {}
var _skin_cards: Dictionary = {}
var _preview_skin_id: String = "aviator"
var _preview_pivot: Node3D = null
var _preview_penguin_model: Node3D = null
var _preview_skin_accessories: Node3D = null
var _preview_fish: Node3D = null
var _preview_base_ring: MeshInstance3D = null
var _preview_ring_mat: StandardMaterial3D = null
var _preview_anim_t: float = 0.0
var _last_ammo_color_key: int = -1
var _last_reload_btn_text: String = ""
var _last_orbital_ab_id: String = ""

# Typewriter effect for cutscene dialogue
var _cutscene_full_text: String = ""
var _cutscene_char_f: float = 0.0
var _boss_active: bool = false

# Live non-blocking Story Mode character radio banter
var _radio_timer: float = 0.0
var _radio_duration: float = 3.6
var _radio_priority: int = 0
var _radio_queue: Array[Dictionary] = []


func _make_font(ttf_path: String) -> FontVariation:
	var fv := FontVariation.new()
	var base: Variant = load(ttf_path)
	if base is Font:
		fv.base_font = base
	var f1: Variant = load("res://assets/fonts/NotoSansSymbols2-Regular.ttf")
	var f2: Variant = load("res://assets/fonts/NotoEmoji-Regular.ttf")
	var fallbacks: Array[Font] = []
	if f1 is Font:
		fallbacks.append(f1)
	if f2 is Font:
		fallbacks.append(f2)
	fv.fallbacks = fallbacks
	return fv


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_is_touch = DisplayServer.is_touchscreen_available() or OS.has_feature("web_android") or OS.has_feature("web_ios")

	_display_font = _make_font("res://assets/fonts/LilitaOne-Regular.ttf")
	_body_font = _make_font("res://assets/fonts/VarelaRound-Regular.ttf")

	_build_shop_cards()
	_build_ability_cards()
	_build_skin_cards()
	_setup_skin_preview()
	_build_lore_entries()
	_build_how_to_cards()
	_apply_theme_styles()

	# Wire buttons
	start_btn.pressed.connect(_on_start_pressed)
	retry_btn.pressed.connect(_on_retry_pressed)
	next_chapter_btn.pressed.connect(_on_next_chapter_pressed)
	mute_btn.pressed.connect(_on_mute_pressed)
	pause_btn.pressed.connect(toggle_pause)
	resume_btn.pressed.connect(func() -> void: set_paused(false))
	restart_btn.pressed.connect(func() -> void:
		set_paused(false)
		_on_retry_pressed()
	)
	pause_mute_btn.pressed.connect(_on_mute_pressed)
	pause_how_to_btn.pressed.connect(func() -> void: _open_how_to_play("pause"))
	pause_menu_btn.pressed.connect(func() -> void:
		set_paused(false)
		_on_menu_pressed()
	)
	orbital_btn.pressed.connect(_on_orbital_pressed)
	reload_btn.pressed.connect(func() -> void: GameState.start_fish_reload(true))
	title_shop_btn.pressed.connect(func() -> void: _open_shop("title"))
	over_shop_btn.pressed.connect(func() -> void: _open_shop("gameover"))
	shop_back_btn.pressed.connect(_close_shop)
	title_skins_btn.pressed.connect(_open_skins)
	skins_back_btn.pressed.connect(_close_skins)
	preview_action_btn.pressed.connect(_on_preview_action_pressed)
	title_ranks_btn.pressed.connect(_open_ranks)
	ranks_back_btn.pressed.connect(_close_ranks)
	title_daily_board_btn.pressed.connect(_open_daily)
	daily_back_btn.pressed.connect(_close_daily)
	daily_play_btn.pressed.connect(_on_daily_play_pressed)
	daily_reload_btn.pressed.connect(_on_daily_reload_pressed)
	title_lore_btn.pressed.connect(_open_lore)
	title_how_to_btn.pressed.connect(func() -> void: _open_how_to_play("title"))
	lore_back_btn.pressed.connect(_close_lore)
	how_to_play_now_btn.pressed.connect(_on_how_to_play_now_pressed)
	how_to_close_btn.pressed.connect(_close_how_to_play)
	story_back_btn.pressed.connect(_close_story)
	streak_claim_btn.pressed.connect(_close_streak)
	skip_cutscene_btn.pressed.connect(_on_skip_cutscene_pressed)
	menu_btn.pressed.connect(_on_menu_pressed)

	world_antarctic_btn.pressed.connect(func() -> void: _on_world_btn(GameState.WorldId.ANTARCTIC))
	world_volcanic_btn.pressed.connect(func() -> void: _on_world_btn(GameState.WorldId.VOLCANIC))
	world_neon_btn.pressed.connect(func() -> void: _on_world_btn(GameState.WorldId.NEON_ABYSS))

	mode_classic_btn.pressed.connect(func() -> void: _on_mode_btn(GameState.GameMode.CLASSIC))
	mode_blitz_btn.pressed.connect(func() -> void: _on_mode_btn(GameState.GameMode.BLITZ))
	mode_boss_btn.pressed.connect(func() -> void: _on_mode_btn(GameState.GameMode.BOSS_RUSH))
	mode_endless_btn.pressed.connect(func() -> void: _on_mode_btn(GameState.GameMode.ENDLESS))
	mode_daily_btn.pressed.connect(func() -> void: _on_mode_btn(GameState.GameMode.DAILY))
	mode_story_btn.pressed.connect(_open_story)

	btn_left.button_down.connect(func() -> void: _emit_strafe(-1.0))
	btn_left.button_up.connect(func() -> void: _emit_strafe(0.0))
	btn_right.button_down.connect(func() -> void: _emit_strafe(1.0))
	btn_right.button_up.connect(func() -> void: _emit_strafe(0.0))

	touch_controls.visible = false
	if _is_touch:
		controls_hint.text = "Hold & Release to Aim/Throw • Tap RELOAD (Gold Bar!) • Tap Special Ability • ❚❚ Pause"
	else:
		controls_hint.text = "Hold & Release to Aim/Throw • Right-Click: Cancel/Reload • R: Reload • A/D: Move • E: Ability • Esc/P: Pause"

	# Connect GameState signals
	GameState.score_changed.connect(_on_score_changed)
	GameState.pearls_changed.connect(_on_pearls_changed)
	GameState.upgrades_changed.connect(_refresh_shop_cards)
	GameState.ability_changed.connect(_on_ability_changed)
	GameState.skin_changed.connect(_on_skin_changed)
	GameState.world_changed.connect(_on_world_changed)
	GameState.mode_changed.connect(_on_mode_changed)
	GameState.combo_changed.connect(_on_combo_changed)
	GameState.wave_changed.connect(_on_wave_changed)
	GameState.seals_changed.connect(_on_seals_changed)
	GameState.blitz_time_changed.connect(_on_blitz_time_changed)
	GameState.hp_changed.connect(_on_hp_changed)
	GameState.powerup_updated.connect(_on_powerup_updated)
	GameState.boss_hp_changed.connect(_on_boss_hp_changed)
	GameState.game_started.connect(_on_game_started)
	GameState.game_over_triggered.connect(_on_game_over)
	GameState.returned_to_title.connect(_on_returned_to_title)
	GameState.wave_cleared.connect(_on_wave_cleared)
	GameState.event_banner_requested.connect(_on_event_banner)
	GameState.screen_flash_requested.connect(_on_screen_flash)
	GameState.popup_requested.connect(_on_popup_requested)
	GameState.fever_updated.connect(_on_fever_updated)
	GameState.announcer_callout_requested.connect(_on_announcer_callout)
	GameState.ultimate_updated.connect(_on_ultimate_updated)
	GameState.daily_streak_popup_requested.connect(_on_daily_streak_popup)
	GameState.badge_unlocked.connect(_on_badge_unlocked)
	GameState.mastery_updated.connect(_refresh_rank_banner)
	GameState.story_progress_changed.connect(_refresh_story_cards)
	GameState.story_objective_changed.connect(_on_story_objective_changed)
	GameState.story_banter_requested.connect(_on_story_banter)
	GameState.fish_ammo_changed.connect(_on_fish_ammo_changed)
	GameState.reload_completed.connect(_on_reload_completed)

	# Initial UI state
	_reset_gameplay_hud()
	title_overlay.visible = true
	story_overlay.visible = false
	daily_overlay.visible = false
	ranks_overlay.visible = false
	skins_overlay.visible = false
	lore_overlay.visible = false
	shop_overlay.visible = false
	streak_overlay.visible = false
	game_over_overlay.visible = false
	cutscene_overlay.visible = false
	pause_overlay.visible = false
	how_to_overlay.visible = false

	_on_score_changed(GameState.score, GameState.best_score)
	_on_pearls_changed(GameState.pearls, GameState.run_pearls)
	_on_hp_changed(GameState.ledge_hp, GameState.max_ledge_hp)
	_refresh_selector_highlights()
	_refresh_rank_banner()
	_refresh_shop_cards()
	_refresh_ability_cards()
	_refresh_skin_cards()
	_refresh_story_cards()


func set_strafe_callback(cb: Callable) -> void:
	_strafe_callback = cb


func set_cutscene_callbacks(advance_cb: Callable, skip_cb: Callable) -> void:
	_cutscene_advance_cb = advance_cb
	_cutscene_skip_cb = skip_cb


func _emit_strafe(dir: float) -> void:
	if _strafe_callback.is_valid():
		_strafe_callback.call(dir)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game") and not event.is_echo():
		if how_to_overlay.visible:
			_close_how_to_play()
			get_viewport().set_input_as_handled()
			return
		if GameState.phase == GameState.Phase.PLAYING and not cutscene_overlay.visible:
			toggle_pause()
			get_viewport().set_input_as_handled()


func toggle_pause() -> void:
	if GameState.phase != GameState.Phase.PLAYING or cutscene_overlay.visible:
		return
	set_paused(not get_tree().paused)


func set_paused(paused: bool) -> void:
	get_tree().paused = paused
	pause_overlay.visible = paused
	if paused:
		AudioManager.play_sfx("click", -3.0, 0.92, 0.98)
	else:
		AudioManager.play_sfx("click", -3.0, 1.02, 1.08)


func _on_orbital_pressed() -> void:
	GameState.try_trigger_ultimate()


func _on_skip_cutscene_pressed() -> void:
	if _cutscene_skip_cb.is_valid():
		_cutscene_skip_cb.call()


func show_cutscene_beat(speaker: String, mood: String, accent: Color, text: String, idx: int, total: int, speaker_id: String = "narrator") -> void:
	_reset_gameplay_hud()
	cutscene_overlay.visible = true
	if speaker_id == "barnaby" or speaker_id == "pippin":
		AudioManager.play_radio_chatter(speaker_id, "", 1)

	var prof := StoryData.get_speaker_profile(speaker_id)
	var badge_txt := str(prof.get("badge", "★"))
	var badge_bg: Color = prof.get("bg", Color(0.08, 0.14, 0.28, 0.95)) as Color
	cutscene_badge_label.text = badge_txt
	cutscene_badge_label.add_theme_color_override("font_color", accent.lightened(0.25))
	cutscene_badge.add_theme_stylebox_override("panel", _make_panel_style(badge_bg, accent, 10, 2))

	speaker_label.text = speaker
	speaker_label.add_theme_color_override("font_color", accent)
	mood_label.text = ("[%s]" % mood) if not mood.is_empty() else ""
	beat_count_label.text = "%d / %d" % [idx, total]
	dialogue_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.08, 0.18, 0.94), accent, 16, 3))
	_cutscene_full_text = text
	_cutscene_char_f = 0.0
	dialogue_text.text = ""


func hide_cutscene() -> void:
	cutscene_overlay.visible = false
	if GameState.phase == GameState.Phase.PLAYING:
		hud_bar.visible = true
		story_objective_holder.visible = (GameState.selected_mode == GameState.GameMode.STORY)
		fever_holder.visible = true
		boss_holder.visible = _boss_active
		ammo_panel.visible = true
		orbital_btn.visible = true
		touch_controls.visible = _is_touch


func _make_panel_style(bg: Color, border: Color, radius: int = 14, border_w: int = 3) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(0.0, 0.05, 0.14, 0.42)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	return sb


func _style_button(btn: Button, bg: Color, hover: Color, pressed: Color, border: Color, font_size: int) -> void:
	btn.add_theme_font_override("font", _display_font)
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.85))
	btn.add_theme_color_override("font_disabled_color", Color(0.65, 0.72, 0.82, 0.75))
	btn.add_theme_color_override("font_outline_color", Color(0.05, 0.12, 0.24, 0.9))
	btn.add_theme_constant_override("outline_size", 4)
	btn.add_theme_stylebox_override("normal", _make_panel_style(bg, border, 14, 3))
	btn.add_theme_stylebox_override("hover", _make_panel_style(hover, Color(1.0, 0.96, 0.65), 14, 3))
	btn.add_theme_stylebox_override("pressed", _make_panel_style(pressed, border, 14, 3))
	btn.add_theme_stylebox_override("disabled", _make_panel_style(Color(0.14, 0.18, 0.26, 0.78), Color(0.32, 0.40, 0.52, 0.6), 14, 2))


func _build_shop_cards() -> void:
	for c in upgrade_grid.get_children():
		c.queue_free()
	_shop_cards.clear()

	var order: Array[String] = ["blast", "throw", "armor", "greed"]
	for key: String in order:
		var def: Dictionary = GameState.UPGRADE_DEFS[key]
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(300, 0)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.20, 0.36, 0.92), Color(0.36, 0.82, 1.0, 0.85), 14, 2))

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		card.add_child(vb)

		var top_row := HBoxContainer.new()
		vb.add_child(top_row)

		var name_lbl := Label.new()
		name_lbl.text = str(def["name"])
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_font_override("font", _display_font)
		name_lbl.add_theme_font_size_override("font_size", 20)
		name_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.28))
		top_row.add_child(name_lbl)

		var lv_lbl := Label.new()
		lv_lbl.text = "LV 0/5"
		lv_lbl.add_theme_font_override("font", _display_font)
		lv_lbl.add_theme_font_size_override("font_size", 17)
		lv_lbl.add_theme_color_override("font_color", Color(0.55, 0.96, 1.0))
		top_row.add_child(lv_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = str(def["desc"])
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_override("font", _body_font)
		desc_lbl.add_theme_font_size_override("font_size", 14)
		desc_lbl.add_theme_color_override("font_color", Color(0.84, 0.94, 1.0))
		vb.add_child(desc_lbl)

		var bar := ProgressBar.new()
		bar.max_value = float(def["max_level"])
		bar.value = 0.0
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 12)
		var b_bg := StyleBoxFlat.new()
		b_bg.bg_color = Color(0.04, 0.09, 0.18, 0.95)
		b_bg.set_corner_radius_all(6)
		var b_fill := StyleBoxFlat.new()
		b_fill.bg_color = Color(0.24, 0.92, 1.0)
		b_fill.set_corner_radius_all(6)
		bar.add_theme_stylebox_override("background", b_bg)
		bar.add_theme_stylebox_override("fill", b_fill)
		vb.add_child(bar)

		var buy_btn := Button.new()
		buy_btn.focus_mode = Control.FOCUS_NONE
		buy_btn.text = "BUY • 15 PEARLS"
		buy_btn.custom_minimum_size = Vector2(0, 44 if not _is_touch else 58)
		_style_button(buy_btn, Color(0.14, 0.56, 0.34), Color(0.18, 0.72, 0.42), Color(0.10, 0.42, 0.24), Color(0.42, 1.0, 0.68), 18)
		buy_btn.pressed.connect(func() -> void: _on_buy_upgrade(key))
		vb.add_child(buy_btn)

		upgrade_grid.add_child(card)
		_shop_cards[key] = {"lv": lv_lbl, "bar": bar, "btn": buy_btn}


func _refresh_shop_cards() -> void:
	shop_pearl_val.text = "%d PEARLS" % GameState.pearls
	title_shop_btn.text = "SHOP (%d)" % GameState.pearls
	for key: String in _shop_cards.keys():
		var refs: Dictionary = _shop_cards[key]
		var lv := GameState.get_upgrade_level(key)
		var max_lv: int = int(GameState.UPGRADE_DEFS[key]["max_level"])
		var cost := GameState.get_upgrade_cost(key)
		var lv_lbl: Label = refs["lv"]
		var bar: ProgressBar = refs["bar"]
		var btn: Button = refs["btn"]
		lv_lbl.text = "LV %d/%d" % [lv, max_lv]
		bar.value = float(lv)
		if cost < 0:
			btn.text = "MAXED!"
			btn.disabled = true
		else:
			btn.text = "UPGRADE • %d PEARLS" % cost
			btn.disabled = GameState.pearls < cost


func _on_buy_upgrade(key: String) -> void:
	if GameState.buy_upgrade(key):
		AudioManager.play_sfx("coin", -1.5, 1.02, 1.12)
		_refresh_shop_cards()


func _build_ability_cards() -> void:
	for c in abilities_grid.get_children():
		c.queue_free()
	_ability_cards.clear()

	for aid: String in GameState.ABILITY_ORDER:
		var def: Dictionary = GameState.ABILITY_DEFS[aid]
		var accent: Color = def["accent"]
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(300, 0)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.14, 0.28, 0.92), accent, 14, 2))

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		card.add_child(vb)

		var name_lbl := Label.new()
		name_lbl.text = str(def["name"])
		name_lbl.add_theme_font_override("font", _display_font)
		name_lbl.add_theme_font_size_override("font_size", 19)
		name_lbl.add_theme_color_override("font_color", accent.lightened(0.22))
		vb.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = str(def["desc"])
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_override("font", _body_font)
		desc_lbl.add_theme_font_size_override("font_size", 13)
		desc_lbl.add_theme_color_override("font_color", Color(0.86, 0.94, 1.0))
		vb.add_child(desc_lbl)

		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(0, 42 if not _is_touch else 54)
		btn.pressed.connect(func() -> void: _on_ability_card_pressed(aid))
		vb.add_child(btn)

		abilities_grid.add_child(card)
		_ability_cards[aid] = {"card": card, "btn": btn, "accent": accent}


func _refresh_ability_cards() -> void:
	for aid: String in _ability_cards.keys():
		var refs: Dictionary = _ability_cards[aid]
		var card: PanelContainer = refs["card"]
		var btn: Button = refs["btn"]
		var accent: Color = refs["accent"]
		var unlocked := GameState.is_ability_unlocked(aid)
		var equipped := (GameState.selected_ability == aid)
		var cost: int = int(GameState.ABILITY_DEFS[aid]["cost"])

		if equipped:
			card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.10, 0.24, 0.42, 0.96), Color(1.0, 0.92, 0.28), 14, 3))
			btn.text = "EQUIPPED"
			btn.disabled = true
			_style_button(btn, Color(0.16, 0.48, 0.34), Color(0.16, 0.48, 0.34), Color(0.16, 0.48, 0.34), Color(0.45, 1.0, 0.68), 16)
		elif unlocked:
			card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.16, 0.30, 0.92), accent, 14, 2))
			btn.text = "EQUIP"
			btn.disabled = false
			_style_button(btn, Color(0.14, 0.46, 0.68), Color(0.20, 0.60, 0.86), Color(0.10, 0.34, 0.52), Color(0.50, 0.94, 1.0), 16)
		else:
			card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.11, 0.22, 0.88), accent.darkened(0.25), 14, 2))
			btn.text = "UNLOCK • %d PEARLS" % cost
			btn.disabled = GameState.pearls < cost
			_style_button(btn, Color(0.54, 0.22, 0.48), Color(0.70, 0.30, 0.62), Color(0.38, 0.14, 0.34), accent, 15)


func _on_ability_card_pressed(aid: String) -> void:
	var was_unlocked := GameState.is_ability_unlocked(aid)
	if GameState.select_or_unlock_ability(aid):
		AudioManager.play_sfx("powerup" if not was_unlocked else "click", -1.5, 1.0, 1.1)
		_refresh_ability_cards()


func _on_ability_changed(_aid: String) -> void:
	_refresh_ability_cards()
	_on_ultimate_updated(GameState.ultimate_charge, GameState.is_ultimate_ready())


func _setup_skin_preview() -> void:
	if skin_preview_viewport == null:
		return
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.84, 0.92, 1.0)
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	skin_preview_viewport.add_child(we)

	var light := DirectionalLight3D.new()
	light.shadow_enabled = false
	light.light_color = Color(1.0, 0.96, 0.90)
	light.light_energy = 1.05
	light.rotation_degrees = Vector3(-32.0, 32.0, 0.0)
	skin_preview_viewport.add_child(light)

	var cam := Camera3D.new()
	cam.fov = 40.0
	cam.position = Vector3(0.0, 2.02, 5.75)
	skin_preview_viewport.add_child(cam)
	cam.look_at(Vector3(0.0, 1.18, 0.0), Vector3.UP)

	_preview_pivot = Node3D.new()
	_preview_pivot.name = "PreviewPivot"
	_preview_pivot.rotation.y = PI
	skin_preview_viewport.add_child(_preview_pivot)

	_preview_penguin_model = PENGUIN_GLB.instantiate() as Node3D
	if _preview_penguin_model != null:
		_preview_penguin_model.rotation_degrees = Vector3.ZERO
		_preview_penguin_model.scale = Vector3(1.15, 1.15, 1.15)
		TexCache.disable_shadows_recursive(_preview_penguin_model)
		_preview_pivot.add_child(_preview_penguin_model)

	_preview_skin_accessories = Node3D.new()
	_preview_skin_accessories.name = "PreviewAccessories"
	_preview_pivot.add_child(_preview_skin_accessories)

	# Glowing accent pedestal ring under the penguin
	_preview_base_ring = MeshInstance3D.new()
	var prm := TorusMesh.new()
	prm.inner_radius = 1.02
	prm.outer_radius = 1.20
	prm.rings = 20
	prm.ring_segments = 5
	_preview_ring_mat = StandardMaterial3D.new()
	_preview_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_preview_ring_mat.albedo_color = Color(0.96, 0.56, 0.18)
	prm.material = _preview_ring_mat
	_preview_base_ring.mesh = prm
	_preview_base_ring.position = Vector3(0.0, 0.06, 0.0)
	_preview_base_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skin_preview_viewport.add_child(_preview_base_ring)

	# Floating signature Fish Grenade orbiting right beside the penguin
	_preview_fish = FISH_GLB.instantiate() as Node3D
	if _preview_fish != null:
		_preview_fish.name = "PreviewFish"
		_preview_fish.position = Vector3(1.18, 1.38, -0.35)
		_preview_fish.scale = Vector3(0.86, 0.86, 0.86)
		TexCache.disable_shadows_recursive(_preview_fish)
		_preview_pivot.add_child(_preview_fish)

	_preview_skin_id = GameState.selected_skin
	_update_skin_preview(_preview_skin_id)
	skin_preview_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _update_skin_preview(sid: String) -> void:
	if not GameState.SKIN_DEFS.has(sid):
		sid = "aviator"
	_preview_skin_id = sid
	if _preview_penguin_model != null and _preview_skin_accessories != null:
		PENGUIN_SCRIPT.apply_skin_to(_preview_penguin_model, _preview_skin_accessories, sid)
		PENGUIN_SCRIPT.animate_skin_accessories(_preview_skin_accessories, sid, _preview_anim_t, false)

	var def: Dictionary = GameState.SKIN_DEFS[sid]
	var accent: Color = def["accent"]
	if _preview_ring_mat != null:
		_preview_ring_mat.albedo_color = accent.lightened(0.18)
	if _preview_fish != null:
		PENGUIN_SCRIPT._set_mat_rec_static(_preview_fish, PENGUIN_SCRIPT.get_skin_grenade_material(sid))
	var tag := str(def.get("tag", ""))
	var traits := str(def.get("traits", ""))
	preview_name_label.text = "[%s] %s" % [tag, str(def["name"])] if not tag.is_empty() else str(def["name"])
	preview_name_label.add_theme_color_override("font_color", accent.lightened(0.24))
	preview_desc_label.text = "%s\n%s" % [str(def["desc"]), traits] if not traits.is_empty() else str(def["desc"])

	var unlocked := GameState.is_skin_unlocked(sid)
	var equipped := (GameState.selected_skin == sid)
	var cost: int = int(def["cost"])
	if equipped:
		preview_action_btn.text = "EQUIPPED"
		preview_action_btn.disabled = true
		_style_button(preview_action_btn, Color(0.16, 0.48, 0.34), Color(0.16, 0.48, 0.34), Color(0.16, 0.48, 0.34), Color(0.45, 1.0, 0.68), 16)
	elif unlocked:
		preview_action_btn.text = "EQUIP SKIN"
		preview_action_btn.disabled = false
		_style_button(preview_action_btn, Color(0.14, 0.46, 0.68), Color(0.20, 0.60, 0.86), Color(0.10, 0.34, 0.52), Color(0.50, 0.94, 1.0), 16)
	else:
		preview_action_btn.text = "UNLOCK • %dP" % cost
		preview_action_btn.disabled = GameState.pearls < cost
		_style_button(preview_action_btn, Color(0.58, 0.32, 0.10), Color(0.76, 0.44, 0.14), Color(0.42, 0.22, 0.06), Color(1.0, 0.84, 0.32), 16)


func _on_preview_action_pressed() -> void:
	var was_unlocked := GameState.is_skin_unlocked(_preview_skin_id)
	if GameState.select_or_unlock_skin(_preview_skin_id):
		AudioManager.play_sfx("coin" if not was_unlocked else "click", -1.5, 1.0, 1.1)
		_refresh_skin_cards()
		_update_skin_preview(_preview_skin_id)


func _build_skin_cards() -> void:
	for c in skins_grid.get_children():
		c.queue_free()
	_skin_cards.clear()

	for sid: String in GameState.SKIN_ORDER:
		var def: Dictionary = GameState.SKIN_DEFS[sid]
		var accent: Color = def["accent"]
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(235, 0)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.16, 0.30, 0.92), accent, 14, 2))

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 5)
		card.add_child(vb)

		var name_lbl := Label.new()
		name_lbl.text = str(def["name"])
		name_lbl.add_theme_font_override("font", _display_font)
		name_lbl.add_theme_font_size_override("font_size", 16)
		name_lbl.add_theme_color_override("font_color", accent.lightened(0.25))
		vb.add_child(name_lbl)

		var cost_lbl := Label.new()
		var cost: int = int(def["cost"])
		var stag := str(def.get("tag", ""))
		var price_txt := "FREE" if cost == 0 else ("%d PEARLS" % cost)
		cost_lbl.text = "%s • %s" % [stag, price_txt] if not stag.is_empty() else price_txt
		cost_lbl.add_theme_font_override("font", _body_font)
		cost_lbl.add_theme_font_size_override("font_size", 12)
		cost_lbl.add_theme_color_override("font_color", Color(0.76, 0.90, 1.0))
		vb.add_child(cost_lbl)

		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(0, 38 if not _is_touch else 50)
		btn.pressed.connect(func() -> void: _on_skin_card_pressed(sid))
		vb.add_child(btn)

		skins_grid.add_child(card)
		_skin_cards[sid] = {"card": card, "btn": btn, "accent": accent}


func _refresh_skin_cards() -> void:
	skins_pearl_val.text = "%d PEARLS" % GameState.pearls
	for sid: String in _skin_cards.keys():
		var refs: Dictionary = _skin_cards[sid]
		var btn: Button = refs["btn"]
		var card: PanelContainer = refs["card"]
		var accent: Color = refs["accent"]
		var unlocked := GameState.is_skin_unlocked(sid)
		var equipped := (GameState.selected_skin == sid)
		var is_preview := (_preview_skin_id == sid)
		var cost: int = int(GameState.SKIN_DEFS[sid]["cost"])

		if is_preview:
			card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.12, 0.24, 0.44, 0.96), Color(1.0, 0.92, 0.28), 14, 3))
		elif equipped:
			card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.22, 0.36, 0.95), Color(0.42, 1.0, 0.68), 14, 2))
		else:
			card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.13, 0.26, 0.90), accent.darkened(0.15), 14, 2))

		btn.disabled = false
		if equipped:
			btn.text = "EQUIPPED"
			_style_button(btn, Color(0.16, 0.48, 0.34), Color(0.22, 0.60, 0.42), Color(0.12, 0.38, 0.26), Color(0.45, 1.0, 0.68), 14)
		elif unlocked:
			btn.text = "PREVIEW / EQUIP"
			_style_button(btn, Color(0.14, 0.46, 0.68), Color(0.20, 0.60, 0.86), Color(0.10, 0.34, 0.52), Color(0.50, 0.94, 1.0), 14)
		else:
			btn.text = "PREVIEW • %dP" % cost
			_style_button(btn, Color(0.42, 0.24, 0.12), Color(0.58, 0.34, 0.16), Color(0.32, 0.18, 0.08), accent, 14)


func _on_skin_card_pressed(sid: String) -> void:
	AudioManager.play_sfx("click", -3.0, 1.0, 1.08)
	_update_skin_preview(sid)
	_refresh_skin_cards()


func _refresh_story_cards() -> void:
	if story_list == null:
		return
	var story_sub: Label = get_node_or_null("StoryOverlay/StoryPanel/StoryVBox/StorySub")
	if story_sub != null:
		var cleared_n := GameState.story_chapters_cleared.size()
		story_sub.text = "Story Progress: %d / 5 Chapters Cleared • Each chapter features unique stages, atmosphere & cutscenes!" % cleared_n

	for c in story_list.get_children():
		c.queue_free()

	for ch: Dictionary in StoryData.CHAPTERS:
		var ch_num: int = int(ch["num"])
		var accent: Color = ch["accent"]
		var cleared: bool = GameState.story_chapters_cleared.has(ch_num)
		var unlocked: bool = ch_num <= GameState.story_unlocked_chapter
		var summary_tag: String = str(ch.get("summary_tag", str(GameState.WORLD_NAMES.get(int(ch["world_id"]), "Antarctic Ledge"))))

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var border_c := Color(0.36, 1.0, 0.62) if cleared else (accent if unlocked else Color(0.30, 0.38, 0.48))
		card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.14, 0.28, 0.94), border_c, 14, 2))

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		card.add_child(hb)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 3)
		hb.add_child(vb)

		var t_lbl := Label.new()
		var status_str := " [CLEARED]" if cleared else (" [LOCKED]" if not unlocked else " [NEXT]")
		t_lbl.text = str(ch["title"]) + status_str
		t_lbl.add_theme_font_override("font", _display_font)
		t_lbl.add_theme_font_size_override("font_size", 20)
		t_lbl.add_theme_color_override("font_color", accent.lightened(0.2) if unlocked else Color(0.55, 0.62, 0.72))
		vb.add_child(t_lbl)

		var s_lbl := Label.new()
		s_lbl.text = "%s\n%s • Reward: +%d Pearls" % [str(ch["subtitle"]), summary_tag, int(ch["pearl_reward"])]
		s_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		s_lbl.add_theme_font_override("font", _body_font)
		s_lbl.add_theme_font_size_override("font_size", 14)
		s_lbl.add_theme_color_override("font_color", Color(0.86, 0.94, 1.0) if unlocked else Color(0.55, 0.62, 0.72))
		vb.add_child(s_lbl)

		var play_b := Button.new()
		play_b.focus_mode = Control.FOCUS_NONE
		play_b.custom_minimum_size = Vector2(130, 44 if not _is_touch else 56)
		play_b.text = "REPLAY" if cleared else ("PLAY" if unlocked else "LOCKED")
		play_b.disabled = not unlocked
		_style_button(play_b, Color(0.92, 0.42, 0.10) if not cleared else Color(0.14, 0.54, 0.44), Color(1.0, 0.58, 0.16), Color(0.75, 0.30, 0.06), border_c, 18)
		play_b.pressed.connect(func() -> void:
			AudioManager.play_sfx("click", -3.0, 1.0, 1.06)
			story_overlay.visible = false
			GameState.start_story_chapter(ch_num)
		)
		hb.add_child(play_b)

		story_list.add_child(card)


func _refresh_daily_overlay() -> void:
	var info := GameState.get_daily_challenge_info()
	var mod_def: Dictionary = info["modifier"]
	var world_name: String = str(GameState.WORLD_NAMES.get(int(info["world_id"]), "Antarctic Ledge"))
	daily_date_mod_label.text = "%s • %s • %s" % [str(info["date_str"]), world_name.to_upper(), str(mod_def["name"])]
	daily_mod_desc_label.text = str(mod_def["desc"])
	daily_medals_label.text = "GOLD: %d (+50P)  •  SILVER: %d (+30P)  •  BRONZE: %d (+15P)" % [
		int(info["gold_score"]), int(info["silver_score"]), int(info["bronze_score"])
	]
	var best_today := GameState.get_daily_player_best()
	var claimed := GameState.get_daily_claimed_medals()
	var medals_txt := "NONE YET"
	if not claimed.is_empty():
		var upper_m: Array[String] = []
		for m: String in claimed:
			upper_m.append(m.to_upper())
		medals_txt = ", ".join(upper_m)
	daily_status_label.text = "TODAY'S BEST: %d\nMEDALS CLAIMED: %s\nDAILY GOLD MEDALS EARNED: %d" % [
		best_today, medals_txt, GameState.daily_golds_earned
	]


func _on_daily_reload_pressed() -> void:
	AudioManager.play_sfx("click", -2.5, 1.05, 1.14)
	_refresh_daily_overlay()


func _refresh_ranks_overlay() -> void:
	var rinfo := GameState.get_mastery_rank_info()
	var r_name: String = str(rinfo["name"])
	var r_col: Color = rinfo["color"]
	var xp: int = int(rinfo["xp"])
	var next_xp: int = int(rinfo["next_xp"])
	ranks_header_label.text = ("%s — %d XP (MAX RANK!)" % [r_name, xp]) if bool(rinfo["is_max"]) else ("%s — %d / %d XP" % [r_name, xp, next_xp])
	ranks_header_label.add_theme_color_override("font_color", r_col)
	ranks_xp_bar.value = float(rinfo["progress"]) * 100.0
	ranks_stats_label.text = "Orcas Blasted: %d  •  Bosses Slain: %d  •  Best Endless: Wave %d  •  Streak: %d Day(s)  •  Story: %d/5" % [
		GameState.total_kills, GameState.bosses_defeated, GameState.endless_best_wave, GameState.daily_streak, GameState.story_chapters_cleared.size()
	]

	for c in badges_grid.get_children():
		c.queue_free()

	for bid: String in GameState.BADGE_ORDER:
		var def: Dictionary = GameState.BADGE_DEFS[bid]
		var unlocked: bool = GameState.unlocked_badges.has(bid)
		var col: Color = def["color"] if unlocked else Color(0.36, 0.44, 0.54)

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.20, 0.36, 0.95) if unlocked else Color(0.05, 0.10, 0.20, 0.85), col, 12, 2))

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 2)
		card.add_child(vb)

		var nl := Label.new()
		nl.text = ("★ " + str(def["name"])) if unlocked else ("🔒 " + str(def["name"]))
		nl.add_theme_font_override("font", _display_font)
		nl.add_theme_font_size_override("font_size", 17)
		nl.add_theme_color_override("font_color", col.lightened(0.18) if unlocked else Color(0.55, 0.64, 0.76))
		vb.add_child(nl)

		var dl := Label.new()
		dl.text = str(def["desc"]) + (" (+25P)" if not unlocked else " • UNLOCKED!")
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.add_theme_font_override("font", _body_font)
		dl.add_theme_font_size_override("font_size", 13)
		dl.add_theme_color_override("font_color", Color(0.88, 0.95, 1.0) if unlocked else Color(0.54, 0.62, 0.72))
		vb.add_child(dl)

		badges_grid.add_child(card)


func _refresh_rank_banner() -> void:
	if rank_banner_label == null:
		return
	var rinfo := GameState.get_mastery_rank_info()
	rank_banner_label.text = "RANK: %s  •  STREAK: %d DAY(S)  •  BADGES: %d/%d" % [
		str(rinfo["name"]), GameState.daily_streak, GameState.unlocked_badges.size(), GameState.BADGE_ORDER.size()
	]
	rank_banner_label.add_theme_color_override("font_color", rinfo["color"] as Color)


func _build_lore_entries() -> void:
	for c in lore_list.get_children():
		c.queue_free()

	for entry: Dictionary in GameState.LORE_ENTRIES:
		var col: Color = entry["color"]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.16, 0.30, 0.92), col, 14, 2))

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		card.add_child(vb)

		var hdr_row := HBoxContainer.new()
		vb.add_child(hdr_row)

		var title_lbl := Label.new()
		title_lbl.text = str(entry["title"])
		title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_lbl.add_theme_font_override("font", _display_font)
		title_lbl.add_theme_font_size_override("font_size", 20)
		title_lbl.add_theme_color_override("font_color", col)
		hdr_row.add_child(title_lbl)

		var tag_lbl := Label.new()
		tag_lbl.text = "[%s]" % str(entry["tag"])
		tag_lbl.add_theme_font_override("font", _display_font)
		tag_lbl.add_theme_font_size_override("font_size", 14)
		tag_lbl.add_theme_color_override("font_color", Color(0.72, 0.90, 1.0))
		hdr_row.add_child(tag_lbl)

		var body_lbl := Label.new()
		body_lbl.text = str(entry["body"])
		body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body_lbl.add_theme_font_override("font", _body_font)
		body_lbl.add_theme_font_size_override("font_size", 15)
		body_lbl.add_theme_color_override("font_color", Color(0.90, 0.95, 1.0))
		vb.add_child(body_lbl)

		lore_list.add_child(card)


func _build_how_to_cards() -> void:
	for c in how_to_cards.get_children():
		c.queue_free()

	var cards: Array[Dictionary] = [
		{
			"title": "1. HOLD & RELEASE TO THROW",
			"color": Color(1.0, 0.88, 0.28),
			"body": "Hold and drag on the ocean to lock in your glowing arc, then release to lob 1 fish grenade. Release carefully — every fish counts!" if _is_touch else "Hold Left-Click (or Space) and move your aim to line up the glowing arc, then release to lob 1 fish grenade. Right-Click while holding cancels your throw.",
		},
		{
			"title": "2. MOVE & DODGE",
			"color": Color(0.42, 0.96, 1.0),
			"body": "Use the on-screen Left / Right arrows to slide along the ice ledge and get cleaner shot angles." if _is_touch else "Press A / D or Left / Right Arrow keys to slide along the ice ledge and dodge orca pressure.",
		},
		{
			"title": "3. RELOAD & GOLD BAR",
			"color": Color(0.45, 1.0, 0.68),
			"body": "You carry limited fish. Tap RELOAD to refill — tap again when the needle hits the GOLD BAR for +2 bonus fish!" if _is_touch else "You carry limited fish. Press R, Right-Click, or click RELOAD — press again inside the GOLD BAR for +2 bonus fish!",
		},
		{
			"title": "4. SPECIAL ABILITIES & SHOP",
			"color": Color(0.95, 0.56, 1.0),
			"body": "Earn Pearls by blasting orcas & rescuing baby seals. Unlock Aegis Shield, Cryo Nova, Fish Barrage & Orbital Cannon in the Shop, then tap the Ability button!",
		},
		{
			"title": "5. QUICK TIPS & PAUSE",
			"color": Color(1.0, 0.64, 0.30),
			"body": "Shoot Ice Mines for chain explosions, hit Supply Crates for power-ups, land Direct Hits to refund ammo, and press ❚❚ or Esc / P anytime to pause.",
		},
	]

	for entry: Dictionary in cards:
		var col: Color = entry["color"]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.16, 0.30, 0.94), col, 12, 2))

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 3)
		card.add_child(vb)

		var title_lbl := Label.new()
		title_lbl.text = str(entry["title"])
		title_lbl.add_theme_font_override("font", _display_font)
		title_lbl.add_theme_font_size_override("font_size", 18)
		title_lbl.add_theme_color_override("font_color", col)
		vb.add_child(title_lbl)

		var body_lbl := Label.new()
		body_lbl.text = str(entry["body"])
		body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body_lbl.add_theme_font_override("font", _body_font)
		body_lbl.add_theme_font_size_override("font_size", 14)
		body_lbl.add_theme_color_override("font_color", Color(0.90, 0.96, 1.0))
		vb.add_child(body_lbl)

		how_to_cards.add_child(card)


func _apply_theme_styles() -> void:
	var hud_font_sz := 26 if _is_touch else 20
	var sub_font_sz := 20 if _is_touch else 15

	var panel_bg := Color(0.06, 0.16, 0.30, 0.86)
	var panel_border := Color(0.45, 0.88, 1.0, 0.92)
	for p_path: String in [
		"RootMargin/MainVBox/TopBar/ScorePanel",
		"RootMargin/MainVBox/TopBar/PearlPanel",
		"RootMargin/MainVBox/TopBar/WavePanel",
		"RootMargin/MainVBox/TopBar/SealsPanel",
		"RootMargin/MainVBox/TopBar/HealthPanel",
	]:
		var p: PanelContainer = get_node_or_null(p_path)
		if p != null:
			p.add_theme_stylebox_override("panel", _make_panel_style(panel_bg, panel_border, 14, 2))

	for lbl: Label in [score_label, pearl_label, wave_label, seals_label, hp_value_label]:
		lbl.add_theme_font_override("font", _display_font)
		lbl.add_theme_font_size_override("font_size", hud_font_sz)
		lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.08, 0.18, 0.9))
		lbl.add_theme_constant_override("outline_size", 3)

	best_label.add_theme_font_override("font", _body_font)
	best_label.add_theme_font_size_override("font_size", sub_font_sz)

	# Story Mode live objective strip
	story_objective_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.10, 0.22, 0.88), Color(0.42, 0.92, 1.0), 12, 2))
	story_chapter_lbl.add_theme_font_override("font", _display_font)
	story_chapter_lbl.add_theme_font_size_override("font_size", 17 if not _is_touch else 20)
	story_chapter_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.28))
	story_chapter_lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.08, 0.18, 0.95))
	story_chapter_lbl.add_theme_constant_override("outline_size", 3)
	story_stage_lbl.add_theme_font_override("font", _display_font)
	story_stage_lbl.add_theme_font_size_override("font_size", 16 if not _is_touch else 19)
	story_stage_lbl.add_theme_color_override("font_color", Color(0.54, 0.96, 1.0))
	story_stage_lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.08, 0.18, 0.95))
	story_stage_lbl.add_theme_constant_override("outline_size", 3)
	story_progress_lbl.add_theme_font_override("font", _display_font)
	story_progress_lbl.add_theme_font_size_override("font_size", 16 if not _is_touch else 19)
	story_progress_lbl.add_theme_color_override("font_color", Color(0.48, 1.0, 0.72))
	story_progress_lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.08, 0.18, 0.95))
	story_progress_lbl.add_theme_constant_override("outline_size", 3)
	story_goal_lbl.add_theme_font_override("font", _body_font)
	story_goal_lbl.add_theme_font_size_override("font_size", 15 if not _is_touch else 18)
	story_goal_lbl.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))

	# Power-up pills
	triple_pill.add_theme_stylebox_override("panel", _make_panel_style(Color(0.32, 0.18, 0.04, 0.90), Color(1.0, 0.72, 0.14), 12, 2))
	multi_pill.add_theme_stylebox_override("panel", _make_panel_style(Color(0.14, 0.28, 0.04, 0.90), Color(0.68, 1.0, 0.16), 12, 2))
	cluster_pill.add_theme_stylebox_override("panel", _make_panel_style(Color(0.28, 0.06, 0.34, 0.90), Color(0.92, 0.26, 1.0), 12, 2))
	cryo_pill.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.24, 0.36, 0.90), Color(0.28, 0.94, 1.0), 12, 2))
	mega_pill.add_theme_stylebox_override("panel", _make_panel_style(Color(0.36, 0.06, 0.08, 0.90), Color(1.0, 0.28, 0.22), 12, 2))
	freeze_pill.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.22, 0.42, 0.92), Color(0.24, 0.92, 1.0), 12, 2))
	for pl: Label in [triple_label, multi_label, cluster_label, cryo_label, mega_label, freeze_label]:
		pl.add_theme_font_override("font", _display_font)
		pl.add_theme_font_size_override("font_size", 18)

	# Fever Mode Meter
	_fever_panel_sb = _make_panel_style(Color(0.08, 0.12, 0.26, 0.88), Color(1.0, 0.68, 0.16, 0.92), 14, 2)
	fever_panel.add_theme_stylebox_override("panel", _fever_panel_sb)
	fever_label.add_theme_font_override("font", _display_font)
	fever_label.add_theme_font_size_override("font_size", 18 if not _is_touch else 22)
	fever_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.24))
	fever_label.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.14, 0.95))
	fever_label.add_theme_constant_override("outline_size", 3)
	var fv_bg := StyleBoxFlat.new()
	fv_bg.bg_color = Color(0.05, 0.06, 0.14, 0.94)
	fv_bg.set_corner_radius_all(8)
	_fever_fill_sb = StyleBoxFlat.new()
	_fever_fill_sb.bg_color = Color(1.0, 0.62, 0.12)
	_fever_fill_sb.set_corner_radius_all(8)
	fever_bar.add_theme_stylebox_override("background", fv_bg)
	fever_bar.add_theme_stylebox_override("fill", _fever_fill_sb)

	# Fish Ammo & Reload Panel
	ammo_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.14, 0.28, 0.90), Color(0.42, 0.88, 1.0, 0.92), 14, 2))
	ammo_label.add_theme_font_override("font", _display_font)
	ammo_label.add_theme_font_size_override("font_size", 19 if not _is_touch else 23)
	ammo_label.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0))
	ammo_label.add_theme_color_override("font_outline_color", Color(0.03, 0.08, 0.18, 0.95))
	ammo_label.add_theme_constant_override("outline_size", 3)
	var rl_bg := StyleBoxFlat.new()
	rl_bg.bg_color = Color(0.04, 0.08, 0.16, 0.94)
	rl_bg.set_corner_radius_all(5)
	_reload_fill_sb = StyleBoxFlat.new()
	_reload_fill_sb.bg_color = Color(0.32, 0.92, 1.0)
	_reload_fill_sb.set_corner_radius_all(5)
	reload_bar.add_theme_stylebox_override("background", rl_bg)
	reload_bar.add_theme_stylebox_override("fill", _reload_fill_sb)
	_style_button(reload_btn, Color(0.16, 0.42, 0.64), Color(0.24, 0.56, 0.84), Color(0.10, 0.28, 0.44), Color(0.48, 0.92, 1.0), 15 if not _is_touch else 19)
	reload_btn.custom_minimum_size = Vector2(110 if not _is_touch else 128, 36 if not _is_touch else 50)

	# Orbital Strike HUD Button
	_last_orbital_ready = -1
	_style_button(orbital_btn, Color(0.08, 0.20, 0.36, 0.88), Color(0.14, 0.42, 0.64), Color(0.06, 0.16, 0.28), Color(0.35, 0.86, 1.0), 19 if not _is_touch else 24)
	orbital_btn.custom_minimum_size = Vector2(215, 48 if not _is_touch else 64)

	# Punchy Arcade Announcer Callout (compact so top-center stays clean)
	announcer_label.add_theme_font_override("font", _display_font)
	announcer_label.add_theme_font_size_override("font_size", 36 if not _is_touch else 42)
	announcer_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.22))
	announcer_label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.14, 0.98))
	announcer_label.add_theme_constant_override("outline_size", 7)

	# Boss bar
	boss_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.24, 0.04, 0.08, 0.92), Color(1.0, 0.28, 0.22), 14, 3))
	boss_name_label.add_theme_font_override("font", _display_font)
	boss_name_label.add_theme_font_size_override("font_size", 22)
	boss_name_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.22))
	var boss_bg := StyleBoxFlat.new()
	boss_bg.bg_color = Color(0.10, 0.02, 0.04, 0.95)
	boss_bg.set_corner_radius_all(8)
	_boss_fill_sb = StyleBoxFlat.new()
	_boss_fill_sb.bg_color = Color(1.0, 0.20, 0.18)
	_boss_fill_sb.set_corner_radius_all(8)
	boss_hp_bar.add_theme_stylebox_override("background", boss_bg)
	boss_hp_bar.add_theme_stylebox_override("fill", _boss_fill_sb)

	# Health progress bar
	var hp_bg := StyleBoxFlat.new()
	hp_bg.bg_color = Color(0.04, 0.09, 0.18, 0.95)
	hp_bg.set_corner_radius_all(8)
	hp_bg.set_border_width_all(2)
	hp_bg.border_color = Color(0.32, 0.72, 0.92)
	var hp_fill := StyleBoxFlat.new()
	hp_fill.bg_color = Color(0.18, 0.86, 0.98)
	hp_fill.set_corner_radius_all(6)
	hp_bar.add_theme_stylebox_override("background", hp_bg)
	hp_bar.add_theme_stylebox_override("fill", hp_fill)

	# Combo display
	combo_label.add_theme_font_override("font", _display_font)
	combo_label.add_theme_font_size_override("font_size", 32 if _is_touch else 28)
	combo_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.16))
	combo_label.add_theme_color_override("font_outline_color", Color(0.12, 0.04, 0.02, 0.95))
	combo_label.add_theme_constant_override("outline_size", 5)

	var cb_bg := StyleBoxFlat.new()
	cb_bg.bg_color = Color(0.12, 0.06, 0.04, 0.85)
	cb_bg.set_corner_radius_all(6)
	var cb_fill := StyleBoxFlat.new()
	cb_fill.bg_color = Color(1.0, 0.56, 0.10)
	cb_fill.set_corner_radius_all(6)
	combo_bar.add_theme_stylebox_override("background", cb_bg)
	combo_bar.add_theme_stylebox_override("fill", cb_fill)

	# Event / Wave Banner
	event_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.12, 0.24, 0.90), Color(0.45, 0.92, 1.0), 16, 3))
	event_title_label.add_theme_font_override("font", _display_font)
	event_title_label.add_theme_font_size_override("font_size", 28)
	event_title_label.add_theme_color_override("font_outline_color", Color(0.04, 0.08, 0.18, 0.95))
	event_title_label.add_theme_constant_override("outline_size", 4)
	event_sub_label.add_theme_font_override("font", _body_font)
	event_sub_label.add_theme_font_size_override("font_size", 15)
	event_sub_label.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))

	# Mute, Pause & Touch buttons
	_style_button(mute_btn, Color(0.10, 0.26, 0.46, 0.9), Color(0.16, 0.38, 0.64, 0.95), Color(0.08, 0.20, 0.36, 0.95), panel_border, 19 if _is_touch else 16)
	_style_button(pause_btn, Color(0.12, 0.28, 0.48, 0.92), Color(0.20, 0.44, 0.72, 0.96), Color(0.08, 0.20, 0.36, 0.95), Color(1.0, 0.88, 0.32), 19 if _is_touch else 16)
	pause_btn.custom_minimum_size = Vector2(46 if not _is_touch else 62, 0 if not _is_touch else 56)
	if _is_touch:
		mute_btn.custom_minimum_size = Vector2(88, 56)

	_style_button(btn_left, Color(0.08, 0.24, 0.44, 0.82), Color(0.16, 0.40, 0.68, 0.92), Color(0.24, 0.64, 0.88, 0.95), panel_border, 36)
	_style_button(btn_right, Color(0.08, 0.24, 0.44, 0.82), Color(0.16, 0.40, 0.68, 0.92), Color(0.24, 0.64, 0.88, 0.95), panel_border, 36)
	btn_left.custom_minimum_size = Vector2(104, 88)
	btn_right.custom_minimum_size = Vector2(104, 88)

	# Modal panels
	var modal_bg := Color(0.05, 0.14, 0.28, 0.93)
	($TitleOverlay/TitlePanel as PanelContainer).add_theme_stylebox_override("panel", _make_panel_style(modal_bg, Color(0.45, 0.90, 1.0), 22, 4))
	($StoryOverlay/StoryPanel as PanelContainer).add_theme_stylebox_override("panel", _make_panel_style(modal_bg, Color(1.0, 0.84, 0.32), 22, 4))
	($DailyOverlay/DailyPanel as PanelContainer).add_theme_stylebox_override("panel", _make_panel_style(modal_bg, Color(0.32, 0.96, 1.0), 22, 4))
	($DailyOverlay/DailyPanel/DailyVBox/DailyStatusPanel as PanelContainer).add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.20, 0.36, 0.92), Color(0.42, 0.92, 1.0), 14, 2))
	($RanksOverlay/RanksPanel as PanelContainer).add_theme_stylebox_override("panel", _make_panel_style(modal_bg, Color(1.0, 0.66, 0.22), 22, 4))
	($ShopOverlay/ShopPanel as PanelContainer).add_theme_stylebox_override("panel", _make_panel_style(modal_bg, Color(0.42, 0.96, 0.82), 22, 4))
	($SkinsOverlay/SkinsPanel as PanelContainer).add_theme_stylebox_override("panel", _make_panel_style(modal_bg, Color(0.92, 0.42, 1.0), 22, 4))
	($SkinsOverlay/SkinsPanel/SkinsVBox/SkinsBodyHBox/SkinsPreviewVBox/PreviewBox as PanelContainer).add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.11, 0.24, 0.92), Color(0.54, 0.88, 1.0), 16, 2))
	($LoreOverlay/LorePanel as PanelContainer).add_theme_stylebox_override("panel", _make_panel_style(modal_bg, Color(1.0, 0.86, 0.28), 22, 4))
	($StreakOverlay/StreakPanel as PanelContainer).add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.16, 0.34, 0.96), Color(1.0, 0.88, 0.24), 22, 4))
	($GameOverOverlay/OverPanel as PanelContainer).add_theme_stylebox_override("panel", _make_panel_style(modal_bg, Color(1.0, 0.45, 0.22), 22, 4))
	($PauseOverlay/PauseCenter/PausePanel as PanelContainer).add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.12, 0.26, 0.96), Color(1.0, 0.88, 0.32), 22, 4))
	($HowToPlayOverlay/HowToCenter/HowToPanel as PanelContainer).add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.13, 0.28, 0.97), Color(0.38, 0.94, 1.0), 22, 4))

	var ab_hdr: Label = $ShopOverlay/ShopPanel/ShopVBox/ShopScroll/ShopScrollVBox/AbilitiesTitle
	ab_hdr.add_theme_font_override("font", _display_font)
	ab_hdr.add_theme_font_size_override("font_size", 20)
	ab_hdr.add_theme_color_override("font_color", Color(0.96, 0.56, 1.0))

	preview_name_label.add_theme_font_override("font", _display_font)
	preview_name_label.add_theme_font_size_override("font_size", 20)
	preview_desc_label.add_theme_font_override("font", _body_font)
	preview_desc_label.add_theme_font_size_override("font_size", 13)
	preview_desc_label.add_theme_color_override("font_color", Color(0.86, 0.94, 1.0))
	preview_action_btn.custom_minimum_size = Vector2(0, 42 if not _is_touch else 54)

	daily_status_label.add_theme_font_override("font", _display_font)
	daily_status_label.add_theme_font_size_override("font_size", 18)
	daily_status_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.52))

	var pause_title: Label = $PauseOverlay/PauseCenter/PausePanel/PauseVBox/PauseTitle
	pause_title.add_theme_font_override("font", _display_font)
	pause_title.add_theme_font_size_override("font_size", 36)
	pause_title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.26))
	_style_button(resume_btn, Color(0.14, 0.58, 0.36), Color(0.20, 0.74, 0.46), Color(0.10, 0.42, 0.26), Color(0.45, 1.0, 0.68), 22)
	_style_button(restart_btn, Color(0.92, 0.42, 0.10), Color(1.0, 0.56, 0.16), Color(0.76, 0.30, 0.06), Color(1.0, 0.90, 0.32), 20)
	_style_button(pause_mute_btn, Color(0.12, 0.32, 0.54), Color(0.18, 0.44, 0.72), Color(0.08, 0.24, 0.42), panel_border, 20)
	_style_button(pause_how_to_btn, Color(0.10, 0.46, 0.62), Color(0.16, 0.60, 0.80), Color(0.08, 0.34, 0.48), Color(0.45, 0.96, 1.0), 20)
	_style_button(pause_menu_btn, Color(0.20, 0.26, 0.40), Color(0.30, 0.38, 0.56), Color(0.14, 0.18, 0.30), Color(0.66, 0.80, 0.96), 20)
	for pb: Button in [resume_btn, restart_btn, pause_mute_btn, pause_how_to_btn, pause_menu_btn]:
		pb.custom_minimum_size = Vector2(0, 48 if not _is_touch else 62)

	var title_lbl: Label = $TitleOverlay/TitlePanel/TitleVBox/TitleLabel
	title_lbl.add_theme_font_override("font", _display_font)
	title_lbl.add_theme_font_size_override("font_size", 42)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.22))
	title_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.10, 0.22, 0.95))
	title_lbl.add_theme_constant_override("outline_size", 6)

	rank_banner_label.add_theme_font_override("font", _display_font)
	rank_banner_label.add_theme_font_size_override("font_size", 16)

	for hdr_path: String in ["TitleOverlay/TitlePanel/TitleVBox/WorldHeader", "TitleOverlay/TitlePanel/TitleVBox/ModeHeader"]:
		var h: Label = get_node(hdr_path)
		h.add_theme_font_override("font", _display_font)
		h.add_theme_font_size_override("font_size", 15)
		h.add_theme_color_override("font_color", Color(0.60, 0.92, 1.0))

	world_desc_label.add_theme_font_override("font", _body_font)
	world_desc_label.add_theme_font_size_override("font_size", 13)
	world_desc_label.add_theme_color_override("font_color", Color(0.74, 0.96, 1.0))

	mode_desc_label.add_theme_font_override("font", _body_font)
	mode_desc_label.add_theme_font_size_override("font_size", 14)
	mode_desc_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72))

	controls_hint.add_theme_font_override("font", _body_font)
	controls_hint.add_theme_font_size_override("font_size", 13)
	controls_hint.add_theme_color_override("font_color", Color(0.84, 0.92, 1.0))

	# Modal Titles
	for pair: Array in [
		[$StoryOverlay/StoryPanel/StoryVBox/StoryTitle, Color(1.0, 0.88, 0.28), 32],
		[$DailyOverlay/DailyPanel/DailyVBox/DailyTitle, Color(0.36, 0.96, 1.0), 32],
		[$RanksOverlay/RanksPanel/RanksVBox/RanksTitle, Color(1.0, 0.76, 0.26), 32],
		[$ShopOverlay/ShopPanel/ShopVBox/ShopHeaderRow/ShopTitle, Color(1.0, 0.90, 0.24), 34],
		[$SkinsOverlay/SkinsPanel/SkinsVBox/SkinsHeaderRow/SkinsTitle, Color(0.95, 0.56, 1.0), 34],
		[$LoreOverlay/LorePanel/LoreVBox/LoreTitle, Color(1.0, 0.90, 0.28), 34],
		[$StreakOverlay/StreakPanel/StreakVBox/StreakTitle, Color(1.0, 0.90, 0.24), 32],
		[$HowToPlayOverlay/HowToCenter/HowToPanel/HowToVBox/HowToTitle, Color(0.42, 0.96, 1.0), 32],
	]:
		var l: Label = pair[0]
		l.add_theme_font_override("font", _display_font)
		l.add_theme_font_size_override("font_size", int(pair[2]))
		l.add_theme_color_override("font_color", pair[1] as Color)

	($StoryOverlay/StoryPanel/StoryVBox/StorySub as Label).add_theme_font_override("font", _body_font)
	($StoryOverlay/StoryPanel/StoryVBox/StorySub as Label).add_theme_font_size_override("font_size", 15)
	var how_to_sub: Label = $HowToPlayOverlay/HowToCenter/HowToPanel/HowToVBox/HowToSub
	how_to_sub.add_theme_font_override("font", _body_font)
	how_to_sub.add_theme_font_size_override("font_size", 15)
	how_to_sub.add_theme_color_override("font_color", Color(0.84, 0.94, 1.0))
	daily_date_mod_label.add_theme_font_override("font", _display_font)
	daily_date_mod_label.add_theme_font_size_override("font_size", 20)
	daily_date_mod_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.28))
	daily_mod_desc_label.add_theme_font_override("font", _body_font)
	daily_mod_desc_label.add_theme_font_size_override("font_size", 15)
	daily_medals_label.add_theme_font_override("font", _display_font)
	daily_medals_label.add_theme_font_size_override("font_size", 15)
	daily_medals_label.add_theme_color_override("font_color", Color(0.68, 0.96, 1.0))

	ranks_header_label.add_theme_font_override("font", _display_font)
	ranks_header_label.add_theme_font_size_override("font_size", 22)
	ranks_stats_label.add_theme_font_override("font", _body_font)
	ranks_stats_label.add_theme_font_size_override("font_size", 14)
	ranks_stats_label.add_theme_color_override("font_color", Color(0.84, 0.94, 1.0))
	var xp_bg := StyleBoxFlat.new()
	xp_bg.bg_color = Color(0.04, 0.08, 0.18, 0.95)
	xp_bg.set_corner_radius_all(8)
	var xp_fill := StyleBoxFlat.new()
	xp_fill.bg_color = Color(1.0, 0.78, 0.20)
	xp_fill.set_corner_radius_all(8)
	ranks_xp_bar.add_theme_stylebox_override("background", xp_bg)
	ranks_xp_bar.add_theme_stylebox_override("fill", xp_fill)

	streak_body.add_theme_font_override("font", _body_font)
	streak_body.add_theme_font_size_override("font_size", 18)
	streak_body.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0))

	shop_pearl_val.add_theme_font_override("font", _display_font)
	shop_pearl_val.add_theme_font_size_override("font_size", 22)
	shop_pearl_val.add_theme_color_override("font_color", Color(0.56, 0.98, 1.0))
	skins_pearl_val.add_theme_font_override("font", _display_font)
	skins_pearl_val.add_theme_font_size_override("font_size", 22)
	skins_pearl_val.add_theme_color_override("font_color", Color(0.56, 0.98, 1.0))

	for back_b: Button in [shop_back_btn, skins_back_btn, lore_back_btn, story_back_btn, daily_back_btn, ranks_back_btn]:
		_style_button(back_b, Color(0.14, 0.34, 0.56), Color(0.20, 0.48, 0.76), Color(0.10, 0.26, 0.44), panel_border, 20)
		back_b.custom_minimum_size = Vector2(150, 44 if not _is_touch else 58)
	_style_button(how_to_play_now_btn, Color(0.96, 0.42, 0.10), Color(1.0, 0.56, 0.16), Color(0.80, 0.30, 0.06), Color(1.0, 0.92, 0.38), 20)
	how_to_play_now_btn.custom_minimum_size = Vector2(220, 48 if not _is_touch else 62)
	_style_button(how_to_close_btn, Color(0.14, 0.34, 0.56), Color(0.20, 0.48, 0.76), Color(0.10, 0.26, 0.44), panel_border, 20)
	how_to_close_btn.custom_minimum_size = Vector2(140, 48 if not _is_touch else 62)

	_style_button(daily_play_btn, Color(0.96, 0.42, 0.10), Color(1.0, 0.56, 0.16), Color(0.80, 0.30, 0.06), Color(1.0, 0.92, 0.38), 20)
	daily_play_btn.custom_minimum_size = Vector2(200, 48 if not _is_touch else 62)
	_style_button(daily_reload_btn, Color(0.12, 0.48, 0.66), Color(0.18, 0.62, 0.84), Color(0.08, 0.36, 0.50), Color(0.48, 0.94, 1.0), 20)
	daily_reload_btn.custom_minimum_size = Vector2(140, 48 if not _is_touch else 62)
	_style_button(streak_claim_btn, Color(0.16, 0.60, 0.34), Color(0.22, 0.76, 0.44), Color(0.10, 0.44, 0.24), Color(0.48, 1.0, 0.72), 22)
	streak_claim_btn.custom_minimum_size = Vector2(200, 48 if not _is_touch else 60)

	# Cutscene Dialogue styling
	speaker_label.add_theme_font_override("font", _display_font)
	speaker_label.add_theme_font_size_override("font_size", 24)
	mood_label.add_theme_font_override("font", _display_font)
	mood_label.add_theme_font_size_override("font_size", 15)
	mood_label.add_theme_color_override("font_color", Color(0.74, 0.88, 1.0))
	beat_count_label.add_theme_font_override("font", _display_font)
	beat_count_label.add_theme_font_size_override("font_size", 16)
	beat_count_label.add_theme_color_override("font_color", Color(0.68, 0.84, 0.96))
	dialogue_text.add_theme_font_override("font", _body_font)
	dialogue_text.add_theme_font_size_override("font_size", 20 if not _is_touch else 22)
	dialogue_text.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	continue_hint.add_theme_font_override("font", _display_font)
	continue_hint.add_theme_font_size_override("font_size", 15)
	continue_hint.add_theme_color_override("font_color", Color(1.0, 0.90, 0.36))
	_style_button(skip_cutscene_btn, Color(0.16, 0.22, 0.34, 0.88), Color(0.26, 0.36, 0.54), Color(0.12, 0.16, 0.26), Color(0.68, 0.84, 1.0), 16)

	# Game Over typography
	over_title.add_theme_font_override("font", _display_font)
	over_title.add_theme_font_size_override("font_size", 40)
	over_title.add_theme_color_override("font_color", Color(1.0, 0.36, 0.22))
	over_title.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.12, 0.95))
	over_title.add_theme_constant_override("outline_size", 5)

	extra_result_label.add_theme_font_override("font", _display_font)
	extra_result_label.add_theme_font_size_override("font_size", 18)
	extra_result_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.28))

	for stat_node in $GameOverOverlay/OverPanel/OverVBox/StatsGrid.get_children():
		if stat_node is Label:
			stat_node.add_theme_font_override("font", _display_font if stat_node.name.ends_with("Val") else _body_font)
			stat_node.add_theme_font_size_override("font_size", 22 if stat_node.name.ends_with("Val") else 17)

	# Primary action buttons
	_style_button(start_btn, Color(0.96, 0.42, 0.10), Color(1.0, 0.56, 0.16), Color(0.80, 0.30, 0.06), Color(1.0, 0.92, 0.38), 26)
	_style_button(title_shop_btn, Color(0.10, 0.48, 0.56), Color(0.14, 0.62, 0.72), Color(0.08, 0.36, 0.44), Color(0.48, 0.96, 1.0), 17)
	_style_button(title_skins_btn, Color(0.46, 0.16, 0.62), Color(0.60, 0.24, 0.78), Color(0.34, 0.10, 0.48), Color(0.92, 0.54, 1.0), 17)
	_style_button(title_ranks_btn, Color(0.62, 0.36, 0.08), Color(0.80, 0.48, 0.12), Color(0.46, 0.26, 0.05), Color(1.0, 0.80, 0.28), 17)
	_style_button(title_daily_board_btn, Color(0.10, 0.42, 0.72), Color(0.16, 0.56, 0.90), Color(0.08, 0.30, 0.54), Color(0.42, 0.94, 1.0), 17)
	_style_button(title_lore_btn, Color(0.56, 0.42, 0.10), Color(0.74, 0.54, 0.14), Color(0.42, 0.30, 0.06), Color(1.0, 0.88, 0.36), 17)
	_style_button(title_how_to_btn, Color(0.10, 0.48, 0.62), Color(0.16, 0.62, 0.80), Color(0.08, 0.36, 0.48), Color(0.48, 0.96, 1.0), 17)
	_style_button(next_chapter_btn, Color(0.16, 0.62, 0.34), Color(0.22, 0.78, 0.44), Color(0.12, 0.46, 0.24), Color(0.48, 1.0, 0.72), 22)
	_style_button(retry_btn, Color(0.96, 0.42, 0.10), Color(1.0, 0.56, 0.16), Color(0.80, 0.30, 0.06), Color(1.0, 0.92, 0.38), 22)
	_style_button(over_shop_btn, Color(0.10, 0.52, 0.44), Color(0.14, 0.68, 0.56), Color(0.08, 0.38, 0.32), Color(0.45, 1.0, 0.78), 22)
	_style_button(menu_btn, Color(0.14, 0.30, 0.52), Color(0.20, 0.42, 0.70), Color(0.10, 0.22, 0.40), panel_border, 22)

	var btn_h := 50 if not _is_touch else 66
	start_btn.custom_minimum_size = Vector2(300, btn_h)
	for ab: Button in [title_shop_btn, title_skins_btn, title_ranks_btn, title_daily_board_btn, title_lore_btn, title_how_to_btn]:
		ab.custom_minimum_size = Vector2(0, 42 if not _is_touch else 56)
	next_chapter_btn.custom_minimum_size = Vector2(180, 52 if not _is_touch else 66)
	retry_btn.custom_minimum_size = Vector2(150, 52 if not _is_touch else 66)
	over_shop_btn.custom_minimum_size = Vector2(105, 52 if not _is_touch else 66)
	menu_btn.custom_minimum_size = Vector2(105, 52 if not _is_touch else 66)


func _refresh_selector_highlights() -> void:
	var w_btns: Array[Button] = [world_antarctic_btn, world_volcanic_btn, world_neon_btn]
	var w_colors: Array[Color] = [
		Color(0.12, 0.54, 0.84),
		Color(0.84, 0.28, 0.10),
		Color(0.46, 0.14, 0.76),
	]
	for i in range(w_btns.size()):
		var selected := (i == int(GameState.selected_world))
		var base_c := w_colors[i] if selected else Color(0.10, 0.20, 0.36, 0.85)
		var border_c := Color(1.0, 0.94, 0.38) if selected else Color(0.32, 0.54, 0.76, 0.7)
		_style_button(w_btns[i], base_c, base_c.lightened(0.16), base_c.darkened(0.14), border_c, 16)
		w_btns[i].custom_minimum_size = Vector2(0, 38 if not _is_touch else 54)

	world_desc_label.text = str(GameState.WORLD_DESCS.get(GameState.selected_world, ""))

	var m_btns: Array[Button] = [mode_classic_btn, mode_blitz_btn, mode_boss_btn, mode_endless_btn, mode_daily_btn]
	for i in range(m_btns.size()):
		var selected := (i == int(GameState.selected_mode))
		var base_c := Color(0.14, 0.58, 0.48) if selected else Color(0.10, 0.20, 0.36, 0.85)
		var border_c := Color(1.0, 0.94, 0.38) if selected else Color(0.32, 0.54, 0.76, 0.7)
		_style_button(m_btns[i], base_c, base_c.lightened(0.16), base_c.darkened(0.14), border_c, 16)
		m_btns[i].custom_minimum_size = Vector2(0, 38 if not _is_touch else 54)

	# Story Mode button always stands out in golden-amber!
	_style_button(mode_story_btn, Color(0.76, 0.46, 0.10), Color(0.94, 0.60, 0.16), Color(0.58, 0.34, 0.06), Color(1.0, 0.92, 0.42), 16)
	mode_story_btn.custom_minimum_size = Vector2(0, 38 if not _is_touch else 54)

	match GameState.selected_mode:
		GameState.GameMode.CLASSIC:
			mode_desc_label.text = "Classic Waves: Protect Baby Seals & face the multi-phase Wave 5 Mutant Boss!"
			start_btn.text = "START BLASTING!"
		GameState.GameMode.BLITZ:
			mode_desc_label.text = "90s Blitz: High-speed frenzy! Rapid spawns, x15 combos, & huge survival bonus!"
			start_btn.text = "START 90s BLITZ!"
		GameState.GameMode.BOSS_RUSH:
			mode_desc_label.text = "Boss Rush: Mutant Boss Orca & Mega-Orca every wave with massive Pearl jackpots!"
			start_btn.text = "START BOSS RUSH!"
		GameState.GameMode.ENDLESS:
			mode_desc_label.text = "Endless Survival: Non-stop escalating waves! Best Wave: %d • High Score: %d" % [GameState.endless_best_wave, GameState.get_mode_best_score()]
			start_btn.text = "SURVIVE ENDLESS!"
		GameState.GameMode.DAILY:
			var dinfo := GameState.get_daily_challenge_info()
			var mod_def: Dictionary = dinfo["modifier"]
			mode_desc_label.text = "Daily (%s): %s — %s" % [str(dinfo["date_str"]), str(mod_def["name"]), str(mod_def["desc"])]
			start_btn.text = "PLAY DAILY CHALLENGE!"
		GameState.GameMode.STORY:
			mode_desc_label.text = "Story Mode: 5 emotional chapters with in-game cutscenes! (%d/5 Cleared)" % GameState.story_chapters_cleared.size()
			start_btn.text = "OPEN STORY CHAPTERS"


func _on_world_btn(wid: int) -> void:
	AudioManager.play_sfx("click", -3.0, 1.0, 1.06)
	GameState.select_world(wid)


func _on_mode_btn(mid: int) -> void:
	AudioManager.play_sfx("click", -3.0, 1.0, 1.06)
	GameState.select_mode(mid)


func _on_world_changed(_wid: int) -> void:
	_refresh_selector_highlights()


func _on_mode_changed(_mid: int) -> void:
	_refresh_selector_highlights()


func _on_skin_changed(_sid: String) -> void:
	_refresh_skin_cards()


func _hide_all_modals() -> void:
	title_overlay.visible = false
	story_overlay.visible = false
	daily_overlay.visible = false
	ranks_overlay.visible = false
	skins_overlay.visible = false
	if skin_preview_viewport != null:
		skin_preview_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	lore_overlay.visible = false
	shop_overlay.visible = false
	game_over_overlay.visible = false
	pause_overlay.visible = false
	how_to_overlay.visible = false


func _open_shop(from_where: String) -> void:
	AudioManager.play_sfx("click", -3.0, 1.0, 1.05)
	_shop_return_target = from_where
	_hide_all_modals()
	_refresh_shop_cards()
	_refresh_ability_cards()
	shop_overlay.visible = true


func _close_shop() -> void:
	AudioManager.play_sfx("click", -3.0, 0.95, 1.02)
	shop_overlay.visible = false
	if _shop_return_target == "gameover":
		game_over_overlay.visible = true
	else:
		title_overlay.visible = true


func _open_skins() -> void:
	AudioManager.play_sfx("click", -3.0, 1.0, 1.05)
	_hide_all_modals()
	_preview_skin_id = GameState.selected_skin
	_update_skin_preview(_preview_skin_id)
	_refresh_skin_cards()
	skins_overlay.visible = true
	if skin_preview_viewport != null:
		skin_preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func _close_skins() -> void:
	AudioManager.play_sfx("click", -3.0, 0.95, 1.02)
	skins_overlay.visible = false
	if skin_preview_viewport != null:
		skin_preview_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	title_overlay.visible = true


func _open_story() -> void:
	AudioManager.play_sfx("click", -3.0, 1.0, 1.05)
	_hide_all_modals()
	_refresh_story_cards()
	story_overlay.visible = true


func _close_story() -> void:
	AudioManager.play_sfx("click", -3.0, 0.95, 1.02)
	story_overlay.visible = false
	title_overlay.visible = true


func _open_daily() -> void:
	AudioManager.play_sfx("click", -3.0, 1.0, 1.05)
	_hide_all_modals()
	_refresh_daily_overlay()
	daily_overlay.visible = true


func _close_daily() -> void:
	AudioManager.play_sfx("click", -3.0, 0.95, 1.02)
	daily_overlay.visible = false
	title_overlay.visible = true


func _on_daily_play_pressed() -> void:
	AudioManager.play_sfx("click", -3.0, 1.0, 1.06)
	daily_overlay.visible = false
	if not GameState.has_seen_how_to_play:
		_open_how_to_play("start_daily")
		return
	GameState.select_mode(int(GameState.GameMode.DAILY))
	GameState.start_new_run()


func _open_ranks() -> void:
	AudioManager.play_sfx("click", -3.0, 1.0, 1.05)
	_hide_all_modals()
	_refresh_ranks_overlay()
	ranks_overlay.visible = true


func _close_ranks() -> void:
	AudioManager.play_sfx("click", -3.0, 0.95, 1.02)
	ranks_overlay.visible = false
	title_overlay.visible = true


func _open_lore() -> void:
	AudioManager.play_sfx("click", -3.0, 1.0, 1.05)
	_hide_all_modals()
	lore_overlay.visible = true


func _close_lore() -> void:
	AudioManager.play_sfx("click", -3.0, 0.95, 1.02)
	lore_overlay.visible = false
	title_overlay.visible = true


func _open_how_to_play(from_where: String) -> void:
	AudioManager.play_sfx("click", -3.0, 1.0, 1.05)
	_how_to_return_target = from_where
	if from_where == "pause":
		pause_overlay.visible = false
		how_to_play_now_btn.visible = false
		how_to_close_btn.text = "BACK TO PAUSE"
	elif from_where == "start_run" or from_where == "start_daily":
		_hide_all_modals()
		how_to_play_now_btn.visible = true
		how_to_play_now_btn.text = "GOT IT — PLAY!"
		how_to_close_btn.text = "BACK"
	else:
		_hide_all_modals()
		how_to_play_now_btn.visible = false
		how_to_close_btn.text = "BACK"
	how_to_overlay.visible = true


func _close_how_to_play() -> void:
	AudioManager.play_sfx("click", -3.0, 0.95, 1.02)
	how_to_overlay.visible = false
	if _how_to_return_target == "pause":
		pause_overlay.visible = true
	elif _how_to_return_target == "start_daily":
		daily_overlay.visible = true
	else:
		title_overlay.visible = true


func _on_how_to_play_now_pressed() -> void:
	AudioManager.play_sfx("click", -3.0, 1.02, 1.08)
	GameState.mark_how_to_play_seen()
	how_to_overlay.visible = false
	if _how_to_return_target == "start_daily":
		GameState.select_mode(int(GameState.GameMode.DAILY))
	GameState.start_new_run()


func _on_daily_streak_popup(streak_days: int, pearl_bonus: int) -> void:
	if GameState.phase != GameState.Phase.TITLE:
		return
	streak_body.text = "Day %d Streak Reward!\n+%d BONUS PEARLS added to your vault!\nReturn every day for bigger Pearl jackpots & new Daily Challenges!" % [streak_days, pearl_bonus]
	streak_overlay.visible = true
	AudioManager.play_sfx("coin", -1.5, 1.04, 1.12)
	_refresh_rank_banner()


func _close_streak() -> void:
	AudioManager.play_sfx("click", -3.0, 1.0, 1.06)
	streak_overlay.visible = false


func _on_badge_unlocked(badge_name: String, badge_desc: String) -> void:
	_show_banner("BADGE UNLOCKED: " + badge_name, badge_desc + " (+25 PEARLS!)", Color(1.0, 0.88, 0.24), 3.2)
	AudioManager.play_sfx("coin", -1.0, 1.08, 1.18)


func _reset_gameplay_hud() -> void:
	hud_bar.visible = false
	story_objective_holder.visible = false
	powerup_bar.visible = false
	triple_pill.visible = false
	multi_pill.visible = false
	cluster_pill.visible = false
	cryo_pill.visible = false
	mega_pill.visible = false
	freeze_pill.visible = false
	fever_holder.visible = false
	boss_holder.visible = false
	_boss_active = false
	combo_box.visible = false
	announcer_label.visible = false
	_announcer_timer = 0.0
	event_panel.visible = false
	_banner_timer = 0.0
	radio_panel.visible = false
	_radio_timer = 0.0
	_radio_priority = 0
	_radio_queue.clear()
	ammo_panel.visible = false
	orbital_btn.visible = false
	touch_controls.visible = false
	cutscene_overlay.visible = false
	pause_overlay.visible = false
	how_to_overlay.visible = false
	_last_ammo_color_key = -1
	_last_reload_btn_text = ""
	_last_orbital_ready = -1
	_last_orbital_ab_id = ""
	_flash_alpha = 0.0
	if screen_flash != null:
		screen_flash.color = Color(1, 1, 1, 0)
	for p: Dictionary in _active_popups:
		var lbl: Label = p.get("node")
		if is_instance_valid(lbl):
			lbl.queue_free()
	_active_popups.clear()


func _on_returned_to_title() -> void:
	get_tree().paused = false
	_hide_all_modals()
	_reset_gameplay_hud()
	_refresh_selector_highlights()
	_refresh_rank_banner()
	_refresh_shop_cards()
	_refresh_ability_cards()
	_refresh_skin_cards()
	title_overlay.visible = true


func _on_menu_pressed() -> void:
	AudioManager.play_sfx("click", -3.0, 0.96, 1.04)
	GameState.return_to_title()


func _on_start_pressed() -> void:
	AudioManager.play_sfx("click", -3.0, 1.0, 1.05)
	if GameState.selected_mode == GameState.GameMode.STORY:
		_open_story()
		return
	if not GameState.has_seen_how_to_play:
		_open_how_to_play("start_run")
		return
	GameState.start_new_run()


func _on_retry_pressed() -> void:
	AudioManager.play_sfx("click", -3.0, 1.0, 1.05)
	if GameState.selected_mode == GameState.GameMode.STORY:
		GameState.start_story_chapter(GameState.story_chapter)
	else:
		GameState.start_new_run()


func _on_next_chapter_pressed() -> void:
	AudioManager.play_sfx("click", -3.0, 1.02, 1.08)
	var next_ch := mini(5, GameState.story_chapter + 1)
	GameState.start_story_chapter(next_ch)


func _on_mute_pressed() -> void:
	var is_muted := AudioManager.toggle_mute()
	var txt := "SFX: OFF" if is_muted else "SFX: ON"
	mute_btn.text = txt
	pause_mute_btn.text = txt


func _on_game_started() -> void:
	get_tree().paused = false
	_hide_all_modals()
	streak_overlay.visible = false
	_reset_gameplay_hud()
	if GameState.selected_mode != GameState.GameMode.STORY:
		hud_bar.visible = true
		fever_holder.visible = true
		ammo_panel.visible = true
		orbital_btn.visible = true
		touch_controls.visible = _is_touch
	var world_name: String = str(GameState.WORLD_NAMES.get(GameState.selected_world, "Antarctic Ledge"))
	var mode_name: String = str(GameState.MODE_NAMES.get(GameState.selected_mode, "Classic Waves"))
	if GameState.selected_mode == GameState.GameMode.DAILY:
		var mod_def := GameState.get_active_daily_modifier()
		_show_banner("DAILY: " + str(mod_def.get("name", "")), str(mod_def.get("desc", "")), Color(0.35, 0.96, 1.0), 3.2)
	elif GameState.selected_mode != GameState.GameMode.STORY:
		var ab_hint := "Charge your Special Ability & FEVER MODE!" if GameState.has_any_ability() else "Earn Pearls to unlock Special Abilities in Shop!"
		_show_banner(mode_name.to_upper() + "!", world_name + " — " + ab_hint, Color(0.45, 0.96, 1.0))


func _on_game_over() -> void:
	_reset_gameplay_hud()
	next_chapter_btn.visible = false
	extra_result_label.visible = false

	if GameState.selected_mode == GameState.GameMode.STORY and GameState.story_victory:
		var ch_data := StoryData.get_chapter(GameState.story_chapter)
		if GameState.story_chapter >= 5:
			over_title.text = "DAWN OVER ANTARCTICA!"
			extra_result_label.text = "STORY COMPLETE! Borealis is freed & the colony has returned! (+%d XP)" % GameState.run_mastery_xp
		else:
			over_title.text = "%s CLEARED!" % str(ch_data.get("short_title", "CHAPTER %d" % GameState.story_chapter))
			var next_ch_data := StoryData.get_chapter(GameState.story_chapter + 1)
			extra_result_label.text = "Unlocked: %s! (+%d Mastery XP)" % [str(next_ch_data.get("title", "Chapter %d" % (GameState.story_chapter + 1))), GameState.run_mastery_xp]
			next_chapter_btn.visible = true
		over_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.22))
		extra_result_label.visible = true
	elif GameState.selected_mode == GameState.GameMode.BLITZ and GameState.blitz_completed:
		over_title.text = "BLITZ COMPLETE!"
		over_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.18))
		extra_result_label.text = "+%d Mastery XP Earned!" % GameState.run_mastery_xp
		extra_result_label.visible = true
	elif GameState.selected_mode == GameState.GameMode.DAILY:
		over_title.text = "DAILY CHALLENGE DONE!"
		over_title.add_theme_color_override("font_color", Color(0.38, 0.96, 1.0))
		var m_str := GameState.last_daily_medal_earned
		var bonus_p := GameState.last_daily_medal_pearls
		extra_result_label.text = "Daily Medal: %s %s  •  +%d Mastery XP" % [
			m_str,
			("(+%d BONUS PEARLS!)" % bonus_p) if bonus_p > 0 else "",
			GameState.run_mastery_xp
		]
		extra_result_label.visible = true
	else:
		over_title.text = "LEDGE SHATTERED!"
		over_title.add_theme_color_override("font_color", Color(1.0, 0.36, 0.22))
		if GameState.selected_mode == GameState.GameMode.ENDLESS:
			extra_result_label.text = "Endless Record: Wave %d  •  +%d Mastery XP" % [GameState.endless_best_wave, GameState.run_mastery_xp]
			extra_result_label.visible = true
		elif GameState.run_mastery_xp > 0:
			extra_result_label.text = "+%d Mastery XP Earned!" % GameState.run_mastery_xp
			extra_result_label.visible = true

	final_score_label.text = str(GameState.score)
	if GameState.run_set_new_best and GameState.score > 0:
		final_best_label.text = "%d  ★ NEW BEST!" % GameState.best_score
		final_best_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.22))
		if extra_result_label.visible:
			extra_result_label.text = "★ NEW HIGH SCORE! ★  •  " + extra_result_label.text
		else:
			extra_result_label.text = "★ NEW HIGH SCORE! BEST RUN RECORDED! ★"
			extra_result_label.visible = true
		AudioManager.play_sfx("highscore", -1.0, 1.0, 1.02)
	else:
		final_best_label.text = str(GameState.best_score)
		final_best_label.add_theme_color_override("font_color", Color(0.75, 0.92, 1.0))

	if GameState.selected_mode == GameState.GameMode.BLITZ:
		final_wave_lbl.text = "ORCAS BLASTED"
		final_wave_label.text = str(GameState.orcas_blasted)
	elif GameState.selected_mode == GameState.GameMode.ENDLESS:
		final_wave_lbl.text = "ENDLESS WAVE"
		final_wave_label.text = "%d (BEST %d)" % [GameState.wave, GameState.endless_best_wave]
	else:
		final_wave_lbl.text = "WAVE REACHED"
		final_wave_label.text = str(GameState.wave)
	final_combo_label.text = "x%d" % GameState.max_combo
	final_pearls_label.text = "+%d" % GameState.run_pearls
	game_over_overlay.visible = true


func _on_score_changed(sc: int, best: int) -> void:
	score_label.text = str(sc)
	best_label.text = "BEST %d" % best
	if sc > _last_score:
		_score_pop = maxf(_score_pop, 1.24)
	_last_score = sc


func _on_pearls_changed(total_pearls: int, _run_pearls: int) -> void:
	pearl_label.text = str(total_pearls)
	title_shop_btn.text = "SHOP (%d)" % total_pearls
	if _last_pearls >= 0 and total_pearls > _last_pearls:
		_pearl_pop = maxf(_pearl_pop, 1.22)
	_last_pearls = total_pearls
	if shop_overlay.visible:
		_refresh_shop_cards()
		_refresh_ability_cards()
	if skins_overlay.visible:
		_refresh_skin_cards()
		_update_skin_preview(_preview_skin_id)


func _on_combo_changed(combo: int, ratio: float) -> void:
	if GameState.phase != GameState.Phase.PLAYING or combo <= 1 or ratio <= 0.0:
		combo_box.visible = false
		_last_combo = 0
		return
	combo_box.visible = true
	combo_label.text = "COMBO x%d!" % combo
	combo_bar.value = ratio * 100.0
	if combo > _last_combo:
		_combo_pop = maxf(_combo_pop, minf(1.42, 1.18 + float(combo) * 0.02))
	_last_combo = combo


func _on_wave_changed(w: int, remaining: int, _total: int) -> void:
	if GameState.selected_mode == GameState.GameMode.BLITZ:
		return
	if GameState.selected_mode == GameState.GameMode.ENDLESS:
		wave_label.text = "ENDLESS W%d (%d)" % [w, remaining]
	elif GameState.selected_mode == GameState.GameMode.STORY:
		wave_label.text = "CH%d W%d (%d)" % [GameState.story_chapter, w, remaining]
	else:
		wave_label.text = "WAVE %d (%d)" % [w, remaining]
	wave_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))


func _on_seals_changed(safe_count: int, total_count: int) -> void:
	seals_label.text = "SEALS %d/%d" % [safe_count, total_count]
	if safe_count <= 0:
		seals_label.add_theme_color_override("font_color", Color(1.0, 0.36, 0.42))
	elif safe_count < total_count:
		seals_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.28))
	else:
		seals_label.add_theme_color_override("font_color", Color(0.54, 1.0, 0.84))


func _on_blitz_time_changed(time_left: float) -> void:
	var secs := int(ceil(time_left))
	var mins := int(secs / 60)
	var rem := secs % 60
	wave_label.text = "TIME %d:%02d" % [mins, rem]
	if time_left <= 15.0:
		wave_label.add_theme_color_override("font_color", Color(1.0, 0.34, 0.22))
	else:
		wave_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.28))


func _on_hp_changed(hp: int, max_hp: int) -> void:
	hp_bar.max_value = max_hp
	hp_bar.value = hp
	hp_value_label.text = "%d%%" % int(round(float(hp) * 100.0 / float(maxi(max_hp, 1))))
	if hp < _last_hp:
		_hp_pop = maxf(_hp_pop, 1.20)
	_last_hp = hp
	var fill_sb: Variant = hp_bar.get_theme_stylebox("fill")
	if fill_sb is StyleBoxFlat:
		var pct := float(hp) / float(maxi(max_hp, 1))
		if pct > 0.5:
			fill_sb.bg_color = Color(0.18, 0.86, 0.98)
		elif pct > 0.25:
			fill_sb.bg_color = Color(1.0, 0.74, 0.14)
		else:
			fill_sb.bg_color = Color(1.0, 0.24, 0.22)


func _on_powerup_updated(triple_left: float, cryo_left: float, mega_charges: int, multi_left: float = 0.0, cluster_left: float = 0.0, freeze_charges: int = 0) -> void:
	var playing := GameState.phase == GameState.Phase.PLAYING
	triple_pill.visible = playing and triple_left > 0.0
	multi_pill.visible = playing and multi_left > 0.0
	cluster_pill.visible = playing and cluster_left > 0.0
	cryo_pill.visible = playing and cryo_left > 0.0
	mega_pill.visible = playing and mega_charges > 0
	freeze_pill.visible = playing and freeze_charges > 0
	if triple_left > 0.0:
		triple_label.text = "TRIPLE FISH %.1fs" % triple_left
	if multi_left > 0.0:
		multi_label.text = "5x MULTI %.1fs" % multi_left
	if cluster_left > 0.0:
		cluster_label.text = "CLUSTER %.1fs" % cluster_left
	if cryo_left > 0.0:
		cryo_label.text = "CRYO FREEZE %.1fs" % cryo_left
	if mega_charges > 0:
		mega_label.text = "MEGA BOMB x%d" % mega_charges
	if freeze_charges > 0:
		freeze_label.text = "FREEZE x%d" % freeze_charges
	powerup_bar.visible = playing and (triple_left > 0.0 or multi_left > 0.0 or cluster_left > 0.0 or cryo_left > 0.0 or mega_charges > 0 or freeze_charges > 0)


func _on_fever_updated(meter: float, active: bool, time_left: float, _max_time: float) -> void:
	fever_holder.visible = GameState.phase == GameState.Phase.PLAYING
	fever_bar.value = clampf(meter, 0.0, 100.0)
	if active:
		fever_label.text = "FEVER 2X! %.1fs" % time_left
	else:
		fever_label.text = "FEVER %d%%" % int(round(meter))
		if _fever_fill_sb != null:
			_fever_fill_sb.bg_color = Color(1.0, 0.62, 0.12) if meter < 75.0 else Color(1.0, 0.36, 0.84)
		if _fever_panel_sb != null:
			_fever_panel_sb.border_color = Color(1.0, 0.68, 0.16, 0.90)


func _on_reload_completed(perfect: bool) -> void:
	_ammo_pop = maxf(_ammo_pop, 1.38 if perfect else 1.18)


func _on_fish_ammo_changed(in_mag: int, mag_size: int, reserve: int, reloading: bool, reload_progress: float) -> void:
	ammo_panel.visible = GameState.phase == GameState.Phase.PLAYING
	if reloading:
		var can_try_active := not GameState.reload_active_attempted
		var in_sweet := can_try_active and reload_progress >= GameState.RELOAD_SWEET_MIN and reload_progress <= GameState.RELOAD_SWEET_MAX
		if reload_sweet_spot.visible != can_try_active:
			reload_sweet_spot.visible = can_try_active
		var color_key := 10 if in_sweet else (11 if GameState.reload_active_attempted else 12)
		var btn_txt := ""
		if in_sweet:
			ammo_label.text = ("TAP NOW!  (+%d)" if _is_touch else "HIT [R] NOW!  (+%d)") % reserve
			btn_txt = "HIT NOW!" if _is_touch else "HIT [R]!"
		elif GameState.reload_active_attempted:
			ammo_label.text = "FUMBLE...  (+%d)" % reserve
			btn_txt = "WAIT..."
		else:
			ammo_label.text = "RELOADING...  (+%d)" % reserve
			btn_txt = "RELOAD" if _is_touch else "RELOAD [R]"
		if _last_ammo_color_key != color_key:
			_last_ammo_color_key = color_key
			if color_key == 10:
				reload_sweet_spot.color = Color(1.0, 0.99, 0.80, 1.0)
				ammo_label.add_theme_color_override("font_color", Color(1.0, 0.98, 0.40))
				if _reload_fill_sb != null:
					_reload_fill_sb.bg_color = Color(1.0, 0.96, 0.38)
			elif color_key == 11:
				ammo_label.add_theme_color_override("font_color", Color(1.0, 0.46, 0.30))
				if _reload_fill_sb != null:
					_reload_fill_sb.bg_color = Color(1.0, 0.78, 0.16)
			else:
				reload_sweet_spot.color = Color(1.0, 0.90, 0.22, 0.95)
				ammo_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.24))
				if _reload_fill_sb != null:
					_reload_fill_sb.bg_color = Color(1.0, 0.78, 0.16)
		if _last_reload_btn_text != btn_txt:
			_last_reload_btn_text = btn_txt
			reload_btn.text = btn_txt
		reload_bar.value = clampf(reload_progress * 100.0, 0.0, 100.0)
		reload_btn.disabled = not can_try_active
		_last_mag = in_mag
	else:
		if reload_sweet_spot.visible:
			reload_sweet_spot.visible = false
		var btn_txt := "RELOAD" if _is_touch else "RELOAD [R]"
		if _last_reload_btn_text != btn_txt:
			_last_reload_btn_text = btn_txt
			reload_btn.text = btn_txt
		ammo_label.text = "%d / %d  (+%d)" % [in_mag, mag_size, reserve]
		reload_bar.value = (float(in_mag) / float(maxi(mag_size, 1))) * 100.0
		if _last_mag >= 0 and in_mag < _last_mag:
			_ammo_pop = maxf(_ammo_pop, 1.12)
		_last_mag = in_mag
		var color_key := 0 if (in_mag <= 0 and reserve <= 0) else (1 if in_mag <= 1 else 2)
		if _last_ammo_color_key != color_key:
			_last_ammo_color_key = color_key
			if color_key == 0:
				ammo_label.add_theme_color_override("font_color", Color(1.0, 0.30, 0.26))
				if _reload_fill_sb != null:
					_reload_fill_sb.bg_color = Color(1.0, 0.24, 0.22)
			elif color_key == 1:
				ammo_label.add_theme_color_override("font_color", Color(1.0, 0.62, 0.20))
				if _reload_fill_sb != null:
					_reload_fill_sb.bg_color = Color(1.0, 0.56, 0.16)
			else:
				ammo_label.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0))
				if _reload_fill_sb != null:
					_reload_fill_sb.bg_color = Color(0.32, 0.92, 1.0)
		reload_btn.disabled = (in_mag >= mag_size or reserve <= 0)


func _on_ultimate_updated(charge: float, ready: bool) -> void:
	orbital_btn.visible = GameState.phase == GameState.Phase.PLAYING
	if not GameState.has_any_ability():
		orbital_btn.disabled = true
		orbital_btn.text = "ABILITY LOCKED • SHOP"
		if _last_orbital_ready != -2:
			_last_orbital_ready = -2
			_last_orbital_ab_id = ""
			_style_button(orbital_btn, Color(0.10, 0.12, 0.20, 0.80), Color(0.10, 0.12, 0.20), Color(0.10, 0.12, 0.20), Color(0.34, 0.38, 0.48, 0.65), 15 if not _is_touch else 19)
		return
	var ab_def := GameState.get_selected_ability_def()
	var ab_id := GameState.selected_ability
	var ab_name := str(ab_def.get("name", "ABILITY"))
	var ab_accent: Color = ab_def.get("accent", Color(0.35, 0.86, 1.0)) as Color
	orbital_btn.disabled = not ready
	var ready_int := 1 if ready else 0
	if ready:
		orbital_btn.text = ("%s! [E]" if not _is_touch else "%s!") % ab_name
		if _last_orbital_ready != ready_int or _last_orbital_ab_id != ab_id:
			_last_orbital_ready = ready_int
			_last_orbital_ab_id = ab_id
			_style_button(orbital_btn, ab_accent.darkened(0.35), ab_accent.darkened(0.15), ab_accent.darkened(0.50), Color(1.0, 0.94, 0.32), 18 if not _is_touch else 22)
	else:
		orbital_btn.text = "%s %d%%" % [ab_name, int(round(charge))]
		if _last_orbital_ready != ready_int or _last_orbital_ab_id != ab_id:
			_last_orbital_ready = ready_int
			_last_orbital_ab_id = ab_id
			_style_button(orbital_btn, Color(0.08, 0.18, 0.32, 0.84), Color(0.12, 0.24, 0.40), Color(0.06, 0.14, 0.26), ab_accent.darkened(0.15), 17 if not _is_touch else 21)


func _on_announcer_callout(text: String, color: Color) -> void:
	if GameState.phase != GameState.Phase.PLAYING:
		return
	announcer_label.text = text
	announcer_label.add_theme_color_override("font_color", color)
	announcer_label.visible = true
	announcer_label.modulate = Color(1.0, 1.0, 1.0, 1.0)
	announcer_label.pivot_offset = announcer_label.size * 0.5
	announcer_label.scale = Vector2(1.55, 1.55)
	_announcer_timer = _announcer_duration


func _on_boss_hp_changed(active: bool, boss_name: String, hp: int, max_hp: int) -> void:
	_boss_active = active
	boss_holder.visible = active and GameState.phase == GameState.Phase.PLAYING
	if active:
		boss_name_label.text = "%s (%d / %d)" % [boss_name, hp, max_hp]
		boss_hp_bar.max_value = maxf(float(max_hp), 1.0)
		boss_hp_bar.value = float(hp)
		if _boss_fill_sb != null:
			_boss_fill_sb.bg_color = Color(1.0, 0.20, 0.62) if boss_name.contains("PHASE 2") else Color(1.0, 0.22, 0.20)


func _on_story_objective_changed(chapter_title: String, stage_title: String, objective_text: String, progress_text: String, accent: Color) -> void:
	story_chapter_lbl.text = chapter_title
	story_chapter_lbl.add_theme_color_override("font_color", accent.lightened(0.22))
	story_stage_lbl.text = "•  " + stage_title + "  •"
	story_progress_lbl.text = progress_text
	story_goal_lbl.text = objective_text
	story_objective_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.10, 0.22, 0.88), accent, 12, 2))
	story_objective_holder.visible = (GameState.selected_mode == GameState.GameMode.STORY and GameState.phase == GameState.Phase.PLAYING)


func _on_wave_cleared(w: int) -> void:
	if GameState.phase != GameState.Phase.PLAYING:
		return
	if GameState.selected_mode == GameState.GameMode.STORY:
		_show_banner("ACT %d CLEARED!" % w, "+10 ICE & +10 FISH! PREPARING NEXT ACT!", Color(0.32, 1.0, 0.62))
	else:
		_show_banner("WAVE %d CLEARED!" % w, "+10 ICE, +10 FISH & PEARL BONUS!", Color(0.32, 1.0, 0.62))


func _on_event_banner(title: String, subtitle: String, color: Color) -> void:
	_show_banner(title, subtitle, color, 2.7)


func _show_banner(title: String, subtitle: String, color: Color, duration: float = 2.1) -> void:
	if GameState.phase == GameState.Phase.TITLE:
		return
	event_title_label.text = title
	event_title_label.add_theme_color_override("font_color", color)
	event_sub_label.text = subtitle
	event_sub_label.visible = not subtitle.is_empty()
	event_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.12, 0.24, 0.92), color, 18, 3))
	event_panel.visible = true
	_banner_timer = duration


func _on_story_banter(speaker_id: String, text: String, priority: int, vo_key: String = "") -> void:
	if GameState.phase != GameState.Phase.PLAYING or cutscene_overlay.visible:
		return
	var entry := {"speaker_id": speaker_id, "text": text, "priority": priority, "vo_key": vo_key}
	if _radio_timer <= 0.0 or priority > _radio_priority:
		_display_radio_message(entry)
	elif _radio_queue.size() < 2:
		_radio_queue.append(entry)


func _display_radio_message(entry: Dictionary) -> void:
	var speaker_id := str(entry.get("speaker_id", "pippin"))
	var text := str(entry.get("text", ""))
	var priority := int(entry.get("priority", 1))
	var vo_key := str(entry.get("vo_key", ""))
	var prof := StoryData.get_speaker_profile(speaker_id)
	var col: Color = prof.get("color", Color(0.42, 0.96, 1.0)) as Color
	var bg: Color = prof.get("bg", Color(0.06, 0.18, 0.30, 0.95)) as Color

	radio_badge_label.text = str(prof.get("badge", "★"))
	radio_badge_label.add_theme_color_override("font_color", col.lightened(0.25))
	radio_badge.add_theme_stylebox_override("panel", _make_panel_style(bg, col, 12, 2))
	radio_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.10, 0.22, 0.92), col, 14, 2))

	radio_speaker.text = str(prof.get("name", "RADIO"))
	radio_speaker.add_theme_color_override("font_color", col)
	radio_role.text = "• " + str(prof.get("role", ""))
	radio_line.text = text

	radio_panel.visible = true
	radio_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)
	radio_panel.pivot_offset = Vector2(0.0, radio_panel.size.y)
	radio_panel.scale = Vector2(1.08, 1.08)
	_radio_duration = clampf(2.6 + float(text.length()) * 0.032, 3.0, 4.8)
	_radio_timer = _radio_duration
	_radio_priority = priority
	AudioManager.play_radio_chatter(speaker_id, vo_key, priority)


func _on_screen_flash(color: Color, strength: float) -> void:
	if GameState.phase == GameState.Phase.TITLE:
		return
	_flash_color = color
	_flash_alpha = maxf(_flash_alpha, clampf(strength, 0.0, 0.65))


func _on_popup_requested(world_pos: Vector3, text: String, color: Color, big: bool) -> void:
	if GameState.phase != GameState.Phase.PLAYING:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.is_position_behind(world_pos):
		return
	while _active_popups.size() >= MAX_ACTIVE_POPUPS:
		var oldest: Dictionary = _active_popups.pop_front()
		var old_lbl: Label = oldest.get("node")
		if is_instance_valid(old_lbl):
			old_lbl.queue_free()

	var screen_pos := cam.unproject_position(world_pos)
	var lbl := Label.new()
	lbl.text = text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_override("font", _display_font)
	lbl.add_theme_font_size_override("font_size", 32 if big else 23)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.14, 0.95))
	lbl.add_theme_constant_override("outline_size", 5 if big else 4)
	lbl.position = screen_pos - Vector2(68.0, 16.0)
	lbl.pivot_offset = Vector2(68.0, 16.0)
	lbl.scale = Vector2(1.45, 1.45) if big else Vector2(1.2, 1.2)
	popup_layer.add_child(lbl)
	_active_popups.append({
		"node": lbl,
		"age": 0.0,
		"dur": 1.08 if big else 0.82,
	})


func _process(delta: float) -> void:
	if skins_overlay.visible and _preview_pivot != null:
		_preview_anim_t += delta
		_preview_pivot.rotation.y += delta * 1.15
		var p_bob := 0.0
		if _preview_skin_id == "emperor":
			p_bob = 0.22 + sin(_preview_anim_t * 2.1) * 0.14
		elif _preview_skin_id == "starlight":
			p_bob = 0.16 + sin(_preview_anim_t * 1.9) * 0.12
		elif _preview_skin_id == "cyber":
			p_bob = 0.08 + sin(_preview_anim_t * 4.8) * 0.06
		else:
			p_bob = absf(sin(_preview_anim_t * 2.4)) * 0.06
		_preview_pivot.position.y = p_bob
		if _preview_skin_accessories != null:
			PENGUIN_SCRIPT.animate_skin_accessories(_preview_skin_accessories, _preview_skin_id, _preview_anim_t, false)
		if _preview_fish != null:
			_preview_fish.position.y = 1.38 + sin(_preview_anim_t * 3.4) * 0.16
			_preview_fish.rotation.y = _preview_anim_t * 2.8
			_preview_fish.rotation.z = sin(_preview_anim_t * 2.6) * 0.24
		if _preview_base_ring != null:
			var rs := 1.0 + sin(_preview_anim_t * 3.0) * 0.04
			_preview_base_ring.scale = Vector3(rs, 1.0, rs)
	if get_tree().paused:
		return
	if _flash_alpha > 0.0:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 2.2)
		screen_flash.color = Color(_flash_color.r, _flash_color.g, _flash_color.b, _flash_alpha)
	elif screen_flash.color.a > 0.0:
		screen_flash.color = Color(1, 1, 1, 0)

	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0:
			event_panel.visible = false

	# Live non-blocking Character Radio banter pop-in & fade
	if _radio_timer > 0.0:
		_radio_timer -= delta
		radio_panel.scale = radio_panel.scale.lerp(Vector2.ONE, clampf(delta * 12.0, 0.0, 1.0))
		if _radio_timer < 0.45:
			radio_panel.modulate.a = clampf(_radio_timer / 0.45, 0.0, 1.0)
		if _radio_timer <= 0.0:
			_radio_priority = 0
			if not _radio_queue.is_empty() and GameState.phase == GameState.Phase.PLAYING and not cutscene_overlay.visible:
				var next_entry: Dictionary = _radio_queue.pop_front()
				_display_radio_message(next_entry)
			else:
				radio_panel.visible = false

	# Cutscene dialogue typewriter reveal
	if cutscene_overlay.visible and dialogue_text.text.length() < _cutscene_full_text.length():
		_cutscene_char_f += delta * 54.0
		var chars := mini(_cutscene_full_text.length(), int(_cutscene_char_f))
		dialogue_text.text = _cutscene_full_text.substr(0, chars)

	# Fever Mode pulsing hype glow (throttled theme override ~15 Hz)
	if GameState.fever_active and fever_holder.visible:
		_fever_pulse_t += delta * 10.0
		_fever_ui_accum += delta
		var w := 0.5 + 0.5 * sin(_fever_pulse_t)
		var col := Color(1.0, 0.88, 0.16).lerp(Color(1.0, 0.24, 0.86), w)
		if _fever_fill_sb != null:
			_fever_fill_sb.bg_color = col
		if _fever_panel_sb != null:
			_fever_panel_sb.border_color = col
		if _fever_ui_accum >= 0.066:
			_fever_ui_accum = 0.0
			fever_label.add_theme_color_override("font_color", col.lightened(0.2))

	# Orbital Strike Ready pulse
	if orbital_btn.visible and not orbital_btn.disabled:
		_orbital_pulse_t += delta * 8.0
		var sc := 1.0 + sin(_orbital_pulse_t) * 0.05
		orbital_btn.pivot_offset = orbital_btn.size * 0.5
		orbital_btn.scale = Vector2(sc, sc)
	elif orbital_btn.scale != Vector2.ONE:
		orbital_btn.scale = Vector2.ONE

	# Punchy HUD micro-bounces (skipped once settled)
	if _score_pop > 1.008:
		_score_pop = lerpf(_score_pop, 1.0, clampf(delta * 14.0, 0.0, 1.0))
		score_panel.pivot_offset = score_panel.size * 0.5
		score_panel.scale = Vector2(_score_pop, _score_pop)
	elif _score_pop != 1.0:
		_score_pop = 1.0
		score_panel.scale = Vector2.ONE

	if _pearl_pop > 1.008:
		_pearl_pop = lerpf(_pearl_pop, 1.0, clampf(delta * 14.0, 0.0, 1.0))
		pearl_panel.pivot_offset = pearl_panel.size * 0.5
		pearl_panel.scale = Vector2(_pearl_pop, _pearl_pop)
	elif _pearl_pop != 1.0:
		_pearl_pop = 1.0
		pearl_panel.scale = Vector2.ONE

	if _combo_pop > 1.008:
		_combo_pop = lerpf(_combo_pop, 1.0, clampf(delta * 14.0, 0.0, 1.0))
		combo_box.pivot_offset = combo_box.size * 0.5
		combo_box.scale = Vector2(_combo_pop, _combo_pop)
	elif _combo_pop != 1.0:
		_combo_pop = 1.0
		combo_box.scale = Vector2.ONE

	if _hp_pop > 1.008:
		_hp_pop = lerpf(_hp_pop, 1.0, clampf(delta * 14.0, 0.0, 1.0))
		health_panel.pivot_offset = health_panel.size * 0.5
		health_panel.scale = Vector2(_hp_pop, _hp_pop)
	elif _hp_pop != 1.0:
		_hp_pop = 1.0
		health_panel.scale = Vector2.ONE

	if _ammo_pop > 1.008:
		_ammo_pop = lerpf(_ammo_pop, 1.0, clampf(delta * 14.0, 0.0, 1.0))
		ammo_panel.pivot_offset = ammo_panel.size * 0.5
		ammo_panel.scale = Vector2(_ammo_pop, _ammo_pop)
	elif _ammo_pop != 1.0:
		_ammo_pop = 1.0
		ammo_panel.scale = Vector2.ONE

	# Low-ammo pulse warning
	if GameState.phase == GameState.Phase.PLAYING and (not GameState.fish_reloading) and GameState.fish_in_mag <= 1 and ammo_panel.visible:
		_low_ammo_pulse_t += delta * 9.0
		var lp := 1.0 + sin(_low_ammo_pulse_t) * 0.06
		ammo_label.pivot_offset = ammo_label.size * 0.5
		ammo_label.scale = Vector2(lp, lp)
	elif ammo_label.scale != Vector2.ONE:
		ammo_label.scale = Vector2.ONE

	# Announcer callout pop-in bounce & fade
	if _announcer_timer > 0.0:
		_announcer_timer -= delta
		announcer_label.pivot_offset = announcer_label.size * 0.5
		announcer_label.scale = announcer_label.scale.lerp(Vector2.ONE, clampf(delta * 14.0, 0.0, 1.0))
		if _announcer_timer < 0.35:
			announcer_label.modulate.a = clampf(_announcer_timer / 0.35, 0.0, 1.0)
		if _announcer_timer <= 0.0:
			announcer_label.visible = false

	for i in range(_active_popups.size() - 1, -1, -1):
		var p: Dictionary = _active_popups[i]
		var lbl: Label = p["node"]
		if not is_instance_valid(lbl):
			_active_popups.remove_at(i)
			continue
		var age: float = p["age"] + delta
		var dur: float = p["dur"]
		p["age"] = age
		if age >= dur:
			lbl.queue_free()
			_active_popups.remove_at(i)
		else:
			lbl.position.y -= 60.0 * delta
			if absf(lbl.scale.x - 1.0) >= 0.01:
				lbl.scale = lbl.scale.lerp(Vector2.ONE, clampf(delta * 12.0, 0.0, 1.0))
			var u := age / dur
			lbl.modulate.a = clampf(1.0 - u * u, 0.0, 1.0)
