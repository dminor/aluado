P = require "parser"
T = require "tokenizer"
I = require "interpreter"
C = require "compiler"

function assertEq(a, b)
  assert(type(a) == type(b), string.format("type mismatch, expected: %s, received: %s", type(b), type(a)));

  if type(b) == 'table' then
    for k,v in pairs(b) do
      assertEq(a[k], v)
    end
    for k,v in pairs(a) do
      assert(b[k] ~= nil, string.format("found extra key: %s", k))
    end
  else
    assert(a == b, string.format("expected: %s, received: %s", b, a))
  end
end

function assertEvalEq(str, pass)
  local ast = P.parse(T.tokenize(str))
  local a = I.eval(ast)
  pass(ast)
  local b = I.eval(ast)
  assert(a == b, string.format("expected: %s, received: %s", a, b))
end

function assertExplicateEvalEq(str)
  local ast = P.parse(T.tokenize(str))
  local a = I.eval(ast)
  compiler.uniquify(ast)
  compiler.remove_complex_operands(ast)
  local explicated = {type=P.nodes.Chunk, body={}}
  compiler.explicate_control(ast, explicated)
  local b = I.eval(explicated)
  assert(a == b, string.format("expected: %s, received: %s", a, b))
end

function assertSelectInstructionsEq(str, expected)
  local ast = P.parse(T.tokenize(str))
  C.remove_complex_operands(ast)
  local result = {type=P.nodes.Chunk, body={}}
  C.explicate_control(ast, result)
  local instrs = {}
  C.select_instructions(result, instrs)
  assertEq(instrs, expected)
end

function assertAssignHomesEq(str, expected, expected_frame_size)
  local ast = P.parse(T.tokenize(str))
  C.remove_complex_operands(ast)
  local result = {type=P.nodes.Chunk, body={}}
  C.explicate_control(ast, result)
  local instrs = {}
  C.select_instructions(result, instrs)
  local liveness = C.liveness(instrs)
  local intervals = C.live_intervals(liveness)
  local frame_size = C.allocate_registers(intervals)
  C.assign_homes(instrs, intervals)
  assertEq(instrs, expected)
  assert(frame_size == expected_frame_size)
end

function assertPatchInstructionsEq(str, expected)
  local ast = P.parse(T.tokenize(str))
  C.remove_complex_operands(ast)
  local result = {type=P.nodes.Chunk, body={}}
  C.explicate_control(ast, result)
  local instrs = {}
  C.select_instructions(result, instrs)
  local liveness = C.liveness(instrs)
  local intervals = C.live_intervals(liveness)
  local frame_size = C.allocate_registers(intervals)
  C.assign_homes(instrs, intervals)
  C.patch_instructions(instrs)
  assertEq(instrs, expected)
end

function assertAllocateRegistersEq(intervals, expected, expected_frame_size)
  local frame_size = C.allocate_registers(intervals)
  assert(frame_size == expected_frame_size)
  assertEq(intervals, expected)
end

local ast = P.parse(T.tokenize("x = 1\nlocal x = 2\nreturn x + 1\n"))
C.uniquify(ast)
assertEq(ast, {type=P.nodes.Chunk,
               body={[1]={type=P.nodes.Assignment,
                          local_scope=false,
                          lhs={type=P.nodes.Identifier,
                               lhs="x"},
                          rhs={type=P.nodes.Number,
                               lhs=1}},
                     [2]={type=P.nodes.Assignment,
                          local_scope=true,
                          lhs={type=P.nodes.Identifier,
                               lhs="*x-00001"},
                          rhs={type=P.nodes.Number,
                               lhs=2}},
                     [3]={type=P.nodes.Return,
                          lhs={type=P.nodes.BinaryOp,
                               op="+",
                               lhs={type=P.nodes.Identifier, lhs="*x-00001"},
                               rhs={type=P.nodes.Number, lhs=1}}}}})

