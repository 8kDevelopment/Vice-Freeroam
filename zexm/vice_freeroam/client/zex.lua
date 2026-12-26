-- What Vice Freeroam draws for ZEX and for every script made for ZEX, in the same look:
-- the notifications (Config.Resources.Notify = 'vice_freeroam' in zexframework) and the questions (an amount, a choice).

exports('Notify', function(n)
  if type(n) ~= 'table' or not VF.IsPageReady() then return false end   -- false: ZEX writes the text in F8
  local text, title = tostring(n.text or ''), n.title and tostring(n.title) or nil
  if n.codes then
    text = text:gsub('~[%w_]+~', ''):gsub('%^%d', '')
    title = title and title:gsub('~[%w_]+~', ''):gsub('%^%d', '') or nil
  end
  VF.Page('notify', { text = text, title = title, amount = n.amount, kind = n.kind, seconds = tonumber(n.seconds) or 5 })
  return true
end)

local reply

local function hide()
  reply = nil
  VF.Page('question', false)
  SetNuiFocus(false, false)
end

local function show(question, answer)   -- question.list: a choice. Without it: an amount
  reply = answer
  VF.Page('question', question)
  SetNuiFocus(true, true)
end

RegisterNUICallback('answer', function(d, cb)
  cb({})
  local answer = reply
  if not answer then return end
  hide()
  answer(d.value, d.reason)   -- no value: the player gave up
end)

CreateThread(function()
  while not VF.IsPageReady() do Wait(100) end
  ZEX.SetMenu({ amount = show, choice = show, close = hide })
end)
