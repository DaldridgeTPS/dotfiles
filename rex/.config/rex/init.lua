rex.bind("ctrl+1", "client.tab.goto", { index = 1 })
rex.bind("ctrl+2", "client.tab.goto", { index = 2 })
rex.bind("ctrl+3", "client.tab.goto", { index = 3 })
rex.bind("ctrl+4", "client.tab.goto", { index = 4 })
rex.bind("ctrl+5", "client.tab.goto", { index = 5 })
rex.bind("ctrl+6", "client.tab.goto", { index = 6 })
rex.bind("ctrl+7", "client.tab.goto", { index = 7 })
rex.bind("ctrl+8", "client.tab.goto", { index = 8 })
rex.bind("ctrl+9", "client.tab.goto", { index = 9 })

local function pick_directory()
  local items = {}
  local home = os.getenv("HOME")
  local history = rex.exec({ "zoxide", "query", "--list" })
    or rex.exec({ "/opt/homebrew/bin/zoxide", "query", "--list" })
  if history and history.ok then
    for path in history.stdout:gmatch("[^\n]+") do
      local display = path
      if home and (path == home or path:sub(1, #home + 1) == home .. "/") then
        display = "~" .. path:sub(#home + 1)
      end
      local parent, name = display:match("^(.*)/([^/]+)/?$")
      items[#items + 1] = {
        id = path,
        title = name or display,
        subtitle = parent == "" and "/" or parent,
        icon = "folder",
      }
      if #items == 1999 then break end
    end
  end

  items[#items + 1] = { id = "other", title = "Enter a directory…", icon = "folder" }
  local path = rex.ui.pick({ title = "New space", placeholder = "Search directories", items = items })
  if path == "other" then
    path = rex.ui.input({ title = "Open space in directory", value = os.getenv("HOME") .. "/" })
  end
  if not path or path == "" then return end
  if path == "~" or path:sub(1, 2) == "~/" then
    path = os.getenv("HOME") .. path:sub(2)
  end
  if path:sub(1, 1) ~= "/" or not assert(rex.exec({ "/bin/test", "-d", path })).ok then
    error("Choose an existing directory using its full path: " .. path, 0)
  end
  return path
end

rex.action({
  name = "new_project_space",
  title = "New Project Space…",
  run = function()
    local directory = pick_directory()
    if not directory then return end

    local function shell()
      return rex.layout.block({ flavor = "com.superlogical.terminal.shell", options = { cwd = directory } })
    end

    local dev = rex.layout.horizontal(0.5, shell(), rex.layout.vertical(0.5, shell(), shell()))
    local space = assert(rex.call("session.create", {
      label = directory:match("([^/]+)/?$") or "/",
      initial_windows = {
        { window_label = "1) lg", layout = shell() },
        { window_label = "2) nvim", layout = shell() },
        { window_label = "3) codex", layout = shell() },
        { window_label = "4) dev", layout = dev },
      },
    }))
    rex.client.queue("session.select", {
      session_id = space.session_id,
      window_id = space.initial_windows[1].window_id,
    })
  end,
})

rex.bind("cmd+n", "new_project_space")
