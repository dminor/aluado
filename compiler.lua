compiler = {}
local P = require "parser"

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
  elseif ast.type == P.nodes.Return then
    compiler.uniquify(ast.lhs, state)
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
  elseif ast.type == P.nodes.BinaryOp then
    compiler.uniquify(ast.lhs, state)
    compiler.uniquify(ast.rhs, state)
  elseif ast.type == P.nodes.UnaryOp then
    compiler.uniquify(ast.lhs, state)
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
  -- intermediate results so that arguments to operations are
  -- always values.
  function is_complex(node)
    return node.type ~= P.nodes.Identifier and
           node.type ~= P.nodes.Number
  end

  if state == nil then
    state = {next_id=1}
  end
  if ast.type == P.nodes.Chunk then
    for _, statement in ipairs(ast.body) do
      compiler.remove_complex_operands(statement, state)
    end
  elseif ast.type == P.nodes.Return then
    compiler.remove_complex_operands(ast.lhs, state)
  elseif ast.type == P.nodes.Assignment then
    compiler.remove_complex_operands(ast.rhs, state)
  elseif ast.type == P.nodes.BinaryOp then
    if is_complex(ast.lhs) then
      local result = {type=P.nodes.Chunk, body={}}
      local tmp_id = string.format("*tmp-%05d", state.next_id)
      state.next_id = state.next_id + 1
      table.insert(result.body, {
        type=P.nodes.Assignment,
        local_scope=true,
        lhs={type=P.nodes.Identifier, lhs=tmp_id},
        rhs=ast.lhs})
      compiler.remove_complex_operands(ast.lhs, state)
      if is_complex(ast.rhs) then
        local tmp_id2 = string.format("*tmp-%05d", state.next_id)
        state.next_id = state.next_id + 1
        table.insert(result.body, {
          type=P.nodes.Assignment,
          local_scope=true,
          lhs={type=P.nodes.Identifier, lhs=tmp_id2},
          rhs=ast.rhs})
        compiler.remove_complex_operands(ast.rhs, state)
        table.insert(result.body, {
          type=P.nodes.BinaryOp,
          op=ast.op,
          lhs = {type=P.nodes.Identifier, lhs=tmp_id},
          rhs = {type=P.nodes.Identifier, lhs=tmp_id2}})
      else
        table.insert(result.body, {
          type=P.nodes.BinaryOp,
          op=ast.op,
          lhs = {type=P.nodes.Identifier, lhs=tmp_id},
          rhs = ast.rhs})
      end
      ast.type = result.type
      ast.body = result.body
      ast.op = nil
      ast.lhs = nil
      ast.rhs = nil
    elseif is_complex(ast.rhs) then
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
        type=P.nodes.BinaryOp,
        op=ast.op,
        lhs = ast.lhs,
        rhs = {type=P.nodes.Identifier, lhs=tmp_id}})
      ast.type = result.type
      ast.body = result.body
      ast.op = nil
      ast.lhs = nil
      ast.rhs = nil
    end
  elseif ast.type == P.nodes.UnaryOp then
    if is_complex(ast.lhs) then
      local result = {type=P.nodes.Chunk, body={}}
      local tmp_id = string.format("*tmp-%05d", state.next_id)
      state.next_id = state.next_id + 1
      table.insert(result.body, {
        type=P.nodes.Assignment,
        lhs={type=P.nodes.Identifier, lhs=tmp_id},
        rhs=ast.lhs})
      compiler.remove_complex_operands(ast.lhs, state)
      table.insert(result.body, {
        type=P.nodes.UnaryOp,
        op=ast.op,
        lhs = {type=P.nodes.Identifier, lhs=tmp_id},
        rhs = ast.rhs})
      ast.type = result.type
      ast.body = result.body
      ast.op = nil
      ast.lhs = nil
      ast.rhs = nil
    end
 end
end

