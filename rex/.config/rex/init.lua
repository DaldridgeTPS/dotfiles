rex.action({
  name = "select_space_tab",
  title = "Go to Tab in Current Space",
  args = { index = "integer" },
  run = function(ctx, args)
    if not ctx.session_id then return end
    local space = assert(rex.call("session.view", { session_id = ctx.session_id }))
    local tab = space.windows[args.index]
    if tab then
      rex.client.queue("session.select", { session_id = ctx.session_id, window_id = tab.window_id })
    end
  end,
})

rex.action({
  name = "select_space_by_number",
  title = "Go to Space by Number",
  args = { index = "integer" },
  run = function(_, args)
    local result = assert(rex.call("session.list"))
    local space = result.sessions[args.index]
    if space then
      rex.client.queue("session.select", { session_id = space.session_id })
    end
  end,
})

for index = 1, 9 do
  rex.bind("cmd+[Digit" .. index .. "]", "select_space_by_number", { index = index })
  rex.bind("ctrl+" .. index, "select_space_tab", { index = index })
end

local function pick_directory()
  local items = { { id = "browse", title = "Browse in Finder…", icon = "folder" } }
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
  if path == "browse" then
    local choice = assert(rex.exec({ "/usr/bin/osascript", "-l", "JavaScript", "-e", [[
      ObjC.import("AppKit")
      function run() {
        const app = $.NSApplication.sharedApplication
        app.setActivationPolicy($.NSApplicationActivationPolicyAccessory)
        const panel = $.NSOpenPanel.openPanel
        panel.title = "Choose a folder for the new Rex space"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        app.activateIgnoringOtherApps(true)
        return panel.runModal === $.NSModalResponseOK ? ObjC.unwrap(panel.URL.path) : ""
      }
    ]] }, { timeout = 30 }))
    if not choice.ok then error(choice.stderr, 0) end
    path = choice.stdout:gsub("\n$", "")
  elseif path == "other" then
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
