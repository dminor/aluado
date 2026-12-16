require "compiler"
require "interpreter"
require "parser"
require "tokenizer"

function write_instrs(f, instrs)
  function should_indent(str)
    return not (string.sub(str, 1, 1) == "." or
                string.sub(str, #str, #str) == ":")
  end

  for _, line in ipairs(instrs) do
    if should_indent(line[1]) then
      f:write("  ")
    end
    f:write(line[1])
    f:write(" ")
    if line[2] then
      f:write(line[2])
    end
    if #line == 3 then
      f:write(", ")
      f:write(line[3])
    end
    f:write("\n")
  end
end

function repl()
  local env = {}
  local state = {env={env}}

  while true do
    io.write("> ")
    local src = io.read()
    if not src then
      break
    end
    local status, tokens = pcall(function () return tokenizer.tokenize(src) end)
    if not status then
      print(tokens)
    else
      local status, ast = pcall(function () return parser.parse(tokens) end)
      if not status then
        print(ast)
      else
        local status, result = pcall(function () return interpreter.eval(ast, state) end)
        if result then
          print(result)
        end
      end
    end
  end
end

local args = {...}
local dump_ast = false
local use_interpreter = false
for _, arg in ipairs(args) do
  if string.sub(arg, 1, 1) == "-" then
    if arg == "-d" then
      dump_ast = true
    elseif arg == "-i" then
      use_interpreter = true
    else
      error(string.format("unrecognized flag: %s", arg))
    end
  else
    local f = io.open(arg, "r")
    local src = f:read("*all")
    f:close()
    local tokens = tokenizer.tokenize(src)
    local ast = parser.parse(tokens)
    if dump_ast then
      parser.dump_ast(ast)
    end
    if use_interpreter then
      print(interpreter.eval(ast))
    else
      local s_file = arg .. ".S"
      local instrs = compiler.compile(ast)
      local f = io.open(s_file, "w")
      write_instrs(f, instrs)
      f:close()
      os.execute("gcc " .. s_file)
    end
    break
  end
end

if #args == 0 then
  repl()
end
