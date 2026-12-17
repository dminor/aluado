interpreter = {}

local P = require "parser"
local T = require "tokenizer"

function interpreter.eval(ast, state)
  if state == nil then
    local env = {}
    state = {env={env}}
  end
  if ast.type == P.nodes.Chunk then
    local env = {}
    table.insert(state.env, env)
    local result
    for _, statement in ipairs(ast.body) do
      result = interpreter.eval(statement, state)
    end
    table.remove(state.env)
    return result
  elseif ast.type == P.nodes.Return then
    return interpreter.eval(ast.lhs, state)
  elseif ast.type == P.nodes.Assignment then
    assert(ast.lhs.type == P.nodes.Identifier)
    local id = ast.lhs.lhs
    if ast.local_scope then
      state.env[#state.env][id] = interpreter.eval(ast.rhs, state)
    else
      local depth = #state.env
      while depth > 0 do
        local value = state.env[depth][id]
        if value then
          state.env[depth][id] = interpreter.eval(ast.rhs, state)
        end
        depth = depth - 1
      end
      if depth == 0 then
        state.env[1][id] = interpreter.eval(ast.rhs, state)
      end
    end
  elseif ast.type == P.nodes.BinaryOp then
    if ast.op == "+" then
      return interpreter.eval(ast.lhs, state) + interpreter.eval(ast.rhs, state)
    else
      assert(ast.op == "-")
      return interpreter.eval(ast.lhs, state) - interpreter.eval(ast.rhs, state)
    end
  elseif ast.type == P.nodes.UnaryOp then
    assert(ast.op == "-")
    return -interpreter.eval(ast.lhs, state)
  elseif ast.type == P.nodes.Identifier then
    local depth = #state.env
    while depth > 0 do
      local value = state.env[depth][ast.lhs]
      if value then
        return value
      end
      depth = depth - 1
    end
    -- Until we support `nil`, we error here
    error(string.format("error: undefined variable: `%s`", ast.lhs))
  else
    assert(ast.type == P.nodes.Number)
    return ast.lhs
  end
end

return interpreter
