tokenizer = {}

tokenizer.tokens = {
  -- Symbols
  PLUS="+",
  MINUS="-",
  EQUALS="=",

  -- Keywords
  LOCAL="local",
  RETURN="return",

  -- Literals
  NUM="num",
  ID="id",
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
    elseif char == "=" then
      table.insert(result, tokenizer.tokens.EQUALS)
      idx = idx + 1
    else
      local _, j, number = string.find(string.sub(source, idx, -1), "^(%d%w*)")
      if number then
        local as_number = tonumber(number)
        if not as_number then
          error(string.format("malformed number near: `%s`", number))
        end
        table.insert(result, tokenizer.tokens.NUM)
        table.insert(result, as_number)
        idx = idx + j
      else
        local _, j, str = string.find(string.sub(source, idx, -1), "^(%w+)")
        if str then
          if str == "local" then
            table.insert(result, tokenizer.tokens.LOCAL)
          elseif str == "return" then
            table.insert(result, tokenizer.tokens.RETURN)
          else
            table.insert(result, tokenizer.tokens.ID)
            table.insert(result, str)
          end
          idx = idx + j
        else
          error(string.format("unexpected character: `%s`", char))
        end
      end
    end
  end

  return result
end

return tokenizer
