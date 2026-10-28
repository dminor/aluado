parser = {}

local T = require "tokenizer"

parser.nodes = {
  Number="Number",
  Prim="Primitive",
  Chunk="Chunk",
}

function number(idx, tokens)
  local result = {type=parser.nodes.Number}
  if tokens[idx] == T.tokens.NUM then
    idx = idx + 1
    if idx > #tokens then
      error("unexpected end of input while parsing number")
    end
    result.lhs = tokens[idx]
    idx = idx + 1
  else
    error(string.format("unexpected token: %s while parsing number", T.tokens[idx]))
  end

  return idx, result
end

function unary_minus(idx, tokens)
  local result = {type=parser.nodes.Prim}
  result.op = "-"
  local lhs
  local peek = tokens[idx + 1]
  if peek == T.tokens.MINUS then
    idx, lhs = unary_minus(idx + 1, tokens)
  elseif peek == T.tokens.NUM then
    idx, lhs = number(idx + 1, tokens)
  else
    error(string.format("unexpected token: %s while parsing unary minus", T.tokens[idx]))
  end
  result.lhs = lhs
  return idx, result
end

function primitive(idx, tokens)
  local result = {type=parser.nodes.Prim}
  local lhs
  if tokens[idx] == T.tokens.MINUS then
    idx, lhs = unary_minus(idx, tokens)
  elseif tokens[idx] == T.tokens.NUM then
    idx, lhs = number(idx, tokens)
  else
    error(string.format("unexpected token: %s while parsing primitive", T.tokens[idx]))
  end
  if tokens[idx] == T.tokens.PLUS or tokens[idx] == T.tokens.MINUS then
    result.lhs = lhs
    if tokens[idx] == T.tokens.PLUS then
      result.op = "+"
    else
      result.op = "-"
    end
    idx = idx + 1
    local rhs
    idx, rhs = expression(idx, tokens)
    result.rhs = rhs
    return idx, result
  else
    return idx, lhs
  end
end

function expression(idx, tokens)
  local result
  if tokens[idx] == T.tokens.NUM then
    local peek = tokens[idx + 2]
    if peek == T.tokens.PLUS or peek == T.tokens.MINUS then
      idx, result = primitive(idx, tokens)
    else
      idx, result = number(idx, tokens)
    end
  else
    idx, result = primitive(idx, tokens)
  end
  return idx, result
end

function statement(idx, tokens)
  return expression(idx, tokens)
end

function chunk(tokens)
  local result = {type=parser.nodes.Chunk}
  local idx = 1
  local body = {}
  while idx < #tokens do
    idx, stmt = statement(idx, tokens)
    table.insert(body, stmt)
  end
  result.body = body
  return result
end

function parser.parse(tokens)
  return chunk(tokens)
end

function parser.dump_ast(ast, indent)
  if indent == nil then
    indent = 0
  end
  if type(ast) == 'table' then
    for k,v in pairs(ast) do
      print(string.format("%s%s: {", string.rep(" ", indent), k))
      parser.dump_ast(v, indent + 2)
      print(string.format("%s}", string.rep(" ", indent)))
    end
  else
    print(string.format("%s%s", string.rep(" ", indent), ast))
  end
end

return parser
