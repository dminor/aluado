parser = {}

local T = require "tokenizer"

parser.nodes = {
  Number="Number",
  Identifier="Identifier",
  UnaryOp="UnaryOp",
  BinaryOp="BinaryOp",
  Return="Return",
  Assignment="Assignment",
  Chunk="Chunk",
}

function parse_error(msg, tokens, idx)
  local token = tokens[idx]
  if token == T.tokens.ID then
    token = tokens[idx + 1]
  elseif token == T.tokens.NUM then
    token = tokens[idx + 1]
  end
  error(string.format(msg, token))
end

function identifier(idx, tokens)
  local result = {type=parser.nodes.Identifier}
  if tokens[idx] == T.tokens.ID then
    idx = idx + 1
    if idx > #tokens then
      error("unexpected end of input while parsing identifier")
    end
    result.lhs = tokens[idx]
    idx = idx + 1
  else
    parse_error("unexpected token: %s while parsing identifier", tokens, idx)
  end

  return idx, result
end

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
    parse_error("unexpected token: %s while parsing number", tokens, idx)
  end

  return idx, result
end

function value(idx, tokens)
  if tokens[idx] == T.tokens.ID then
    return identifier(idx, tokens)
  elseif tokens[idx] == T.tokens.NUM then
    return number(idx, tokens)
  else
    parse_error("unexpected token: %s while parsing value", tokens, idx)
  end
end

function unary(idx, tokens)
  if tokens[idx] == T.tokens.MINUS then
    local result = {type=parser.nodes.UnaryOp}
    result.op = "-"
    local lhs
    idx, lhs = unary(idx + 1, tokens)
    result.lhs = lhs
    return idx, result
  end
  return value(idx, tokens)
end

function binary(idx, tokens)
  local lhs
  idx, lhs = unary(idx, tokens)
  while tokens[idx] == T.tokens.PLUS or tokens[idx] == T.tokens.MINUS do
    local result = {type=parser.nodes.BinaryOp}
    result.lhs = lhs
    if tokens[idx] == T.tokens.PLUS then
      result.op = "+"
    else
      result.op = "-"
    end
    idx = idx + 1
    local rhs
    idx, rhs = unary(idx, tokens)
    result.rhs = rhs
    lhs = result
  end
  return idx, lhs
end

function expression(idx, tokens)
  return binary(idx, tokens)
end

function assignment(idx, tokens)
  local result = {type=parser.nodes.Assignment, local_scope=false}
  if tokens[idx] == T.tokens.LOCAL then
    result.local_scope = true
    idx = idx + 1
  end
  local lhs, rhs
  idx, lhs = identifier(idx, tokens)
  if tokens[idx] ~= T.tokens.EQUALS then
    parse_error("unexpected token: %s while parsing assignment, expected `=`", tokens, idx)
  end
  idx = idx + 1
  idx, rhs = expression(idx, tokens)
  result.lhs = lhs
  result.rhs = rhs
  return idx, result
end

function return_statement(idx, tokens)
  assert(tokens[idx] == T.tokens.RETURN)
  local result = {type=parser.nodes.Return}
  local lhs
  idx = idx + 1
  idx, lhs = expression(idx, tokens)
  result.lhs = lhs
  return idx, result
end

function statement(idx, tokens)
  if tokens[idx] == T.tokens.LOCAL then
    return assignment(idx, tokens)
  elseif tokens[idx] == T.tokens.RETURN then
    return return_statement(idx, tokens)
  elseif tokens[idx] == T.tokens.ID then
    local peek = tokens[idx + 2]
    if peek == T.tokens.EQUALS then
      return assignment(idx, tokens)
    end
  end
  parse_error("unexpected symbol near '%s' while parsing statement", tokens, idx)
end

function chunk(tokens)
  local result = {type=parser.nodes.Chunk}
  local idx = 1
  local body = {}
  local saw_return = false
  while idx < #tokens do
    if saw_return then
      parse_error("expected <eof> near '%s'", tokens, idx)
    end
    idx, stmt = statement(idx, tokens)
    if stmt.type == parser.nodes.Return then
      saw_return = true
    end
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
