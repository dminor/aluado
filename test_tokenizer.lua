T = require "tokenizer"

function assertEq(a, b, debug)
  if debug then
    for i,v in ipairs(a) do
      print("assertEq", i, b[i], v)
    end
  end
  assert(#a == #b)
  for i,v in ipairs(a) do
    assert(b[i] == v, string.format("expected: %s, received: %s", b[i], a[i]))
  end
end

function assertError(f, expected)
  status, err = pcall(f)
  assert(not status, "expected error, but none was thrown")
  assert(string.find(err, expected), string.format("expected: %s, received: %s", expected, err))
end

assertEq(T.tokenize(""), {})
assertEq(T.tokenize("     "), {})
assertEq(T.tokenize("+  "), {T.tokens.PLUS})
assertEq(T.tokenize("  -"), {T.tokens.MINUS})
assertEq(T.tokenize("2"), {T.tokens.NUM, 2})
assertEq(T.tokenize("232322"), {T.tokens.NUM, 232322})
assertEq(T.tokenize("-2"), {T.tokens.MINUS, T.tokens.NUM, 2})
assertEq(T.tokenize("3-2"), {T.tokens.NUM, 3, T.tokens.MINUS, T.tokens.NUM, 2})
assertEq(T.tokenize(" 3 - 2"), {T.tokens.NUM, 3, T.tokens.MINUS, T.tokens.NUM, 2})
assertEq(T.tokenize(" 3 + 2 - 1"), {T.tokens.NUM, 3, T.tokens.PLUS, T.tokens.NUM, 2, T.tokens.MINUS, T.tokens.NUM, 1})
assertEq(T.tokenize("x"), {T.tokens.ID, "x"})
assertEq(T.tokenize("local x"), {T.tokens.LOCAL, T.tokens.ID, "x"})
assertEq(T.tokenize("local x = 2"), {T.tokens.LOCAL, T.tokens.ID, "x", T.tokens.EQUALS, T.tokens.NUM, 2})
assertEq(T.tokenize("x = 2"), {T.tokens.ID, "x", T.tokens.EQUALS, T.tokens.NUM, 2})
assertEq(T.tokenize("asdf2"), {T.tokens.ID, "asdf2"})

assertError(function () T.tokenize("23.22") end, "unexpected character: `.`")
assertError(function () T.tokenize("2asdf") end, "malformed number near: `2asdf`")
assertEq(T.tokenize("return 2"), {T.tokens.RETURN, T.tokens.NUM, 2})
