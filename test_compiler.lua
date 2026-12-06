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
  local x86_instrs = {}
  C.select_instructions(result, x86_instrs)
  assertEq(x86_instrs, expected)
end

local ast = P.parse(T.tokenize("x = 1\nlocal x = 2\nx + 1\n"))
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
                     [3]={type=P.nodes.BinaryOp,
                          op="+",
                          lhs={type=P.nodes.Identifier, lhs="*x-00001"},
                          rhs={type=P.nodes.Number, lhs=1}}}})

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

local ast = P.parse(T.tokenize("1 + 2"))
C.remove_complex_operands(ast)
assertEq(ast, {type=P.nodes.Chunk,
               body={[1]={type=P.nodes.BinaryOp,
                          op="+",
                          lhs={type=P.nodes.Number,
                               lhs=1},
                          rhs={type=P.nodes.Number,
                               lhs=2}}}})

local ast = P.parse(T.tokenize("1 + 2 + 3"))
C.remove_complex_operands(ast)
assertEq(ast, {type=P.nodes.Chunk,
               body={[1]={type=P.nodes.Chunk,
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
                                          lhs=3}}}}}})

assertEvalEq("1 + 2 + 3", C.remove_complex_operands)
assertEvalEq("1 + 2 + 3 + 4", C.remove_complex_operands)

local ast = P.parse(T.tokenize("-1"))
C.remove_complex_operands(ast)
assertEq(ast, {type=P.nodes.Chunk,
               body={[1]={type=P.nodes.UnaryOp,
                          op="-",
                          lhs={type=P.nodes.Number,
                               lhs=1}}}})

local ast = P.parse(T.tokenize("1 - -2"))
C.remove_complex_operands(ast)
assertEq(ast, {type=P.nodes.Chunk,
               body={[1]={type=P.nodes.Chunk,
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
                                          lhs="*tmp-00001"}}}}}})

assertEvalEq("1 - -2", C.remove_complex_operands)
assertEvalEq("-1 - -2", C.remove_complex_operands)
assertEvalEq("-1 - -2 -3", C.remove_complex_operands)

local ast = P.parse(T.tokenize("1 + 2 + 3 + 4"))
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
                        [3]={type=P.nodes.BinaryOp,
                             op="+",
                             lhs={type=P.nodes.Identifier, lhs="*tmp-00001"},
                             rhs={type=P.nodes.Number, lhs=4}}}})

local ast = P.parse(T.tokenize("local x = 1 + 2\nlocal y = 3\nx + y - 4"))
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
                        [4]={type=P.nodes.BinaryOp,
                             op="-",
                             lhs={type=P.nodes.Identifier, lhs="*tmp-00001"},
                             rhs={type=P.nodes.Number, lhs=4}}}})

assertExplicateEvalEq("local x = 1 + 2\nlocal y = 3\nx + y + 4")

assertSelectInstructionsEq("local x = 1 + 2\nlocal y = 3\nx + y - 4",
                           {{"movq", "$1", "x"},
                            {"addq", "$2", "x"},
                            {"movq", "$3", "y"},
                            {"movq", "x", "*tmp-00001"},
                            {"addq", "y", "*tmp-00001"},
                            {"movq", "*tmp-00001", "%rax"},
                            {"subq", "$4", "%rax"},
                            {"jmp", "conclusion"}})

assertSelectInstructionsEq("x = 1\nx = x + 1",
                           {{"movq", "$1", "x"},
                            {"addq", "$1", "x"},
                            {"jmp", "conclusion"}})

assertSelectInstructionsEq("x = 1\nx = 1 + x",
                           {{"movq", "$1", "x"},
                            {"addq", "$1", "x"},
                            {"jmp", "conclusion"}})

assertSelectInstructionsEq("x = 1\nx = x - 1",
                           {{"movq", "$1", "x"},
                            {"subq", "$1", "x"},
                            {"jmp", "conclusion"}})

assertSelectInstructionsEq("x = 1\nx = 1 - x",
                           {{"movq", "$1", "x"},
                            {"negq", "x"},
                            {"addq", "$1", "x"},
                            {"jmp", "conclusion"}})

assertSelectInstructionsEq("x = 1\nx = -x",
                           {{"movq", "$1", "x"},
                            {"negq", "x"},
                            {"jmp", "conclusion"}})

assertSelectInstructionsEq("x = 1\nx = --x",
                           {{"movq", "$1", "x"},
                            {"movq", "x", "*tmp-00001"},
                            {"negq", "*tmp-00001"},
                            {"movq", "*tmp-00001", "x"},
                            {"negq", "x"},
                            {"jmp", "conclusion"}})

