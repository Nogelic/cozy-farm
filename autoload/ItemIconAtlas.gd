extends Node

const SHEET_CROPS := "res://assets/sprites/crops_and_props.png"
const SHEET_ANIMALS := "res://assets/sprites/animals_and_decor.png"
const SHEET_MINE := "res://assets/sprites/mine_and_kitchen.png"
const SHEET_ICONS := "res://assets/sprites/item_icons.png"

const ITEM_SPECS := {
	# Tools (item_icons.png row 0)
	"tool_hoe": [SHEET_ICONS, 0, 0],
	"tool_watering_can": [SHEET_ICONS, 16, 0],
	"tool_scythe": [SHEET_ICONS, 32, 0],
	"tool_axe": [SHEET_ICONS, 48, 0],
	"tool_pickaxe": [SHEET_ICONS, 64, 0],
	"tool_rod": [SHEET_ICONS, 80, 0],

	# Seeds (item_icons.png row 1 cols 0..5)
	"seed_parsnip": [SHEET_ICONS, 0, 16],
	"seed_strawberry": [SHEET_ICONS, 16, 16],
	"seed_melon": [SHEET_ICONS, 32, 16],
	"seed_pumpkin": [SHEET_ICONS, 48, 16],
	"seed_moonberry": [SHEET_ICONS, 64, 16],
	"seed_glowshroom": [SHEET_ICONS, 80, 16],

	# Wood & Stone (item_icons.png row 1 cols 6..7)
	"res_wood": [SHEET_ICONS, 96, 16],
	"res_stone": [SHEET_ICONS, 112, 16],

	# Fish (item_icons.png row 2 + (0, 48))
	"fish_carp": [SHEET_ICONS, 0, 32],
	"fish_catfish": [SHEET_ICONS, 16, 32],
	"fish_salmon": [SHEET_ICONS, 32, 32],
	"fish_ice_perch": [SHEET_ICONS, 48, 32],
	"fish_tuna": [SHEET_ICONS, 64, 32],
	"fish_legend_spring": [SHEET_ICONS, 80, 32],
	"fish_legend_summer": [SHEET_ICONS, 96, 32],
	"fish_legend_fall": [SHEET_ICONS, 112, 32],
	"fish_legend_winter": [SHEET_ICONS, 0, 48],

	# Metal Bars & Magical Products (item_icons.png row 3 cols 1..5)
	"bar_copper": [SHEET_ICONS, 16, 48],
	"bar_iron": [SHEET_ICONS, 32, 48],
	"bar_gold": [SHEET_ICONS, 48, 48],
	"prod_mana_dew": [SHEET_ICONS, 64, 48],
	"prod_slime_jelly": [SHEET_ICONS, 80, 48],

	# Classic Foods (item_icons.png row 4)
	"food_fried_egg": [SHEET_ICONS, 0, 64],
	"food_pumpkin_soup": [SHEET_ICONS, 16, 64],
	"food_strawberry_jam": [SHEET_ICONS, 32, 64],
	"food_cheese": [SHEET_ICONS, 48, 64],
	"food_mayo": [SHEET_ICONS, 64, 64],
	"food_mana_elixir": [SHEET_ICONS, 80, 64],
	"food_moonberry_pie": [SHEET_ICONS, 96, 64],
	"food_slime_candy": [SHEET_ICONS, 112, 64],

	# Crops, Farm Props & Forageables (crops_and_props.png)
	"crop_parsnip": [SHEET_CROPS, 48, 0],
	"crop_strawberry": [SHEET_CROPS, 48, 16],
	"crop_melon": [SHEET_CROPS, 48, 32],
	"crop_pumpkin": [SHEET_CROPS, 48, 48],
	"crop_moonberry": [SHEET_CROPS, 48, 64],
	"crop_glowshroom": [SHEET_CROPS, 48, 80],
	"craft_sprinkler": [SHEET_CROPS, 0, 96],
	"craft_scarecrow": [SHEET_CROPS, 16, 96],
	"forage_berry": [SHEET_CROPS, 0, 112],
	"forage_mushroom": [SHEET_CROPS, 16, 112],
	"forage_wildflower": [SHEET_CROPS, 32, 112],
	"artisan_preserves_jar": [SHEET_CROPS, 80, 96],
	"artisan_cheese_press": [SHEET_CROPS, 96, 96],
	"sprinkler_lv2": [SHEET_CROPS, 112, 96],
	"artisan_berry_jam": [SHEET_CROPS, 48, 112],
	"artisan_pickles": [SHEET_CROPS, 64, 112],
	"artisan_aged_cheese": [SHEET_CROPS, 80, 112],
	"artisan_golden_cheese": [SHEET_CROPS, 96, 112],
	"trophy_ancient_tree": [SHEET_CROPS, 112, 112],

	# Animal Products, Hay & Farm Decorations (animals_and_decor.png)
	"prod_egg": [SHEET_ANIMALS, 0, 16],
	"prod_golden_egg": [SHEET_ANIMALS, 16, 16],
	"prod_milk": [SHEET_ANIMALS, 32, 16],
	"prod_golden_milk": [SHEET_ANIMALS, 48, 16],
	"item_hay": [SHEET_ANIMALS, 64, 16],
	"deco_lantern": [SHEET_ANIMALS, 0, 32],
	"deco_stone_path": [SHEET_ANIMALS, 16, 32],
	"deco_fence": [SHEET_ANIMALS, 32, 32],
	"deco_flower_pot": [SHEET_ANIMALS, 48, 32],
	"deco_bench": [SHEET_ANIMALS, 64, 32],

	# Kitchen Dishes, Gems, Ores & Coal (mine_and_kitchen.png)
	"food_turnip_soup": [SHEET_MINE, 0, 48],
	"food_omelette": [SHEET_MINE, 16, 48],
	"food_grilled_fish": [SHEET_MINE, 32, 48],
	"food_berry_jam_toast": [SHEET_MINE, 48, 48],
	"food_mushroom_skewer": [SHEET_MINE, 64, 48],
	"food_golden_pudding": [SHEET_MINE, 80, 48],
	"food_veggie_stirfry": [SHEET_MINE, 96, 48],
	"food_honey_herb_tea": [SHEET_MINE, 112, 48],
	"food_miners_bento": [SHEET_MINE, 128, 48],
	"food_hearty_stew": [SHEET_MINE, 144, 48],
	"gem_quartz": [SHEET_MINE, 0, 80],
	"gem_amethyst": [SHEET_MINE, 16, 80],
	"gem_ruby": [SHEET_MINE, 32, 80],
	"gem_emerald": [SHEET_MINE, 48, 80],
	"ore_copper": [SHEET_MINE, 64, 80],
	"ore_iron": [SHEET_MINE, 80, 80],
	"ore_gold": [SHEET_MINE, 96, 80],
	"res_coal": [SHEET_MINE, 112, 80]
}

