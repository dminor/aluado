Aluado
------
Aluado is a compiler for a subset of Lua, written in Lua.

## Syntax

    chunk       -> statement*
    statement   -> assignment | expression
    assignment  -> "local"? identifier "=" expression
    expression  -> value | primitive
    primitive   -> unary_minus | expression "+" expression | expression "-" expression
    unary_minus -> "-" (unary_minus | value)
    value       -> identifier | number
    identifier  -> [A-Za-z]+
    number      -> [0-9]+

## Plan

The plan is to follow the compiler implementation described for Racket in
[Essentials Of Compilation](https://github.com/IUCompilerCourse/Essentials-of-Compilation)
by Jeremy G. Siek, to implement a compiler for a subset of Lua, written in Lua.

* ☑ Initial interpreter with support for integers and variables
* ☐ Initial compiler with support for integers and variables
* ☐ Register allocator 
* ☐ Loops
* ☐ Tables and garbage collection
* ☐ Functions 
* ☐ Lexically scoped functions
* ☐ Dynamic typing 
