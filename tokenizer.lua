tokenizer = {}

tokenizer.tokens = {
  -- Symbols
  PLUS="+",
  MINUS="-",

  -- Keywords

  -- Literals
  NUM="num",
}

function tokenizer.tokenize(source)
  local result = {}
  local idx = 1
  while idx <= string.len(source) do
    local char = string.sub(source, idx, idx)
    if char == " " or char == "\n" then
      idx = idx + 1
    elseif char == "+" then
      table.insert(result, tokenizer.tokens.PLUS)
      idx = idx + 1
    elseif char == "-" then
      table.insert(result, tokenizer.tokens.MINUS)
      idx = idx + 1
    else
      local _, j, number = string.find(string.sub(source, idx, -1), "^(%d+)")
      if number then
        table.insert(result, tokenizer.tokens.NUM)
        table.insert(result, tonumber(number))
        idx = idx + j
      else
        error("expected number")
      end
    end
  end

  return result
end

return tokenizer
