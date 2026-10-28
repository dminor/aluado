Aluado
------
Aluado is a compiler for a subset of Lua, written in Lua.

## Syntax

    chunk       -> statement*
    statement   -> expression
    expression  -> number | primitive
    primitive   -> unary_minus | expression "+" expression | expression "-" expression
    unary_minus -> "-" (unary_minus | number)
    number      -> [0-9]+
