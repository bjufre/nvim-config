local M = {}

local package_dependency_sections = { "dependencies", "devDependencies", "peerDependencies", "optionalDependencies" }

function M.nearest_file(bufnr, files)
  local filename = vim.api.nvim_buf_get_name(bufnr)
  if filename == "" then
    return nil
  end

  return vim.fs.find(files, {
    path = filename,
    type = "file",
    upward = true,
    limit = 1,
  })[1]
end

function M.has_file(bufnr, files)
  return M.nearest_file(bufnr, files) ~= nil
end

function M.package_json(bufnr)
  local path = M.nearest_file(bufnr, { "package.json" })
  if path == nil then
    return nil
  end

  local ok, lines = pcall(vim.fn.readfile, path)
  if not ok then
    return nil
  end

  local decoded_ok, decoded = pcall(vim.json.decode, table.concat(lines, "\n"))
  if not decoded_ok or type(decoded) ~= "table" then
    return nil
  end

  return decoded
end

function M.package_has_key(bufnr, key)
  local pkg = M.package_json(bufnr)
  if pkg == nil then
    return false
  end

  return pkg[key] ~= nil
end

function M.package_has_dependency(bufnr, dependency)
  local pkg = M.package_json(bufnr)
  if pkg == nil then
    return false
  end

  for _, section in ipairs(package_dependency_sections) do
    local dependencies = pkg[section]
    if type(dependencies) == "table" and dependencies[dependency] ~= nil then
      return true
    end
  end

  return false
end

return M
