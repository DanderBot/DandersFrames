local NS = ...

-- ============================================================
-- AURA ROW LINE CAP vs ENLARGED (record-styled) ICONS
-- flowLineSlack is cut out of Frames/AuraContainer.lua and its cap is run through the
-- engine flow's wrap rule (AnchorUtil FlowLayout: wrap when the running line size plus the
-- next element exceeds the maximum line size). Says nothing about what the game draws.
-- ============================================================

local passed, failed = 0, 0
local function check(ok, name)
    if ok then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. name) end
end
local function norm(s) return (s:gsub("\r\n", "\n")) end
local function cut(src, from, to)
    local a = src:find(from, 1, true)
    local b = src:find(to, a or 1, true)
    assert(a and b, from)
    return src:sub(a, b - 1)
end

local src = norm(df_file_source("Frames/AuraContainer.lua"))
local body = cut(src, "local function flowLineSlack(", "local function applyContainerLayout(")
local flowLineSlack = assert(loadstring(body .. "\nreturn flowLineSlack", "flowLineSlack"))()

-- The live and preview callers must both hand over the per-line count, or the preview
-- (and the Aura Designer canvas measuring through it) flows differently from the frames.
do
    local _, n = src:gsub("flowLineSlack%([^)]-config[^)]-filter,%s*%(not G%.verticalPrimary and wrap >= 1%) and wrap or 1%)", "")
    check(n == 2, "both row caps pass the icons-per-row count (found " .. n .. ")")
end

local function capFor(sx, spX, wrap, scale, perLine)
    local records = { { style = { scale = scale } }, {} }
    return wrap * sx + (wrap - 1) * spX + flowLineSlack(sx, spX, records, perLine)
end

-- How many of `widths` the flow puts on the first line under `cap`.
local function firstLine(widths, spX, cap)
    local line, n = 0, 0
    for _, w in ipairs(widths) do
        local nextLine = line > 0 and line + w or w
        if line > 0 and nextLine > cap then break end
        line = nextLine + spX
        n = n + 1
    end
    return n
end

local function rep(w, k) local t = {} for i = 1, k do t[i] = w end return t end

print("-- the reported raid case: 19 px, 3 per row, 2 px gap, important x1.25")
do
    local sx, spX, wrap, s = 19, 2, 3, 1.25
    local cap = capFor(sx, spX, wrap, s, wrap)
    -- The flow measures the enlarged button, which lands on a whole pixel.
    check(firstLine(rep(math.ceil(sx * s), 6), spX, cap) == 3, "three enlarged icons share a line")
    check(firstLine(rep(sx * s, 6), spX, cap) == 3, "three enlarged icons share a line (unrounded)")
    check(firstLine(rep(sx + 0.5, 6), spX, cap) == 3, "plain icons still wrap at three")
    -- The old allowance, one overhang per line, is what wrapped this at two.
    local old = capFor(sx, spX, wrap, s, 1)
    check(firstLine(rep(math.ceil(sx * s), 6), spX, old) == 2, "one overhang per line wraps at two (the report)")
end

print("-- sweep: never more than asked; a full enlarged line fits whenever a single cap can say so")
do
    for _, sx in ipairs({ 14, 16, 19, 22, 24, 30 }) do
        for _, spX in ipairs({ 0, 1, 2, 4 }) do
            for _, wrap in ipairs({ 2, 3, 4, 5, 6 }) do
                for _, s in ipairs({ 1.1, 1.25, 1.5 }) do
                    local tag = ("sx=%d sp=%d wrap=%d s=%.2f"):format(sx, spX, wrap, s)
                    local cap = capFor(sx, spX, wrap, s, wrap)
                    local plain = sx + 0.5
                    local big = math.ceil(sx * s)
                    check(firstLine(rep(plain, wrap + 2), spX, cap) == wrap, tag .. ": plain line holds exactly wrap")
                    -- Mixed lines: enlarged first (they sort first), then plain.
                    for k = 1, wrap do
                        local widths = rep(big, k)
                        for i = 1, wrap + 2 do widths[#widths + 1] = plain end
                        check(firstLine(widths, spX, cap) <= wrap, tag .. ": mixed line never exceeds wrap (k=" .. k .. ")")
                    end
                    -- Feasible when the per-line overhang plus rounding stays under the clamp.
                    local need = wrap * (big - sx) + wrap * 0.5
                    if need < sx + spX - 0.5 then
                        check(firstLine(rep(big, wrap + 2), spX, cap) == wrap, tag .. ": full enlarged line holds wrap")
                    end
                end
            end
        end
    end
end

print(passed .. " passed, " .. failed .. " failed")
assert(failed == 0, "test_flow_styled_line_cap")