local ast = P.parse(T.tokenize("x = 1\nlocal x = -x\n"))
C.uniquify(ast)
assertEq(ast, {type=P.nodes.Chunk,
               body={[1]={type=P.nodes.Assignment,
                          local_scope=false,
                          lhs={type=P.nodes.Identifier,
                               lhs="x"},
                          rhs={type=P.nodes.Number,
                               lhs=1}},
                     [2]={type=P.nodes.Assignment,
                          local_scope=true,
                          lhs={type=P.nodes.Identifier,
                               lhs="*x-00001"},
                          rhs={type=P.nodes.UnaryOp,
                               op="-",
                               lhs={type=P.nodes.Identifier, lhs="x"}}}}})

local ast = P.parse(T.tokenize("local x = 1\nlocal x = x\nlocal x = x + 1\n"))
C.uniquify(ast)
assertEq(ast, {type=P.nodes.Chunk,
               body={[1]={type=P.nodes.Assignment,
                          local_scope=true,
                          lhs={type=P.nodes.Identifier,
                               lhs="x"},
                          rhs={type=P.nodes.Number,
                               lhs=1}},
                     [2]={type=P.nodes.Assignment,
                          local_scope=true,
                          lhs={type=P.nodes.Identifier,
                               lhs="*x-00001"},
                          rhs={type=P.nodes.Identifier,
                               lhs="x"}},
                     [3]={type=P.nodes.Assignment,
                          local_scope=true,
                          lhs={type=P.nodes.Identifier,
                               lhs="*x-00002"},
                          rhs={type=P.nodes.BinaryOp,
                               op="+",
                               lhs={type=P.nodes.Identifier, lhs="*x-00001"},
                               rhs={type=P.nodes.Number, lhs=1}}}}})

local ast = P.parse(T.tokenize("return 1 + 2"))
C.remove_complex_operands(ast)
assertEq(ast, {type=P.nodes.Chunk,
               body={[1]={type=P.nodes.Return,
                          lhs={type=P.nodes.BinaryOp,
                               op="+",
                               lhs={type=P.nodes.Number, lhs=1},
                               rhs={type=P.nodes.Number, lhs=2}}}}})

local ast = P.parse(T.tokenize("return 1 + 2 + 3"))
C.remove_complex_operands(ast)
assertEq(ast, {type=P.nodes.Chunk,
               body={[1]={type=P.nodes.Return,
                          lhs={type=P.nodes.Chunk,
                               body={[1]={type=P.nodes.Assignment,
                                          local_scope=true,
                                          lhs={type=P.nodes.Identifier,
                                               lhs="*tmp-00001"},
                                          rhs={type=P.nodes.BinaryOp,
                                               op="+",
                                               lhs={type=P.nodes.Number,
                                                    lhs=1},
                                               rhs={type=P.nodes.Number,
                                                    lhs=2}}},
                                     [2]={type=P.nodes.BinaryOp,
                                          op="+",
                                          lhs={type=P.nodes.Identifier,
                                               lhs="*tmp-00001"},
                                          rhs={type=P.nodes.Number,
                                               lhs=3}}}}}}})

assertEvalEq("return 1 + 2 + 3", C.remove_complex_operands)
assertEvalEq("return 1 + 2 + 3 + 4", C.remove_complex_operands)

local ast = P.parse(T.tokenize("return -1"))
C.remove_complex_operands(ast)
assertEq(ast, {type=P.nodes.Chunk,
               body={[1]={type=P.nodes.Return,
                          lhs={type=P.nodes.UnaryOp,
                               op="-",
                               lhs={type=P.nodes.Number,
                                    lhs=1}}}}})

