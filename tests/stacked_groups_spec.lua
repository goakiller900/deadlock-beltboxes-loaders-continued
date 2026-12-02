local assertions = 0
local function expect(condition, message)
	assertions = assertions + 1
	assert(condition, message)
end

data = {raw = {
	["item-group"] = {
		["intermediate-products"] = {name = "intermediate-products"},
		["kr-smelting-crafting"] = {name = "kr-smelting-crafting"},
		logistics = {name = "logistics"},
	},
	["item-subgroup"] = {
		["smelting-products"] = {group = "kr-smelting-crafting"},
		["foreign-row"] = {group = "logistics", order = "custom"},
	},
	item = {plate = {subgroup = "smelting-products"}},
	recipe = {},
	character = {character = {crafting_categories = {"crafting"}}},
}}
function data:extend(prototypes)
	for _, p in ipairs(prototypes) do self.raw[p.type][p.name] = p end
end
local groups = require("prototypes.stacked_groups")
local row_name = groups.for_item("plate", "item")
local row = data.raw["item-subgroup"][row_name]
expect(row_name == "stacks-kr-smelting-crafting", "initial stack row uses source tab")
expect(row.group == "kr-smelting-crafting", "initial row references existing group")

-- K2SO removes the temporary smelting group after initial prototypes exist.
data.raw["item-group"]["kr-smelting-crafting"] = nil
data.raw["item-subgroup"]["smelting-products"].group = "intermediate-products"
local deferred_called = false
deadlock = {deferred_stacked_item_updates = function() deferred_called = true end}
dofile("data-final-fixes.lua")
expect(deferred_called, "existing final stack updates still run")
expect(row.group == "intermediate-products", "final fixes repair removed group reference")
expect(data.raw["item-subgroup"][row_name] == row, "subgroup identity remains intact")
expect(not data.raw["item-group"]["kr-smelting-crafting"], "removed tab is not recreated")
expect(data.raw["item-subgroup"]["foreign-row"].order == "custom", "unrelated rows stay unchanged")
expect(groups.for_item("plate", "item") == "stacks-intermediate-products", "moved source follows current tab")

data.raw["item-group"].late = {name = "late"}
data.raw["item-subgroup"].late = {group = "late"}
data.raw.item.plate.subgroup = "late"
expect(groups.for_item("plate", "item") == "stacks-late", "late-added tab receives a row on demand")
expect(data.raw["item-subgroup"]["stacks-late"].group == "late", "late row has a valid parent")

data.raw.item.plate.subgroup = "missing"
expect(groups.for_item("plate", "item") == "stacks-intermediate-products", "missing source subgroup falls back safely")
data.raw.item.plate.subgroup = nil
expect(groups.for_item("plate", "item") == "stacks-intermediate-products", "default source subgroup falls back safely")
data.raw["item-subgroup"]["stacks-late"].group = "logistics"
groups.repair_removed_groups()
expect(data.raw["item-subgroup"]["stacks-late"].group == "logistics", "valid third-party reassignment is preserved")
data.raw["item-subgroup"][row_name] = nil
groups.repair_removed_groups()
expect(not data.raw["item-subgroup"][row_name], "deliberately removed row stays removed")
groups.repair_removed_groups()
expect(data.raw["item-subgroup"]["stacks-intermediate-products"].group == "intermediate-products", "repair is idempotent")
print(string.format("stacked group tests passed: %d assertions", assertions))
