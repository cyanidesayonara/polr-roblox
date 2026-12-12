--!strict
-- A minimal test kit for Lune: named cases, plain asserts, a summary.

local T = {}

type Case = { name: string, fn: () -> () }

local cases: { Case } = {}

function T.test(name: string, fn: () -> ())
	table.insert(cases, { name = name, fn = fn })
end

local function fail(msg: string)
	error(msg, 3)
end

function T.eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		fail(`{what or "value"}: expected {tostring(expected)}, got {tostring(actual)}`)
	end
end

function T.near(actual: number, expected: number, tolerance: number, what: string?)
	if math.abs(actual - expected) > tolerance then
		fail(`{what or "value"}: expected {expected} within {tolerance}, got {actual}`)
	end
end

function T.ok(cond: boolean, what: string)
	if not cond then
		fail(what)
	end
end

-- Runs every registered case; returns the number that failed.
function T.run(): number
	local failed = 0
	for _, case in cases do
		local ok, err = pcall(case.fn)
		if ok then
			print(`  ok    {case.name}`)
		else
			failed += 1
			print(`  FAIL  {case.name}\n        {err}`)
		end
	end
	print(`{#cases - failed} passed, {failed} failed`)
	table.clear(cases)
	return failed
end

return T
