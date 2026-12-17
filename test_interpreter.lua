P = require "parser"
T = require "tokenizer"
I = require "interpreter"

function eval(str)
  return I.eval(P.parse(T.tokenize(str)))
end

function assertEq(a, b)
  assert(a == b, string.format("expected: %s, received: %s", b, a))
end

assertEq(eval("return 2"), 2)
assertEq(eval("return 1+2+3+4+5"), 15)
assertEq(eval("return -3+2-5"), -6)
assertEq(eval("return -------5"), -5)
assertEq(eval("x = 2\nreturn x"), 2)
assertEq(eval("local x = 2\nreturn x"), 2)
assertEq(eval("x = 1\nlocal x = 2\nreturn x"), 2)
assertEq(eval("local x = 1\nx = 2\nreturn x"), 2)
assertEq(eval("local x = 1\nlocal y = 2\nreturn x + y"), 3)
assertEq(eval("x = 1\nlocal x = 3\ny = 2\nreturn x + y"), 5)
assertEq(eval("return 1 - -2"), 3)
assertEq(eval("return -1 - -2"), 1)
assertEq(eval("return -1 - -2 -3"), -2)
