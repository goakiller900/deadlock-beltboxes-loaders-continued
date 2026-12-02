local DBL = require("prototypes.shared")
require("prototypes.stacked_weight")
require("prototypes.stacked_fuel")
require("prototypes.stacked_spoilage")
local stacked_groups = require("prototypes.stacked_groups")

-- Only types accepted by the public stacking API may replace a queued source item.
-- Other mods can move a prototype between item categories before final fixes.
local stackable_item_types = {
	"item", "ammo", "gun", "tool", "repair-tool", "module",
	"item-with-label", "item-with-tags", "capsule", "rail-planner",
}

local function resolve_item_type(item_name, registered_type)
	if data.raw[registered_type] and data.raw[registered_type][item_name] then
		return registered_type
	end
	for _, candidate_type in ipairs(stackable_item_types) do
		if data.raw[candidate_type] and data.raw[candidate_type][item_name] then
			return candidate_type
		end
	end
	return nil
end

local function get_localised_name(item_name, item_type)
	local source = data.raw[item_type] and data.raw[item_type][item_name]
	if source and source.localised_name then
		return source.localised_name
	end
	return {"item-name."..item_name}
end

local items_to_update = {}
function DBL.create_stacked_item(item_name, item_type, graphic_path, icon_size, stack_size, mipmap_levels)
	DBL.debug(string.format("Creating stacked item: %s", item_name))
	local temp_icons, stacked_icons
	if graphic_path then
		stacked_icons = { { icon = graphic_path, icon_size = icon_size, icon_mipmaps = mipmap_levels } }
	else
		local base_item = data.raw[item_type][item_name]
		if base_item.icons then
			temp_icons = table.deepcopy(base_item.icons)
			for _, icons_layer in pairs(temp_icons) do
				if not icons_layer.icon_size then icons_layer.icon_size = base_item.icon_size end
			end
		elseif base_item.icon then
			if not base_item.icon_size then
				DBL.log_error(string.format("Can't create layered icon for item (%s), base item defines icon but no icon_size", item_name))
				return
			end
			temp_icons = { { icon = base_item.icon, icon_size = base_item.icon_size, icon_mipmaps = base_item.icon_mipmaps } }
		else
			DBL.log_error(string.format("Can't create stacks for item with no icon properties (%s)", item_name))
			return
		end
		DBL.log_warning(string.format("creating layered stack icon (%s), this is %dx more rendering effort than a custom icon!", item_name, 1+(#temp_icons*3)))
		stacked_icons = { { icon = "__deadlock-beltboxes-loaders-continued__/graphics/icons/square/blank.png", scale = 1, icon_size = 32 } }
		for i = 1, -1, -1 do
			for _,layer in pairs(temp_icons) do
				layer.scale = 0.85 * 32/layer.icon_size
				layer.shift = {0, i*3}
				table.insert(stacked_icons, table.deepcopy(layer))
			end
		end
	end
	data:extend({
		{
			type = "item",
			name = string.format("deadlock-stack-%s", item_name),
			localised_name = {"item-name.deadlock-stacking-stack", get_localised_name(item_name, item_type), tostring(stack_size)},
			icons = stacked_icons,
			stack_size = math.floor(data.raw[item_type][item_name].stack_size/stack_size),
			flags = {},
			subgroup = stacked_groups.for_item(item_name, item_type),
			order = DBL.item_order[item_name],
			allow_decomposition = false,
			auto_recycle = false,
		}
	})
	items_to_update[string.format("deadlock-stack-%s", item_name)] = {
		item_name = item_name,
		item_type = item_type,
	}
	DBL.debug(string.format("Created stacked item: %s", item_name))
end

function DBL.update_stacked_item(item_name, item_type)
	local stacked_item_name = string.format("deadlock-stack-%s", item_name)
	local current_type = resolve_item_type(item_name, item_type)
	if not current_type then
		DBL.log_warning("Item \""..item_name.."\" appears to have been deleted since it was added to the deferred item updates list, destroying its generated stack.")
		items_to_update[stacked_item_name] = nil
		deadlock.destroy_stack(item_name)
		return false
	end
	if current_type ~= item_type then
		DBL.log_warning(string.format(
			"Item \"%s\" changed prototype type from %s to %s; updating its generated stack.",
			item_name, item_type, current_type
		))
		item_type = current_type
	end
	if not data.raw.item[stacked_item_name] then
		DBL.log_warning("Stacked item \""..stacked_item_name.."\" appears to have been deleted since it was created, skipping it.")
		return false
	end

	local stack_size = deadlock.get_item_stack_density(item_name, item_type)
	data.raw.item[stacked_item_name].subgroup = stacked_groups.for_item(item_name, item_type)
	for _, prefix in ipairs({"deadlock-stacks-stack-", "deadlock-stacks-unstack-"}) do
		local recipe = data.raw.recipe[prefix .. item_name]
		if recipe then recipe.subgroup = data.raw.item[stacked_item_name].subgroup end
	end
	data.raw.item[stacked_item_name].stack_size = math.floor(data.raw[item_type][item_name].stack_size/stack_size)
	data.raw.item[stacked_item_name].localised_name = {"item-name.deadlock-stacking-stack", get_localised_name(item_name, item_type), tostring(stack_size)}
	if data.raw[item_type][item_name].stack_size % stack_size > 0 then
		DBL.log_warning(string.format("Full stack density for %s is reduced to %d from source stack size %d, doesn't divide cleanly by %d", stacked_item_name, (data.raw.item[stacked_item_name].stack_size * stack_size), data.raw[item_type][item_name].stack_size, stack_size))
	end
	if not DBL.update_stacked_spoilage(stacked_item_name, item_name, item_type) then
		DBL.log_warning(string.format(
			"Destroying unsafe spoilable stack %s because its spoil conversion cannot be represented exactly",
			stacked_item_name
		))
		items_to_update[stacked_item_name] = nil
		deadlock.destroy_stack(item_name)
		return false
	end
	DBL.update_stacked_fuel(stacked_item_name, item_name, item_type)
	DBL.update_stacked_weight(stacked_item_name, item_name, item_type)
	return true
end

function DBL.deferred_stacked_item_updates()
	for _, item_table in pairs(items_to_update) do
		DBL.update_stacked_item(item_table.item_name, item_table.item_type)
	end
end

function DBL.create_stacking_recipes(item_name, item_type, stack_size)
	DBL.debug(string.format("Creating recipes: %s", item_name))
	local base_item = data.raw.item[string.format("deadlock-stack-%s", item_name)]
	local base_icons = data.raw.item[string.format("deadlock-stack-%s", item_name)].icons
	if not base_icons then
		base_icons = { { icon = base_item.icon, icon_size = base_item.icon_size, icon_mipmaps = base_item.icon_mipmaps } }
	end
	local stack_speed_modifier = stack_size / DBL.STACK_SIZE
	local stack_icons = table.deepcopy(base_icons)
	table.insert(stack_icons,
		{
			icon = "__deadlock-beltboxes-loaders-continued__/graphics/icons/square/arrow-d-64.png",
			scale = 0.25,
			icon_size = 64,
		}
	)
	data:extend({
		{
			type = "recipe",
			name = string.format("deadlock-stacks-stack-%s", item_name),
			localised_name = {"recipe-name.deadlock-stacking-stack", get_localised_name(item_name, item_type)},
			categories = {"stacking"},
			group = "intermediate-products",
			subgroup = data.raw.item[string.format("deadlock-stack-%s", item_name)].subgroup,
			order = DBL.recipe_order[item_name].."[a]",
			enabled = false,
			allow_decomposition = false,
			auto_recycle = false,
			ingredients = {{type = "item", name = item_name, amount = stack_size * DBL.RECIPE_MULTIPLIER}},
			results = {{type = "item", name = string.format("deadlock-stack-%s", item_name), amount = DBL.RECIPE_MULTIPLIER}},
			energy_required = DBL.CRAFT_TIME * DBL.RECIPE_MULTIPLIER * stack_speed_modifier,
			icons = stack_icons,
			hidden = true,
			allow_as_intermediate = false,
			hide_from_stats = true,
		}
	})
	local unstack_icons = table.deepcopy(base_icons)
	table.insert(unstack_icons,
		{
			icon = "__deadlock-beltboxes-loaders-continued__/graphics/icons/square/arrow-u-64.png",
			scale = 0.25,
			icon_size = 64,
		}
	)
	data:extend({
		{
			type = "recipe",
			name = string.format("deadlock-stacks-unstack-%s", item_name),
			localised_name = {"recipe-name.deadlock-stacking-unstack", get_localised_name(item_name, item_type)},
			categories = {"unstacking"},
			group = "intermediate-products",
			subgroup = data.raw.item[string.format("deadlock-stack-%s", item_name)].subgroup,
			order = DBL.recipe_order[item_name].."[b]",
			enabled = false,
			allow_decomposition = false,
			auto_recycle = false,
			ingredients = {{type = "item", name = string.format("deadlock-stack-%s", item_name), amount = DBL.RECIPE_MULTIPLIER}},
			results = {{type = "item", name = item_name, amount = stack_size * DBL.RECIPE_MULTIPLIER}},
			energy_required = DBL.CRAFT_TIME * DBL.RECIPE_MULTIPLIER * stack_speed_modifier,
			icons = unstack_icons,
			hidden = settings.startup["deadlock-stacking-hide-unstacking"].value,
			allow_as_intermediate = false,
			hide_from_stats = true,
		}
	})
	DBL.debug(string.format("Created recipes: %s", item_name))
end

function DBL.add_stacks_to_tech(item_name, target_technology)
	local recipes = {}
	for _, effect in pairs(data.raw.technology[target_technology].effects) do
		if effect.type == "unlock-recipe" then
			recipes[effect.recipe] = true
		end
	end
	if recipes[string.format("deadlock-stacks-stack-%s", item_name)] then
		DBL.log_warning(string.format("Skipping already added tech effect for stacking %s", item_name))
	else
		table.insert(data.raw.technology[target_technology].effects,
			{
				type = "unlock-recipe",
				recipe = string.format("deadlock-stacks-stack-%s", item_name),
			}
		)
	end
	if recipes[string.format("deadlock-stacks-unstack-%s", item_name)] then
		DBL.log_warning(string.format("Skipping already added tech effect for unstacking %s", item_name))
	else
		table.insert(data.raw.technology[target_technology].effects,
			{
				type = "unlock-recipe",
				recipe = string.format("deadlock-stacks-unstack-%s", item_name),
			}
		)
	end
	DBL.debug(string.format("Added stacks for %s to tech %s", item_name, target_technology))
end
