%{
/*
 * mysqlq.l - Flex Lexer για τη γλώσσα mySQLq
 *
 * Compile:
 *   flex mysqlq.l
 *   bison -d mysqlq.y
 *   gcc lex.yy.c mysqlq.tab.c -o myParser -lfl
 */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "mysqlq.tab.h"   /* παράγεται από το bison -d mysqlq.y */
/* Μέσα στο %{ ... %} προσθεσε: */

/* Για να κρατάμε τον αριθμό γραμμής στα μηνύματα λάθους */
//int yylineno = 1;

%}

/* ─── Επιλογές ──────────────────────────────────────────────────── */
/* δεν χρειαζόμαστε yywrap() */
%option noyywrap 

%option yylineno      
 /* αυτόματη καταμέτρηση γραμμών */
%option nounput        
/* αποφυγή compiler warnings */
/*%option noinput*/


/* ─── Ορισμοί (ονοματισμένα patterns) ───────────────────────────── */
DIGIT       [0-9]
LETTER      [a-zA-Z]
SIGN        [-]?

/* Αναγνωριστικό: ξεκινά με γράμμα ή _, συνεχίζει με γράμμα/ψηφίο/_ */
IDENTIFIER  [a-zA-Z_][a-zA-Z0-9_]*

/* Ακέραιος (θετικός ή αρνητικός) */
INTEGER     {SIGN}{DIGIT}+

/* Πραγματικός: πρέπει να έχει δεκαδικά */
FLOAT       {SIGN}{DIGIT}+\.{DIGIT}+

/* String literal σε μονά εισαγωγικά – δεν επιτρέπουμε newline μέσα */
STRING      \'[^'\n]*\'

/* Whitespace */
WS          [ \t\r]+

%%
 /* Μονής γραμμής: -- μέχρι τέλος γραμμής */
"--"[^\n]*\n            { /* αγνόησε - το yylineno ανεβαίνει αυτόματα */ }

 /* Αναγνωση Πολλών γραμμών: /* ... * / */
"/*"                    {
                            int c, prev = 0;
                            while ((c = input()) != EOF) {
                                if (c == '\n') yylineno++;
                                if (prev == '*' && c == '/') break;
                                prev = c;
                            }
                            if (c == EOF) {
                                fprintf(stderr,
                                    "Σφάλμα γραμμής %d: Ανοιχτό σχόλιο /* χωρίς κλείσιμο\n",
                                    yylineno);
                                exit(1);
                            }
                        }

 /* ═══════════════════════════════════════════════════════════════
  * ΛΕΞΕΙΣ-ΚΛΕΙΔΙΑ (case-insensitive με explicit patterns)
  * Πρέπει να εμφανίζονται ΠΡΙΝ τον κανόνα IDENTIFIER.
  * ═══════════════════════════════════════════════════════════════ */

[sS][eE][lL][eE][cC][tT]                   {  return SELECT;  }
[fF][rR][oO][mM]                            { return FROM;    }
[wW][hH][eE][rR][eE]                        { return WHERE;   }
[lL][iI][mM][iI][tT]                        { return LIMIT;   }
[gG][rR][oO][uU][pP]                        { return GROUP;   }
[oO][rR][dD][eE][rR]                        { return ORDER;   }
[bB][yY]                                    { return BY;      }
[iI][nN]                                    { return IN;      }
[aA][nN][dD]                                { return AND;     }
[oO][rR]                                    { return OR;      }
[nN][oO][tT]                                { return NOT;     }
[cC][rR][eE][aA][tT][eE]                    { return CREATE;  }
[tT][aA][bB][lL][eE]                        { return TABLE;   }
[iI][nN][tT]                                { return INT_TYPE;}
[fF][lL][oO][aA][tT]                        { return FLOAT_TYPE; }
[vV][aA][rR][cC][hH][aA][rR]               { return VARCHAR; }

 /* Ερώτημα 3 – νέα keywords */
