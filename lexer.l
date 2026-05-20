%{
#include <stdio.h>
%}

%%

[ \t]+          /* ignore whitespace */
[0-9]+          { printf("NUMBER: %s\n", yytext); }
[a-zA-Z]+       { printf("IDENTIFIER: %s\n", yytext); }
"+"             { printf("PLUS\n"); }
"-"             { printf("MINUS\n"); }
"*"             { printf("MULTIPLY\n"); }
"/"             { printf("DIVIDE\n"); }
"="             { printf("ASSIGN\n"); }
";"             { printf("SEMICOLON\n"); }
\n              { printf("NEWLINE\n"); }
.               { printf("UNKNOWN: %s\n", yytext); }

%%

int yywrap() {
    return 1;
}

int main() {
    yylex();
    return 0;
}
