interpreter = {}

local P = require "parser"
local T = require "tokenizer"

function interpreter.eval(ast)
  if ast.type == P.nodes.Chunk then
    local result
    for _, statement in ipairs(ast.body) do
      result = interpreter.eval(statement)
    end
    return result
  elseif ast.type == P.nodes.Prim then
    if ast.op == "+" then
      return interpreter.eval(ast.lhs) + interpreter.eval(ast.rhs)
    else
      assert(ast.op == "-")
      if ast.rhs == nil then
        return -interpreter.eval(ast.lhs)
      else
        return interpreter.eval(ast.lhs) - interpreter.eval(ast.rhs)
      end
    end
  else
    assert(ast.type == P.nodes.Number)
    return ast.lhs
  end
end

return interpreter