var _sheet_cache: Dictionary = {}
var _icon_cache: Dictionary = {}

func _exit_tree() -> void:
	clear_cache()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		clear_cache()

func clear_cache() -> void:
	for k in _icon_cache.keys():
		var at: AtlasTexture = _icon_cache[k] as AtlasTexture
		if at != null:
			at.atlas = null
	_icon_cache.clear()
	_sheet_cache.clear()

func _get_sheet(path: String) -> Texture2D:
	if _sheet_cache.has(path):
		return _sheet_cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path) as Texture2D
	if tex != null:
		_sheet_cache[path] = tex
	return tex

func get_icon(item_id: String) -> AtlasTexture:
	if _icon_cache.has(item_id):
		return _icon_cache[item_id] as AtlasTexture
	if not ITEM_SPECS.has(item_id):
		return null
	var spec: Array = ITEM_SPECS[item_id]
	var sheet: Texture2D = _get_sheet(str(spec[0]))
	if sheet == null:
		return null
	var region := Rect2(int(spec[1]), int(spec[2]), 16, 16)
	var sheet_bounds := Rect2(Vector2.ZERO, sheet.get_size())
	if not sheet_bounds.encloses(region):
		return null
	var atlas := AtlasTexture.new()
	atlas.atlas = sheet
	atlas.region = region
	_icon_cache[item_id] = atlas
	return atlas

func create_icon_rect(item_id: String, icon_size: int = 16) -> TextureRect:
	var tr := TextureRect.new()
	tr.name = "ItemIcon"
	tr.custom_minimum_size = Vector2(icon_size, icon_size)
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.texture = get_icon(item_id)
	return tr