local ast = P.parse(T.tokenize("return 1 - -2"))
C.remove_complex_operands(ast)
assertEq(ast, {type=P.nodes.Chunk,
               body={[1]={type=P.nodes.Return,
                          lhs={type=P.nodes.Chunk,
                               body={[1]={type=P.nodes.Assignment,
                                          local_scope=true,
                                          lhs={type=P.nodes.Identifier,
                                               lhs="*tmp-00001"},
                                          rhs={type=P.nodes.UnaryOp,
                                               op="-",
                                               lhs={type=P.nodes.Number,
                                                    lhs=2}}},
                                     [2]={type=P.nodes.BinaryOp,
                                          op="-",
                                          lhs={type=P.nodes.Number,
                                               lhs=1},
                                          rhs={type=P.nodes.Identifier,
                                               lhs="*tmp-00001"}}}}}}})

assertEvalEq("return 1 - -2", C.remove_complex_operands)
assertEvalEq("return -1 - -2", C.remove_complex_operands)
assertEvalEq("return -1 - -2 -3", C.remove_complex_operands)

local ast = P.parse(T.tokenize("return 1 + 2 + 3 + 4"))
C.remove_complex_operands(ast)
local result = {type=P.nodes.Chunk, body={}}
C.explicate_control(ast, result)
assertEq(result, {type=P.nodes.Chunk,
                  body={[1]={type=P.nodes.Assignment,
                             local_scope=true,
                             lhs={type=P.nodes.Identifier, lhs="*tmp-00002"},
                             rhs={type=P.nodes.BinaryOp,
                                  op="+",
                                  lhs={type=P.nodes.Number, lhs=1},
                                  rhs={type=P.nodes.Number, lhs=2}}},
                        [2]={type=P.nodes.Assignment,
                             local_scope=true,
                             lhs={type=P.nodes.Identifier, lhs="*tmp-00001"},
                             rhs={type=P.nodes.BinaryOp,
                                  op="+",
                                  lhs={type=P.nodes.Identifier, lhs="*tmp-00002"},
                                  rhs={type=P.nodes.Number, lhs=3}}},
                        [3]={type=P.nodes.Return,
                             lhs={type=P.nodes.BinaryOp,
                                  op="+",
                                  lhs={type=P.nodes.Identifier, lhs="*tmp-00001"},
                                  rhs={type=P.nodes.Number, lhs=4}}}}})

local ast = P.parse(T.tokenize("local x = 1 + 2\nlocal y = 3\nreturn x + y - 4"))
C.remove_complex_operands(ast)
local result = {type=P.nodes.Chunk, body={}}
C.explicate_control(ast, result)
assertEq(result, {type=P.nodes.Chunk,
                  body={[1]={type=P.nodes.Assignment,
                             local_scope=true,
                             lhs={type=P.nodes.Identifier, lhs="x"},
                             rhs={type=P.nodes.BinaryOp,
                                  op="+",
                                  lhs={type=P.nodes.Number, lhs=1},
                                  rhs={type=P.nodes.Number, lhs=2}}},
                        [2]={type=P.nodes.Assignment,
                             local_scope=true,
                             lhs={type=P.nodes.Identifier, lhs="y"},
                             rhs={type=P.nodes.Number, lhs=3}},
                        [3]={type=P.nodes.Assignment,
                             local_scope=true,
                             lhs={type=P.nodes.Identifier, lhs="*tmp-00001"},
                             rhs={type=P.nodes.BinaryOp,
                                  op="+",
                                  lhs={type=P.nodes.Identifier, lhs="x"},
                                  rhs={type=P.nodes.Identifier, lhs="y"}}},
                        [4]={type=P.nodes.Return,
                             lhs={type=P.nodes.BinaryOp,
                                  op="-",
                                  lhs={type=P.nodes.Identifier, lhs="*tmp-00001"},
                                  rhs={type=P.nodes.Number, lhs=4}}}}})

assertExplicateEvalEq("local x = 1 + 2\nlocal y = 3\nreturn x + y + 4")

