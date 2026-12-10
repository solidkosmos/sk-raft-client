-- Pandoc filter for the SK-RAFT manual PDF.
-- scripts/build_manual.py runs it on each Markdown page of docs, which
-- becomes one chapter. The filter:
--   * prefixes every header id with the page name, so ids stay unique;
--   * turns links between manual pages into links inside the PDF;
--   * turns links to other files of the repository into GitHub links;
--   * underlines the text of each link with \SKLink (sk-manual.sty);
--   * maps SVG images to the PDF versions in figures/.
-- Metadata (set by scripts/build_manual.py): page, pages (name=path list), shift, repo_url,
-- figures, basedir (folder of the page in the repository) and client (its path).

local page, pages, repo_url, figures, basedir, client = "", {}, "", "", "", ""
local shift = 0
local root = ""

local function meta_str(v)
  if v == nil then return "" end
  return pandoc.utils.stringify(v)
end

function Meta(m)
  page = meta_str(m.page)
  for item in string.gmatch(meta_str(m.pages), "[^,]+") do
    local n, p = item:match("^(.-)=(.*)$")
    pages[p] = n
  end
  repo_url = meta_str(m.repo_url)
  figures = meta_str(m.figures)
  basedir = meta_str(m.basedir)
  client = meta_str(m.client)
  shift = tonumber(meta_str(m.shift)) or 0
  root = meta_str(m.root)
end

local function slug(s)
  return (s:gsub("[^%w%-]", "-"))
end

local function join(dir, rel)
  -- Resolve rel against dir ("docs"), both with forward slashes.
  local parts = {}
  for p in string.gmatch(dir, "[^/]+") do table.insert(parts, p) end
  for p in string.gmatch(rel, "[^/]+") do
    if p == ".." then table.remove(parts)
    elseif p ~= "." then table.insert(parts, p) end
  end
  return table.concat(parts, "/")
end

function Header(h)
  -- A page that is a section of the chapter before it (shift 1): its
  -- headings go one level down.
  local top = h.level == 1
  h.level = h.level + shift
  if top then
    h.identifier = slug(page)
    if shift > 0 then
      return {pandoc.RawBlock("latex", "\\Needspace{8\\baselineskip}"), h}
    end
  else
    h.identifier = slug(page) .. "--" .. h.identifier
    -- Keep a section heading on the page of the text or table under it.
    return {pandoc.RawBlock("latex", "\\Needspace{8\\baselineskip}"), h}
  end
  return h
end

local function internal(path)
  -- The page name of a repository path, if the page is in the manual.
  return pages[path]
end

local function resolve(t)
  -- The target of a link in the PDF.
  if t:match("^%a[%w+.-]*:") then return t end            -- http:, https:, mailto:
  if t:match("^#") then return "#" .. slug(page) .. "--" .. t:sub(2) end
  local file, anchor = t:match("^([^#]*)#?(.*)$")
  local path = join(basedir, file)
  local n = internal(path)
  if n then
    return "#" .. slug(n) .. (anchor ~= "" and ("--" .. anchor) or "")
  end
  return repo_url .. "/" .. path .. (anchor ~= "" and ("#" .. anchor) or "")
end

local function tex_escape(s)
  return (s:gsub("[\\{}%%$#&_~^]", function(ch)
    if ch == "\\" then return "\\textbackslash{}" end
    if ch == "~" then return "\\textasciitilde{}" end
    if ch == "^" then return "\\textasciicircum{}" end
    return "\\" .. ch
  end))
end

local function link_code(s)
  -- The code text of a link, in the font of inline code. The underline of
  -- \SKLink breaks a line only at a space, so each part of a path, up to a
  -- slash or an underscore, gets its own underline and a break point.
  local parts = {}
  for part in s:gmatch("[^/_]*[/_]?") do
    if part ~= "" then
      table.insert(parts,
        "\\SKLink{{\\ttfamily\\footnotesize " .. tex_escape(part) .. "}}")
    end
  end
  return pandoc.RawInline("latex", table.concat(parts, "\\allowbreak{}"))
end

function Link(l)
  -- A link whose text is its address stays a \url, which can break at a
  -- slash; the other links get the underline of \SKLink.
  local bare = pandoc.utils.stringify(l.content) == l.target
  l.target = resolve(l.target)
  if bare then return l end
  local c, run = {}, {}
  local function flush()
    if #run == 0 then return end
    table.insert(c, pandoc.RawInline("latex", "\\SKLink{"))
    for _, i in ipairs(run) do table.insert(c, i) end
    table.insert(c, pandoc.RawInline("latex", "}"))
    run = {}
  end
  for _, i in ipairs(l.content) do
    if i.t == "Code" then
      flush()
      table.insert(c, link_code(i.text))
    else
      table.insert(run, i)
    end
  end
  flush()
  l.content = c
  return l
