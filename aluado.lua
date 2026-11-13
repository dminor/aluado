require "interpreter"
require "parser"
require "tokenizer"

local args = {...}

local dump_ast = false

local env = {}
state = {env={env}}

for _, v in ipairs(args) do
  if string.sub(v, 1, 1) == "-" then
    if v == "-d" then
      dump_ast = true
    else
      error(string.format("unrecognized flag: %s", v))
    end
  else
    local f = io.open(v, "r")
    local src = f:read("*all")
    f:close()
    local tokens = tokenizer.tokenize(src)
    local ast = parser.parse(tokens)
    if dump_ast then
      parser.dumpAst(ast)
    end
    print(interpreter.eval(ast, state))
  end
end

while true do
  io.write("> ")
  local src = io.read()
  if not src then
    break
  end
  local tokens = tokenizer.tokenize(src)
  local ast = parser.parse(tokens)
  if dump_ast then
    parser.dumpAst(ast)
  end
  local result = interpreter.eval(ast, state)
  if result then
    print(result)
  end
end
