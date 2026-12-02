-- Track only subgroups created by this mod; other mods own their own rows.
local groups = {}
local generated = {}

function groups.ensure(group_name)
	if not data.raw["item-group"][group_name] then
		group_name = "intermediate-products"
	end
	local name = "stacks-" .. group_name
	if not data.raw["item-subgroup"][name] then
		data:extend({{
			type = "item-subgroup",
			name = name,
			group = group_name,
			order = "zzzzz",
		}})
		generated[name] = true
	end
	return name
end

function groups.for_item(item_name, item_type)
	local item = data.raw[item_type][item_name]
	local subgroup = item.subgroup and data.raw["item-subgroup"][item.subgroup]
	return groups.ensure(subgroup and subgroup.group)
end

function groups.repair_removed_groups()
	for name in pairs(generated) do
		local subgroup = data.raw["item-subgroup"][name]
		if subgroup and not data.raw["item-group"][subgroup.group] then
			-- Keep the subgroup identity and any third-party references intact.
			-- Do not recreate a crafting tab another mod deliberately removed.
			subgroup.group = "intermediate-products"
		end
	end
end

return groups