function compiler.explicate_control(ast, result)
  if ast.type == P.nodes.Chunk then
    for _, statement in ipairs(ast.body) do
      compiler.explicate_control(statement, result)
    end
  elseif ast.type == P.nodes.Return then
    if ast.lhs.type == P.nodes.Chunk then
      local last = table.remove(ast.lhs.body)
      compiler.explicate_control(ast.lhs, result)
      ast.lhs = last
    end
    table.insert(result.body, ast)
  elseif ast.type == P.nodes.Assignment then
    if ast.rhs.type == P.nodes.Chunk then
      local last = table.remove(ast.rhs.body)
      compiler.explicate_control(ast.rhs, result)
      ast.rhs = last
    end
    table.insert(result.body, ast)
  elseif ast.type == P.nodes.BinaryOp then
    table.insert(result.body, ast)
  elseif ast.type == P.nodes.UnaryOp then
    table.insert(result.body, ast)
  end
end

function compiler.select_instructions(ast, result, is_tail, target)
  function extract_arg(v)
    if v.type == P.nodes.Identifier then
      return v.lhs
    else
      return string.format("$%d", v.lhs)
    end
  end

  if ast.type == P.nodes.Chunk then
    for i, statement in ipairs(ast.body) do
      compiler.select_instructions(statement, result, i == #ast.body)
    end
  elseif ast.type == P.nodes.Return then
    assert(is_tail)
    compiler.select_instructions(ast.lhs, result, is_tail, "%rax")
  elseif ast.type == P.nodes.Assignment then
    assert(ast.lhs.type == P.nodes.Identifier)
    compiler.select_instructions(ast.rhs, result, is_tail, ast.lhs.lhs)
  elseif ast.type == P.nodes.BinaryOp then
    local lhs = extract_arg(ast.lhs)
    local rhs = extract_arg(ast.rhs)
    if target == lhs then
      if ast.op == "+" then
        table.insert(result, {"addq", rhs, target})
      else
        table.insert(result, {"subq", rhs, target})
      end
    elseif target == rhs then
      if ast.op == "+" then
        table.insert(result, {"addq", lhs, target})
      else
        table.insert(result, {"negq", target})
        table.insert(result, {"addq", lhs, target})
      end
    else
      table.insert(result, {"movq", lhs, target})
      if ast.op == "+" then
        table.insert(result, {"addq", rhs, target})
      else
        table.insert(result, {"subq", rhs, target})
      end
    end
    if is_tail then
      table.insert(result, {"jmp", "done"})
    end
  elseif ast.type == P.nodes.UnaryOp then
    local lhs = extract_arg(ast.lhs)
    if target == lhs then
      table.insert(result, {"negq", target})
    else
      table.insert(result, {"movq", extract_arg(ast.lhs), target})
      table.insert(result, {"negq", target})
    end
    if is_tail then
      table.insert(result, {"jmp", "done"})
    end
  elseif ast.type == P.nodes.Identifier or ast.type == P.nodes.Number then
    table.insert(result, {"movq", extract_arg(ast), target})
  end
end

function compiler.liveness(instrs)
  function is_var(str)
    return string.sub(str, 1, 1) ~= "$"
  end

  function update_liveness(current, reads, writes)
    local result = {}
    for k, _ in pairs(current) do
      if writes[k] == nil then
        result[k] = true
      end
    end
    for k, _ in pairs(reads) do
      result[k] = true
    end
    return result
  end

  local result = {}
  local current = {}
  for i=#instrs, 1, -1 do
    local reads = {}
    local writes = {}
    local line = instrs[i]
    local instr = line[1]
    local first = line[2]
    local second = line[3]
    if instr == "jmp" then
      -- for now, we only jump to the conclusion, which uses these two registers
      reads["%rax"] = true
      reads["%rsp"] = true
    elseif instr == "negq" then
      assert(is_var(first))
      reads[first] = true
      writes[first] = true
    elseif instr == "movq" then
      assert(is_var(second))
      if is_var(first) then
        reads[first] = true
      end
      writes[second] = true
    else
      assert(is_var(second))
      if is_var(first) then
        reads[first] = true
      end
      reads[second] = true
      writes[second] = true
    end
    current = update_liveness(current, reads, writes)
    table.insert(result, 1, current)
  end
  return result
end

function compiler.live_intervals(liveness)
  local intervals = {}
  local lookup = {}
  for i, live_vars in ipairs(liveness) do
    for var in pairs(live_vars) do
      if lookup[var] == nil then
        table.insert(intervals, {i, i, var})
        lookup[var] = #intervals
      else
        intervals[lookup[var]][2] = i
      end
    end
  end
  return intervals
end

-- Linear scan register allocator, based on Poletto and Sarkar (1999)
-- https://dl.acm.org/doi/10.1145/330249.330250
function compiler.allocate_registers(intervals)
  -- Caller saved registers.
  local registers = {
    "%rcx", "%rdx", "%rsi", "%rdi", "%r8", "%r9", "%r10", "%r11",
  }
  local frame_size = 0

  local active = {}
  for i, interval in ipairs(intervals) do
    if string.sub(interval[3], 1, 1) == "%" then
      -- already assigned to a register
      interval[4] = interval[3]
    else
      -- expire old intervals
      for j=#active, 1, -1 do
        if intervals[active[j]][2] < interval[1] then
          table.insert(registers, intervals[active[j]][4])
          table.remove(active, j)
        end
      end

      -- all registers in use, spill an interval to the stack
      if #registers == 0 then
        -- find maximum endpoint in active
        local spill = 1
        for j=1, #active, 1 do
          if intervals[active[j]][2] > intervals[active[spill]][2] then
            spill = j
          end
        end

        -- new location on stack
        frame_size = frame_size + 8
        local location = string.format("-%d(%%rbp)", frame_size)

        if intervals[active[spill]][2] > interval[2] then
          -- steal register from spill
          interval[4] = intervals[active[spill]][4]
          intervals[active[spill]][4] = location
          active[spill] = i
        else
          interval[4] = location
        end
      else
        table.insert(active, i)
        local register = table.remove(registers)
        interval[4] = register
      end
    end
  end
  return frame_size
end

function compiler.assign_homes(instrs, intervals)
  function is_var(str)
    local first = string.sub(str, 1, 1)
    return first ~= "%" and first ~= "$"
  end

  local vars = {}
  for _, interval in ipairs(intervals) do
    vars[interval[3]] = interval[4]
  end

  for _, instr in ipairs(instrs) do
    if instr[1] ~= "jmp" then
      for i = 2,3 do
        local maybe_var = instr[i]
        if maybe_var and is_var(maybe_var) then
          local new_var = vars[maybe_var]
          assert(new_var)
          instr[i] = new_var
        end
      end
    end
  end
end

function compiler.patch_instructions(instrs)
  function is_stack_var(str)
    return string.find(str, "(%rbp)") ~= nil
  end

  for i=#instrs, 1, -1 do
    local instr = instrs[i]
    local op = instr[1]
    local first = instr[2]
    local second = instr[3]
    if first and second then
      if op == "movq" and first == second then
        table.remove(instrs, i)
      elseif is_stack_var(first) and is_stack_var(second) then
        table.insert(instrs, i, {"movq", first, "%rax"})
        instrs[i + 1][2] = "%rax"
      end
    end
  end
end

function compiler.add_prelude_and_conclusion(instrs, frame_size)
  table.insert(instrs, 1, {".section", ".note.GNU-stack, \"\", @progbits"})
  table.insert(instrs, 2, {".text"})
  table.insert(instrs, 3, {".globl", "main"})
  table.insert(instrs, 4, {"main:"})
  table.insert(instrs, 5, {"pushq", "%rbp"})
  table.insert(instrs, 6, {"movq", "%rsp", "%rbp"})

  -- x86 stack frames must by 16-byte aligned
  if frame_size % 16 ~= 0 then
    frame_size = frame_size + 8
  end
  local frame_size_arg = string.format("$%d", frame_size)
  table.insert(instrs, 7, {"subq", frame_size_arg, "%rsp"})

  table.insert(instrs, {"done:"})
  table.insert(instrs, {"addq", frame_size_arg, "%rsp"})
  table.insert(instrs, {"popq", "%rbp"})
  table.insert(instrs, {"retq"})
end

function compiler.compile(ast)
  compiler.uniquify(ast)
  compiler.remove_complex_operands(ast)
  local explicated = {type=P.nodes.Chunk, body={}}
  compiler.explicate_control(ast, explicated)
  local instrs = {type=P.nodes.Chunk, body={}}
  compiler.select_instructions(explicated, instrs)
  local liveness = compiler.liveness(instrs)
  local intervals = compiler.live_intervals(liveness)
  local frame_size = compiler.allocate_registers(intervals)
  compiler.assign_homes(instrs, intervals)
  compiler.patch_instructions(instrs)
  compiler.add_prelude_and_conclusion(instrs, frame_size)
  return instrs
end

return compiler
