P = require "parser"
T = require "tokenizer"

function assertEq(a, b)
  assert(type(a) == type(b), string.format("type mismatch, expected: %s, received: %s", type(b), type(a)));

  if type(b) == 'table' then
    for k,v in pairs(b) do
      assertEq(v, a[k])
    end
    for k,v in pairs(a) do
      assertEq(v, b[k])
    end
  else
    assert(a == b, string.format("expected: %s, received: %s", b, a))
  end
end

function assertError(f, expected)
  status, err = pcall(f)
  assert(not status, "expected error, but none was thrown")
  assert(string.find(err, expected), string.format("expected: %s, received: %s", expected, err))
end

assertEq(P.parse(T.tokenize("2")), {type=P.nodes.Chunk,
                                    body={[1]={type=P.nodes.Number, lhs=2}}})
assertEq(P.parse(T.tokenize("-2")), {type=P.nodes.Chunk,
                                     body={[1]={
                                       type=P.nodes.Prim,
                                       op="-",
                                       lhs={type=P.nodes.Number, lhs=2}}}})
assertEq(P.parse(T.tokenize("--2")), {type=P.nodes.Chunk,
                                     body={[1]={
                                       type=P.nodes.Prim,
                                       op="-",
                                       lhs={
                                         type=P.nodes.Prim,
                                         op="-",
                                         lhs={type=P.nodes.Number, lhs=2}}}}})
assertEq(P.parse(T.tokenize("3-2")), {type=P.nodes.Chunk,
                                      body={[1]={
                                        type=P.nodes.Prim,
                                        op="-",
                                        lhs={type=P.nodes.Number, lhs=3},
                                        rhs={type=P.nodes.Number, lhs=2}}}})
assertEq(P.parse(T.tokenize("3+2-5")), {type=P.nodes.Chunk,
                                        body={[1]={type=P.nodes.Prim,
                                              op="+",
                                              lhs={
                                                type=P.nodes.Number,
                                                lhs=3
                                              },
                                              rhs={
                                                type=P.nodes.Prim,
                                                op="-",
                                                lhs={type=P.nodes.Number, lhs=2},
                                                rhs={type=P.nodes.Number, lhs=5}}}}})
assertEq(P.parse(T.tokenize("-3+2-5")), {type=P.nodes.Chunk,
                                         body={[1]={type=P.nodes.Prim,
                                               op="+",
                                               lhs={
                                                 type=P.nodes.Prim,
                                                 op="-",
                                                 lhs={
                                                   type=P.nodes.Number,
                                                   lhs=3
                                                 }},
                                               rhs={
                                                 type=P.nodes.Prim,
                                                 op="-",
                                                 lhs={type=P.nodes.Number, lhs=2},
                                                 rhs={type=P.nodes.Number, lhs=5}}}}})

assertEq(P.parse(T.tokenize("1 2\n3")), {type=P.nodes.Chunk,
                                         body={[1]={type=P.nodes.Number, lhs=1},
                                               [2]={type=P.nodes.Number, lhs=2},
                                               [3]={type=P.nodes.Number, lhs=3}}})
assertEq(P.parse(T.tokenize("x")), {type=P.nodes.Chunk,
                                    body={[1]={type=P.nodes.Identifier, lhs="x"}}})
assertEq(P.parse(T.tokenize("-x")), {type=P.nodes.Chunk,
                                     body={[1]={type=P.nodes.Prim,
                                                op="-",
                                                lhs={type=P.nodes.Identifier, lhs="x"}}}})
assertEq(P.parse(T.tokenize("x = 2")), {type=P.nodes.Chunk,
                                        body={[1]={type=P.nodes.Assignment,
                                                   local_scope=false,
                                                   lhs={type=P.nodes.Identifier,
                                                        lhs="x"},
                                                   rhs={type=P.nodes.Number,
                                                        lhs=2}}}})
assertEq(P.parse(T.tokenize("local x = 2")), {type=P.nodes.Chunk,
                                              body={[1]={type=P.nodes.Assignment,
                                                         local_scope=true,
                                                         lhs={type=P.nodes.Identifier,
                                                              lhs="x"},
                                                         rhs={type=P.nodes.Number,
                                                              lhs=2}}}})
assertEq(P.parse(T.tokenize("x = 2 + 3")), {type=P.nodes.Chunk,
                                            body={[1]={type=P.nodes.Assignment,
                                                       local_scope=false,
                                                       lhs={type=P.nodes.Identifier,
                                                            lhs="x"},
                                                       rhs={type=P.nodes.Prim,
                                                            op="+",
                                                            rhs={
                                                              type=P.nodes.Number,
                                                              lhs=3,
                                                            },
                                                            lhs={
                                                              type=P.nodes.Number,
                                                              lhs=2,
                                                            }}}}})

assertError(function () P.parse(T.tokenize("+2")) end, "unexpected token: +")
