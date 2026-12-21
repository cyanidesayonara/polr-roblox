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

-- Runs every registered case, or every shards-th from shard on; returns the
-- number that failed.
function T.run(shard: number?, shards: number?): number
	local failed = 0
	local ran = 0
	for i, case in cases do
		if i % (shards or 1) ~= (shard or 1) % (shards or 1) then
			continue
		end
		ran += 1
		local ok, err = pcall(case.fn)
		if ok then
			print(`  ok    {case.name}`)
		else
			failed += 1
			print(`  FAIL  {case.name}\n        {err}`)
		end
	end
	print(`{ran - failed} passed, {failed} failed`)
	table.clear(cases)
	return failed
end

return T