assertSelectInstructionsEq("local x = 1 + 2\nlocal y = 3\nreturn x + y - 4",
                           {{"movq", "$1", "x"},
                            {"addq", "$2", "x"},
                            {"movq", "$3", "y"},
                            {"movq", "x", "*tmp-00001"},
                            {"addq", "y", "*tmp-00001"},
                            {"movq", "*tmp-00001", "%rax"},
                            {"subq", "$4", "%rax"},
                            {"jmp", "done"}})

assertSelectInstructionsEq("x = 1\nx = x + 1",
                           {{"movq", "$1", "x"},
                            {"addq", "$1", "x"},
                            {"jmp", "done"}})

assertSelectInstructionsEq("x = 1\nx = 1 + x",
                           {{"movq", "$1", "x"},
                            {"addq", "$1", "x"},
                            {"jmp", "done"}})

assertSelectInstructionsEq("x = 1\nx = x - 1",
                           {{"movq", "$1", "x"},
                            {"subq", "$1", "x"},
                            {"jmp", "done"}})

assertSelectInstructionsEq("x = 1\nx = 1 - x",
                           {{"movq", "$1", "x"},
                            {"negq", "x"},
                            {"addq", "$1", "x"},
                            {"jmp", "done"}})

assertSelectInstructionsEq("x = 1\nx = -x",
                           {{"movq", "$1", "x"},
                            {"negq", "x"},
                            {"jmp", "done"}})

assertSelectInstructionsEq("x = 1\nx = --x",
                           {{"movq", "$1", "x"},
                            {"movq", "x", "*tmp-00001"},
                            {"negq", "*tmp-00001"},
                            {"movq", "*tmp-00001", "x"},
                            {"negq", "x"},
                            {"jmp", "done"}})

assertAssignHomesEq("local x = 1 + 2\nlocal y = 3\nreturn x + y - 4",
                    {{"movq", "$1", "%r11"},
                     {"addq", "$2", "%r11"},
                     {"movq", "$3", "%r10"},
                     {"movq", "%r11", "%r11"},
                     {"addq", "%r10", "%r11"},
                     {"movq", "%r11", "%rax"},
                     {"subq", "$4", "%rax"},
                     {"jmp", "done"}}, 0)

assertAssignHomesEq("x = 1\nx = -x",
                    {{"movq", "$1", "%r11"},
                     {"negq", "%r11"},
                     {"jmp", "done"}}, 0)

assertPatchInstructionsEq("local x = 1 + 2\nlocal y = 3\nreturn x + y - 4",
                          {{"movq", "$1", "%r11"},
                           {"addq", "$2", "%r11"},
                           {"movq", "$3", "%r10"},
                           {"addq", "%r10", "%r11"},
                           {"movq", "%r11", "%rax"},
                           {"subq", "$4", "%rax"},
                           {"jmp", "done"}})

