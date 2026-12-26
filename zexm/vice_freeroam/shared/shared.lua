VF = { Ready = false }
-- ZexM was called SixM until December 2026, and its scripts still use the old name of the table.
Z = ZexM or SixM or {}

VF.Models = {}
for _, v in ipairs(Vehicles) do VF.Models[v.model] = v end

function VF.XpFor(level)
  local l = Config.Levels
  return l.base + l.linear * level + l.quadratic * level * level
end

function VF.Distance(a, b)
  local x, y, z = a.x - b.x, a.y - b.y, a.z - b.z
  return math.sqrt(x * x + y * y + z * z)
end

-- With zexframework, arrival and death are its job.
function VF.OwnsSpawn()
  if Config.Spawn ~= 'auto' then return Config.Spawn == true end
  return GetResourceState('zexframework') ~= 'started'
end