[jJ][oO][iI][nN]                            { return JOIN;    }
[oO][nN]                                    { return ON;      }
[aA][sS]                                    { return AS;      }

 /* ═══════════════════════════════════════════════════════════════
  * LITERALS
  * ═══════════════════════════════════════════════════════════════ */

 /* Float πρέπει να ελεγχθεί ΠΡΙΝ τον Integer για να μην "κλέψει" ο integer τα ψηφία */
{FLOAT}     {
                yylval.dval = atof(yytext);
                return FLOAT_LIT;
            }

{INTEGER}   {
                yylval.ival = atoi(yytext);
                return INT_LIT;
            }

{STRING}    {
                /* Αποθηκεύουμε χωρίς τα μονά εισαγωγικά */
                yylval.sval = strndup(yytext + 1, yyleng - 2);
                return STRING_LIT;
            }

 /* Ανοιχτό string (χωρίς κλείσιμο εισαγωγικό στην ίδια γραμμή) */
\'[^'\n]*\n {
                fprintf(stderr,
                    "Λεκτικό σφάλμα γραμμής %d: Ανοιχτό string literal\n",
                    yylineno - 1);
                exit(1);
            }

 /* ═══════════════════════════════════════════════════════════════
  * ΑΝΑΓΝΩΡΙΣΤΙΚΑ
  * (μετά τα keywords για να μην τα "κλέψουν")
  * ═══════════════════════════════════════════════════════════════ */

{IDENTIFIER} {
                yylval.sval = strdup(yytext);
                return IDENTIFIER;
             }

 /* ═══════════════════════════════════════════════════════════════
  * ΤΕΛΕΣΤΕΣ ΣΥΓΚΡΙΣΗΣ
  * ═══════════════════════════════════════════════════════════════ */

"!="        { return NEQ; }
">="        { return GEQ; }
"<="        { return LEQ; }
">"         { return GT;  }
"<"         { return LT;  }
"="         { return EQ;  }

 /* ═══════════════════════════════════════════════════════════════
  * ΕΙΔΙΚΟΙ ΧΑΡΑΚΤΗΡΕΣ
  * ═══════════════════════════════════════════════════════════════ */

"("         { return LPAREN; }
")"         { return RPAREN; }
","         { return COMMA;  }
";"         { return SEMI;   }
"*"         { return STAR;   }
"."         { return DOT;    }

 /* ═══════════════════════════════════════════════════════════════
  * WHITESPACE & NEWLINES
  * ═══════════════════════════════════════════════════════════════ */

{WS}        { /* αγνόησε */ }
\n          { /* yylineno ανεβαίνει αυτόματα λόγω %option yylineno */ }

 /* ═══════════════════════════════════════════════════════════════
  * ΑΓΝΩΣΤΟΙ ΧΑΡΑΚΤΗΡΕΣ
  * ═══════════════════════════════════════════════════════════════ */

.           {
                fprintf(stderr,
                    "Λεκτικό σφάλμα γραμμής %d: Άγνωστος χαρακτήρας '%s'\n",
                    yylineno, yytext);
                exit(1);
            }

%%

/*
 * ─── Σημείωση για integration με Bison ─────────────────────────────────────
 *
 * Στο αρχείο mysqlq.tab.h (από το bison -d mysqlq.y) πρέπει να υπάρχουν
 * τα παρακάτω tokens ορισμένα με %token:
 *
 *   %token SELECT FROM WHERE LIMIT GROUP ORDER BY IN AND OR NOT
 *   %token CREATE TABLE INT_TYPE FLOAT_TYPE VARCHAR
 *   %token JOIN ON AS
 *   %token IDENTIFIER STRING_LIT
 *   %token <ival> INT_LIT
 *   %token <dval> FLOAT_LIT
 *   %token NEQ GEQ LEQ GT LT EQ
 *   %token LPAREN RPAREN COMMA SEMI STAR DOT
 *
 * Και το %union:
 *   %union {
 *       int    ival;
 *       double dval;
 *       char  *sval;
 *   }
 * ──────────────────────────────────────────────────────────────────────────
 */