assertPatchInstructionsEq([[
  local x1 = 1
  local x2 = 2
  local x3 = 3
  local x4 = 4
  local x5 = 5
  local x6 = 6
  local x7 = 7
  local x8 = 8
  local x9 = 9
  local x10 = 10
  local x11 = x10 + 1
  local x12 = x10 - x11 + 2
  return x1 - x2 + x3 - x4 + x5 - x6 + x7 - x8 + x9 - x10 + x11 - x12
]], {
  {"movq", "$1", "%r11"},
  {"movq", "$2", "%r10"},
  {"movq", "$3", "%r9"},
  {"movq", "$4", "%r8"},
  {"movq", "$5", "%rdi"},
  {"movq", "$6", "%rsi"},
  {"movq", "$7", "%rdx"},
  {"movq", "$8", "-32(%rbp)"},
  {"movq", "$9", "-8(%rbp)"},
  {"movq", "$10", "-16(%rbp)"},
  {"movq", "-16(%rbp)", "%rax"},
  {"movq", "%rax", "-24(%rbp)"},
  {"addq", "$1", "-24(%rbp)"},
  {"movq", "-16(%rbp)", "%rcx"},
  {"subq", "-24(%rbp)", "%rcx"},
  {"addq", "$2", "%rcx"},
  {"subq", "%r10", "%r11"},
  {"movq", "%r11", "%r10"},
  {"addq", "%r9", "%r10"},
  {"movq", "%r10", "%r9"},
  {"subq", "%r8", "%r9"},
  {"movq", "%r9", "%r8"},
  {"addq", "%rdi", "%r8"},
  {"movq", "%r8", "%rdi"},
  {"subq", "%rsi", "%rdi"},
  {"movq", "%rdi", "%rsi"},
  {"addq", "%rdx", "%rsi"},
  {"movq", "%rsi", "%rdx"},
  {"subq", "-32(%rbp)", "%rdx"},
  {"addq", "-8(%rbp)", "%rdx"},
  {"subq", "-16(%rbp)", "%rdx"},
  {"addq", "-24(%rbp)", "%rdx"},
  {"movq", "%rdx", "%rax"},
  {"subq", "%rcx", "%rax"},
  {"jmp", "done"},
})

function dump_liveness(instrs)
  local liveness = compiler.liveness(instrs)
  for i, line in ipairs(instrs) do
    for k, v in pairs(liveness[i]) do
      print("    ", k)
    end
    if #line == 2 then
      print(string.format("%s %s", line[1], line[2]))
    else
      print(string.format("%s %s, %s", line[1], line[2], line[3]))
    end
  end
end

assertEq(C.liveness({
  {"movq", "$5", "a"},
  {"movq", "$30", "b"},
  {"movq", "a", "c"},
  {"movq", "$10", "b"},
  {"addq", "b", "c"},
}), {
  {},
  {a=true},
  {a=true},
  {c=true},
  {b=true, c=true},
})

assertEq(C.liveness({
  {"movq", "$1", "v"},
  {"movq", "$42","w"},
  {"movq", "v", "x"},
  {"addq", "$7", "x"},
  {"movq", "x", "y"},
  {"movq", "x", "z"},
  {"addq", "w", "z"},
  {"movq", "y", "t"},
  {"negq", "t"},
  {"movq", "z", "%rax"},
  {"addq", "t", "%rax"},
  {"jmp", "done"},
}), {
  {["%rsp"]=true},
  {v=true, ["%rsp"]=true},
  {v=true, w=true, ["%rsp"]=true},
  {w=true, x=true, ["%rsp"]=true},
  {w=true, x=true, ["%rsp"]=true},
  {w=true, x=true, y=true, ["%rsp"]=true},
  {w=true, y=true, z=true, ["%rsp"]=true},
  {y=true, z=true, ["%rsp"]=true},
  {t=true, z=true, ["%rsp"]=true},
  {t=true, z=true, ["%rsp"]=true},
  {t=true, ["%rax"]=true, ["%rsp"]=true},
  {["%rax"]=true, ["%rsp"]=true}
})

assertEq(C.live_intervals({
  {},
  {a=true},
  {a=true},
  {c=true},
  {b=true, c=true},
}), {
  {2, 3, "a"},
  {4, 5, "c"},
  {5, 5, "b"},
})

assertEq(C.live_intervals({
  {["%rsp"]=true},
  {v=true, ["%rsp"]=true},
  {v=true, w=true, ["%rsp"]=true},
  {w=true, x=true, ["%rsp"]=true},
  {w=true, x=true, ["%rsp"]=true},
  {w=true, x=true, y=true, ["%rsp"]=true},
  {w=true, y=true, z=true, ["%rsp"]=true},
  {y=true, z=true, ["%rsp"]=true},
  {t=true, z=true, ["%rsp"]=true},
  {t=true, z=true, ["%rsp"]=true},
  {t=true, ["%rax"]=true, ["%rsp"]=true},
  {["%rax"]=true, ["%rsp"]=true}
}), {
  {1, 12, "%rsp"},
  {2, 3, "v"},
  {3, 7, "w"},
  {4, 6, "x"},
  {6, 8, "y"},
  {7, 10, "z"},
  {9, 11, "t"},
  {11, 12, "%rax"},
})

