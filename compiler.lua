compiler = {}

function compiler.uniquify(ast, state)
  -- This pass renames shadowed variables so every variable
  -- has a unique name.
  if state == nil then
    local env = {}
    state = {env={env}, next_id=1}
  end
  if ast.type == P.nodes.Chunk then
    local env = {}
    table.insert(state.env, env)
    for _, statement in ipairs(ast.body) do
      compiler.uniquify(statement, state)
    end
    table.remove(state.env)
  elseif ast.type == P.nodes.Assignment then
    compiler.uniquify(ast.rhs, state)
    assert(ast.lhs.type == P.nodes.Identifier)
    local id = ast.lhs.lhs
    local depth = #state.env
    while depth > 0 do
      local shadowed_id = state.env[depth][id]
      if shadowed_id then
        if ast.local_scope then
          local new_id = string.format("*%s-%05d", id, state.next_id)
          state.next_id = state.next_id + 1
          state.env[depth][id] = new_id
          ast.lhs.lhs = new_id
        else
          ast.lhs.lhs = shadowed_id
        end
        break
      end
      depth = depth - 1
    end
    if depth == 0 then
      state.env[1][id] = id
    end
  elseif ast.type == P.nodes.Prim then
    compiler.uniquify(ast.lhs, state)
    if (ast.rhs) then
      compiler.uniquify(ast.rhs, state)
    end
  elseif ast.type == P.nodes.Identifier then
    local depth = #state.env
    while depth > 0 do
      local id = state.env[depth][ast.lhs]
      if id then
         ast.lhs = id
         return
      end
      depth = depth - 1
    end
    -- Until we support `nil`, we error here
    error(string.format("error: undefined variable: `%s`", ast.lhs))
  end
end

function compiler.remove_complex_operands(ast, state)
  -- This pass renames introduces temporary variables to hold
  -- intermediate results so that arguments to Prim are always
  -- Values.
  function is_complex(node)
    return node ~= nil and
           node.type ~= P.nodes.Identifier and
           node.type ~= P.nodes.Number
  end

  if state == nil then
    state = {next_id=1}
  end
  if ast.type == P.nodes.Chunk then
    for _, statement in ipairs(ast.body) do
      compiler.remove_complex_operands(statement, state)
    end
  elseif ast.type == P.nodes.Assignment then
    compiler.remove_complex_operands(ast.rhs, state)
  elseif ast.type == P.nodes.Prim then
    if is_complex(ast.lhs) then
      assert(ast.lhs.rhs == nil)
      local result = {type=P.nodes.Chunk, body={}}
      local tmp_id = string.format("*tmp-%05d", state.next_id)
      state.next_id = state.next_id + 1
      table.insert(result.body, {
        type=P.nodes.Assignment,
        lhs={type=P.nodes.Identifier, lhs=tmp_id},
        rhs=ast.lhs})
      compiler.remove_complex_operands(ast.lhs, state)
      table.insert(result.body, {
        type=P.nodes.Prim,
        op=ast.op,
        lhs = {type=P.nodes.Identifier, lhs=tmp_id},
        rhs = ast.rhs})
      ast.type = result.type
      ast.body = result.body
      ast.op = nil
      ast.lhs = nil
      ast.rhs = nil
    end
    if is_complex(ast.rhs) then
      assert(not is_complex(ast.lhs))
      local result = {type=P.nodes.Chunk, body={}}
      local tmp_id = string.format("*tmp-%05d", state.next_id)
      state.next_id = state.next_id + 1
      table.insert(result.body, {
        type=P.nodes.Assignment,
        local_scope=true,
        lhs={type=P.nodes.Identifier, lhs=tmp_id},
        rhs=ast.rhs})
      compiler.remove_complex_operands(ast.rhs, state)
      table.insert(result.body, {
        type=P.nodes.Prim,
        op=ast.op,
        lhs = ast.lhs,
        rhs = {type=P.nodes.Identifier, lhs=tmp_id}})
      ast.type = result.type
      ast.body = result.body
      ast.op = nil
      ast.lhs = nil
      ast.rhs = nil
    end
  end
end

compiler.passes = {
  compiler.uniquify,
  compiler.remove_complex_operands,
}

function compiler.compile(ast)

end

return compiler