end

function Image(img)
  local base = img.src:match("([^/]+)%.svg$")
  if base then
    img.src = figures .. "/" .. base .. ".pdf"
  elseif not img.src:match("^%a+:") then
    img.src = client .. "/" .. join(basedir, img.src)
  end
  return img
end

-- A paragraph that is only a PNG or JPEG screenshot gets a page of its own:
-- landscape when the image is wider than high, so that it is large and clear.

local function png_size(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local head = f:read(24)
  f:close()
  if not head or #head < 24 or head:sub(2, 4) ~= "PNG" then return nil end
  local function be32(i)
    local a, b, c, d = head:byte(i, i + 3)
    return ((a * 256 + b) * 256 + c) * 256 + d
  end
  return be32(17), be32(21)
end

local function latex_text(s)
  return (s:gsub("[\\{}%%$#&_~^]", function(c)
    if c == "\\" then return "\\textbackslash{}" end
    if c == "~" then return "\\textasciitilde{}" end
    if c == "^" then return "\\textasciicircum{}" end
    return "\\" .. c
  end))
end

function Para(p)
  if #p.content ~= 1 or p.content[1].t ~= "Image" then return nil end
  local img = p.content[1]
  if not img.src:match("%.png$") or img.src:match("^%a+:") then return nil end
  local rel = join(basedir, img.src)
  local w, h = png_size(root .. "/" .. rel)
  if not w then return nil end
  local cmd = (w > 1.1 * h) and "SKShotLandscape" or "SKShotPortrait"
  local caption = latex_text(pandoc.utils.stringify(img.caption or img))
  return pandoc.RawBlock("latex",
    "\\" .. cmd .. "{" .. client .. "/" .. rel .. "}{" .. caption .. "}")
end

-- A table that holds only screenshots (rows of images, each followed by a
-- row of captions) becomes a figure with the images two by two.

-- The rows of a table as lists of cells, each cell a list of blocks: the
-- table API of pandoc 2.9 (tbl.rows) and of pandoc 2.10 and later
-- (tbl.bodies).
local function table_rows(tbl)
  local rows = {}
  if tbl.rows then
    for _, r in ipairs(tbl.rows) do table.insert(rows, r) end
    return rows
  end
  for _, body in ipairs(tbl.bodies or {}) do
    for _, r in ipairs(body.body or {}) do
      local cells = {}
      for _, c in ipairs(r.cells or r[2] or {}) do
        table.insert(cells, c.contents or c[5] or {})
      end
      table.insert(rows, cells)
    end
  end
  return rows
end

-- The first image in a list of blocks, without pandoc.walk_block (removed
-- in pandoc 3).
local function cell_image(blocks)
  for _, b in ipairs(blocks) do
    if b.t == "Plain" or b.t == "Para" then
      for _, i in ipairs(b.content) do
        if i.t == "Image" then return i end
      end
    end
  end
  return nil
end

function Table(tbl)
  local rows = table_rows(tbl)
  if #rows < 2 or #rows % 2 ~= 0 then return nil end
  for r = 1, #rows, 2 do
    for _, cell in ipairs(rows[r]) do
      if not cell_image(cell) then return nil end
    end
  end
  local out = {"\\begin{figure}[htbp]\\centering"}
  for r = 1, #rows, 2 do
    local n = #rows[r]
    for c, cell in ipairs(rows[r]) do
      local img = cell_image(cell)
      local caption = pandoc.utils.stringify(pandoc.Div(rows[r + 1][c] or {}))
      table.insert(out, string.format(
        "\\begin{minipage}[t]{%.3f\\textwidth}\\centering" ..
        "\\includegraphics[width=\\linewidth]{%s}\\\\[2pt]" ..
        "{\\small %s}\\end{minipage}%s",
        0.96 / n, img.src, caption, c < n and "\\hfill" or ""))
    end
    table.insert(out, r + 1 < #rows and "\\par\\bigskip" or "")
  end
  table.insert(out, "\\end{figure}")
  return pandoc.RawBlock("latex", table.concat(out, "\n"))
end

return {{Meta = Meta}, {Para = Para}, {Header = Header, Link = Link, Image = Image}, {Table = Table}}