assertAllocateRegistersEq({
  {2, 3, "a"},
  {4, 5, "c"},
  {5, 5, "b"},
}, {
  {2, 3, "a", "%r11"},
  {4, 5, "c", "%r11"},
  {5, 5, "b", "%r10"},
}, 0)

assertAllocateRegistersEq({
  {1, 12, "%rsp"},
  {2, 3, "v"},
  {3, 7, "w"},
  {4, 6, "x"},
  {6, 8, "y"},
  {7, 10, "z"},
  {9, 11, "t"},
  {11, 12, "%rax"},
}, {
  {1, 12, "%rsp", "%rsp"},
  {2, 3, "v", "%r11"},
  {3, 7, "w", "%r10"},
  {4, 6, "x", "%r11"},
  {6, 8, "y", "%r9"},
  {7, 10, "z", "%r11"},
  {9, 11, "t", "%r10"},
  {11, 12, "%rax", "%rax"},
}, 0)

assertAllocateRegistersEq({
  {1, 12, "x1"},
  {1, 12, "x2"},
  {1, 12, "x3"},
  {1, 12, "x4"},
  {1, 12, "x5"},
  {1, 12, "x6"},
  {1, 12, "x7"},
  {1, 12, "x8"},
  {1, 12, "x9"},
  {1, 12, "x10"},
}, {
  {1, 12, "x1", "%r11"},
  {1, 12, "x2", "%r10"},
  {1, 12, "x3", "%r9"},
  {1, 12, "x4", "%r8"},
  {1, 12, "x5", "%rdi"},
  {1, 12, "x6", "%rsi"},
  {1, 12, "x7", "%rdx"},
  {1, 12, "x8", "%rcx"},
  {1, 12, "x9", "-8(%rbp)"},
  {1, 12, "x10", "-16(%rbp)"},
}, 16)

assertAllocateRegistersEq({
  {1, 12, "x1"},
  {1, 12, "x2"},
  {1, 12, "x3"},
  {1, 12, "x4"},
  {1, 12, "x5"},
  {1, 12, "x6"},
  {1, 12, "x7"},
  {1, 12, "x8"},
  {1, 24, "x9"},
  {1, 24, "x10"},
}, {
  {1, 12, "x1", "%r11"},
  {1, 12, "x2", "%r10"},
  {1, 12, "x3", "%r9"},
  {1, 12, "x4", "%r8"},
  {1, 12, "x5", "%rdi"},
  {1, 12, "x6", "%rsi"},
  {1, 12, "x7", "%rdx"},
  {1, 12, "x8", "%rcx"},
  {1, 24, "x9", "-8(%rbp)"},
  {1, 24, "x10", "-16(%rbp)"},
}, 16)

assertAllocateRegistersEq({
  {1, 12, "x1"},
  {1, 12, "x2"},
  {1, 12, "x3"},
  {1, 12, "x4"},
  {1, 12, "x5"},
  {1, 12, "x6"},
  {1, 24, "x7"},
  {1, 24, "x8"},
  {1, 12, "x9"},
  {1, 12, "x10"},
}, {
  {1, 12, "x1", "%r11"},
  {1, 12, "x2", "%r10"},
  {1, 12, "x3", "%r9"},
  {1, 12, "x4", "%r8"},
  {1, 12, "x5", "%rdi"},
  {1, 12, "x6", "%rsi"},
  {1, 24, "x7", "-8(%rbp)"},
  {1, 24, "x8", "-16(%rbp)"},
  {1, 12, "x9", "%rdx"},
  {1, 12, "x10", "%rcx"},
}, 16)
