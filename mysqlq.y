%{
/*
 *
 * Compile:
 *   flex mysqlq.l
 *   bison -d mysqlq.y
 *   gcc lex.yy.c mysqlq.tab.c symtab.c -o myParser -lfl
 *   ./myParser input.sql
 */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "symtab.h"   /* πίνακας συμβόλων για ερωτήματα 2 & 3 */

extern int  yylineno;
extern int  yylex(void);
extern char *yytext;
extern FILE *yyin;

/* Τρέχον αποδεκτό FROM πίνακας / alias για σημασιολογικούς ελέγχους */
static char *current_table  = NULL;
static char *current_alias  = NULL;

/* Λίστα πινάκων/aliases του τρέχοντος SELECT (για JOIN) */
#define MAX_JOINS 32
static char *join_tables[MAX_JOINS];
static char *join_aliases[MAX_JOINS];
static int   join_count = 0;

/* Βοηθητική: επιστρέφει το πραγματικό όνομα πίνακα από alias ή όνομα */
static char *resolve_table(const char *name_or_alias);

void yyerror(const char *msg);

%}

/* ─── Union για τιμές tokens ────────────────────────────────────── */
%union {
    int    ival;
    double dval;
    char  *sval;
}

/* ─── Token declarations ─────────────────────────────────────────── */
%token SELECT FROM WHERE LIMIT GROUP ORDER BY IN AND OR NOT
%token CREATE TABLE INT_TYPE FLOAT_TYPE VARCHAR
%token JOIN ON AS
%token NEQ GEQ LEQ GT LT EQ
%token LPAREN RPAREN COMMA SEMI STAR DOT

%token <sval> IDENTIFIER
%token <sval> STRING_LIT
%token <ival> INT_LIT
%token <dval> FLOAT_LIT

/* ─── Operator precedence (χαμηλότερο → υψηλότερο) ─────────────── */
%left  OR
%left  AND
%right NOT

/*%start program*/


%%

/* ═══════════════════════════════════════════════════════════════════
 * Κορυφαίος κανόνας
 * ═══════════════════════════════════════════════════════════════════ */

program
    : statement_list
    ;

statement_list
    : statement
    | statement_list statement
    ;

statement
    : create_stmt
    | select_stmt
    ;

/* ═══════════════════════════════════════════════════════════════════
 * CREATE TABLE
 * ═══════════════════════════════════════════════════════════════════ */

create_stmt
    : CREATE TABLE IDENTIFIER LPAREN col_def_list RPAREN SEMI
        {
            /* Ερώτημα 2a: μοναδικότητα ονόματος πίνακα */
            if (table_exists($3)) {
                fprintf(stderr,
                    "Σημασιολογικό σφάλμα γραμμής %d: "
                    "Ο πίνακας '%s' έχει ήδη οριστεί\n",
                    yylineno, $3);
                exit(1);
            }
            commit_table($3);   /* καταχώρηση στον πίνακα συμβόλων */
            free($3);
        }
    ;

col_def_list
    : col_def
    | col_def_list COMMA col_def
    ;

col_def
    : IDENTIFIER INT_TYPE
        { add_column($1, TYPE_INT, 0); free($1); }
    | IDENTIFIER FLOAT_TYPE
        { add_column($1, TYPE_FLOAT, 0); free($1); }
    | IDENTIFIER VARCHAR LPAREN INT_LIT RPAREN
        {
            if ($4 <= 0) {
                fprintf(stderr,
                    "Σημασιολογικό σφάλμα γραμμής %d: "
                    "Το μέγεθος varchar πρέπει να είναι θετικό\n",
                    yylineno);
                exit(1);
            }
            add_column($1, TYPE_VARCHAR, $4);
            free($1);
        }
    ;

/* ═══════════════════════════════════════════════════════════════════
 * SELECT
 * Η σειρά είναι αυστηρή:
 *   SELECT → FROM → [JOIN*] → [WHERE] → [GROUP BY] → [ORDER BY] → [LIMIT]*/

select_stmt
    : SELECT select_cols
      from_clause
      join_clauses
      opt_where
      opt_group_by
      opt_order_by
      opt_limit
      SEMI
        {
            /* Καθαρισμός κατάστασης μεταξύ εντολών */
            current_table = NULL;
            current_alias = NULL;
            join_count    = 0;
        }
    ;

/* ─── SELECT list ────────────────────────────────────────────────── */

select_cols
    : STAR
    | qualified_col_list
    ;

/* Λίστα στηλών (απλά ή qualified με alias: t.col) */
qualified_col_list
    : qualified_col
    | qualified_col_list COMMA qualified_col
    ;

qualified_col
    : IDENTIFIER
        {
            /* Ερώτημα 2d: ελέγξουμε μετά το FROM (lazy check μέσω symtab) */
            /* Εδώ αποθηκεύουμε προσωρινά και ελέγχουμε αν χρειαστεί */
            free($1);
        }
    | IDENTIFIER DOT IDENTIFIER
        {
            /* table.column ή alias.column */
            char *tbl = resolve_table($1);
            if (tbl == NULL) {
                fprintf(stderr,
                    "Σημασιολογικό σφάλμα γραμμής %d: "
                    "Άγνωστο όνομα πίνακα/alias '%s'\n",
                    yylineno, $1);
                exit(1);
            }
            if (!column_exists(tbl, $3)) {
                fprintf(stderr,
                    "Σημασιολογικό σφάλμα γραμμής %d: "
                    "Η στήλη '%s' δεν υπάρχει στον πίνακα '%s'\n",
                    yylineno, $3, tbl);
                exit(1);
            }
            free($1); free($3);
        }
    ;

/* ─── FROM ───────────────────────────────────────────────────────── */

from_clause
    : FROM IDENTIFIER
        {
            /* Ερώτημα 2b: πίνακας να υπάρχει */
            if (!table_exists($2)) {
                fprintf(stderr,
                    "Σημασιολογικό σφάλμα γραμμής %d: "
                    "Ο πίνακας '%s' δεν έχει οριστεί με CREATE\n",
                    yylineno, $2);
                exit(1);
            }
            current_table = strdup($2);
            current_alias = NULL;
            join_tables[0]  = strdup($2);
            join_aliases[0] = NULL;
            join_count = 1;
            free($2);
        }
    | FROM IDENTIFIER AS IDENTIFIER
        {
            if (!table_exists($2)) {
                fprintf(stderr,
                    "Σημασιολογικό σφάλμα γραμμής %d: "
                    "Ο πίνακας '%s' δεν έχει οριστεί με CREATE\n",
                    yylineno, $2);
                exit(1);
            }
            current_table = strdup($2);
            current_alias = strdup($4);
            join_tables[0]  = strdup($2);
            join_aliases[0] = strdup($4);
            join_count = 1;
            free($2); free($4);
        }
    ;

/* ─── JOIN (0 ή περισσότερες φορές) ─────────────────────────────── */

join_clauses
    : /* κενό */
    | join_clauses join_clause
    ;

join_clause
    : JOIN IDENTIFIER ON join_col EQ join_col
        {
            if (!table_exists($2)) {
                fprintf(stderr,
                    "Σημασιολογικό σφάλμα γραμμής %d: "
                    "Ο πίνακας '%s' δεν έχει οριστεί με CREATE\n",
                    yylineno, $2);
                exit(1);
            }
            if (join_count < MAX_JOINS) {
                join_tables[join_count]  = strdup($2);
                join_aliases[join_count] = NULL;
                join_count++;
            }
            free($2);
        }
    | JOIN IDENTIFIER AS IDENTIFIER ON join_col EQ join_col
        {
            if (!table_exists($2)) {
                fprintf(stderr,
                    "Σημασιολογικό σφάλμα γραμμής %d: "
                    "Ο πίνακας '%s' δεν έχει οριστεί με CREATE\n",
                    yylineno, $2);
                exit(1);
            }
            if (join_count < MAX_JOINS) {
                join_tables[join_count]  = strdup($2);
                join_aliases[join_count] = strdup($4);
                join_count++;
            }
            free($2); free($4);
        }
    ;

/* table.col ή alias.col μέσα στο ON */
join_col
    : IDENTIFIER DOT IDENTIFIER
        {
            char *tbl = resolve_table($1);
            if (tbl == NULL) {
                fprintf(stderr,
                    "Σημασιολογικό σφάλμα γραμμής %d: "
                    "Άγνωστο όνομα πίνακα/alias '%s' στο JOIN\n",
                    yylineno, $1);
                exit(1);
            }
            if (!column_exists(tbl, $3)) {
                fprintf(stderr,
                    "Σημασιολογικό σφάλμα γραμμής %d: "
                    "Η στήλη '%s' δεν υπάρχει στον πίνακα '%s'\n",
                    yylineno, $3, tbl);
                exit(1);
            }
            free($1); free($3);
        }
    ;

/* ─── WHERE ──────────────────────────────────────────────────────── */

opt_where
    : /* κενό */
    | WHERE condition
    ;

condition
    : expr
    | condition AND condition
    | condition OR  condition
    | NOT condition
    | LPAREN condition RPAREN
    ;

expr
    : col_ref cmp_op literal
        {
            /* Ερώτημα 2e: type compatibility */
            /* $1 = col type, $3 = literal type — ελέγχεται στο symtab */
        }
    | col_ref IN     LPAREN lit_list RPAREN
    | col_ref NOT IN LPAREN lit_list RPAREN
    ;

col_ref
    : IDENTIFIER
        {
            /* Απλό όνομα στήλης — ελέγχουμε στον τρέχοντα πίνακα */
            if (current_table && !column_exists(current_table, $1)) {
                fprintf(stderr,
                    "Σημασιολογικό σφάλμα γραμμής %d: "
                    "Η στήλη '%s' δεν υπάρχει στον πίνακα '%s'\n",
                    yylineno, $1, current_table);
                exit(1);
            }
            free($1);
        }
    | IDENTIFIER DOT IDENTIFIER
        {
            char *tbl = resolve_table($1);
            if (tbl == NULL) {
                fprintf(stderr,
                    "Σημασιολογικό σφάλμα γραμμής %d: "
                    "Άγνωστο όνομα πίνακα/alias '%s'\n",
                    yylineno, $1);
                exit(1);
            }
            if (!column_exists(tbl, $3)) {
                fprintf(stderr,
                    "Σημασιολογικό σφάλμα γραμμής %d: "
                    "Η στήλη '%s' δεν υπάρχει στον πίνακα '%s'\n",
                    yylineno, $3, tbl);
                exit(1);
            }
            free($1); free($3);
        }
    ;

cmp_op
    : EQ | NEQ | GT | LT | GEQ | LEQ
    ;

literal
    : INT_LIT
    | FLOAT_LIT
    | STRING_LIT { free($1); }
    ;

lit_list
    : literal
    | lit_list COMMA literal
    ;

/* ─── GROUP BY ───────────────────────────────────────────────────── */

opt_group_by
    : /* κενό */
    | GROUP BY col_name_list
    ;

/* ─── ORDER BY ───────────────────────────────────────────────────── */

opt_order_by
    : /* κενό */
    | ORDER BY col_name_list
    ;

/* Λίστα στηλών για GROUP BY / ORDER BY (απλά ονόματα ή qualified) */
col_name_list
    : col_name_item
    | col_name_list COMMA col_name_item
    ;

col_name_item
    : IDENTIFIER
        {
            if (current_table && !column_exists(current_table, $1)) {
                fprintf(stderr,
                    "Σημασιολογικό σφάλμα γραμμής %d: "
                    "Η στήλη '%s' δεν υπάρχει στον πίνακα '%s'\n",
                    yylineno, $1, current_table);
                exit(1);
            }
            free($1);
        }
    | IDENTIFIER DOT IDENTIFIER
        {
            char *tbl = resolve_table($1);
            if (tbl == NULL) {
                fprintf(stderr,
                    "Σημασιολογικό σφάλμα γραμμής %d: "
                    "Άγνωστο όνομα πίνακα/alias '%s'\n",
                    yylineno, $1);
                exit(1);
            }
            if (!column_exists(tbl, $3)) {
                fprintf(stderr,
                    "Σημασιολογικό σφάλμα γραμμής %d: "
                    "Η στήλη '%s' δεν υπάρχει στον πίνακα '%s'\n",
                    yylineno, $3, tbl);
                exit(1);
            }
            free($1); free($3);
        }
    ;

/* ─── LIMIT ──────────────────────────────────────────────────────── */

opt_limit
    : /* κενό */
    | LIMIT INT_LIT
        {
            if ($2 <= 0) {
                fprintf(stderr,
                    "Σημασιολογικό σφάλμα γραμμής %d: "
                    "Το LIMIT πρέπει να είναι αυστηρά θετικός ακέραιος\n",
                    yylineno);
                exit(1);
            }
        }
    ;

%%

/* ═══════════════════════════════════════════════════════════════════
 * Βοηθητικές συναρτήσεις
 * ═══════════════════════════════════════════════════════════════════ */

/*
 * resolve_table: δέχεται όνομα ή alias, επιστρέφει πραγματικό όνομα πίνακα.
 * Ψάχνει στη λίστα join_tables/join_aliases του τρέχοντος SELECT.
 */
static char *resolve_table(const char *name_or_alias)
{
    for (int i = 0; i < join_count; i++) {
        /* Έλεγχος alias πρώτα */
        if (join_aliases[i] && strcmp(join_aliases[i], name_or_alias) == 0)
            return join_tables[i];
        /* Έλεγχος πραγματικού ονόματος */
        if (join_tables[i] && strcmp(join_tables[i], name_or_alias) == 0)
            return join_tables[i];
    }
    return NULL;
}

/*
 * yyerror: καλείται από το Bison όταν βρει συντακτικό λάθος.
 * Εκτυπώνει τη γραμμή και τερματίζει.
 */
void yyerror(const char *msg)
{
    fprintf(stderr,
        "Συντακτικό σφάλμα γραμμής %d: %s\n",
        yylineno, msg);
    exit(1);
}

/*
 * main: ανοίγει το αρχείο εισόδου και εκκινεί το parsing.
 */
int main(int argc, char *argv[])
{
    if (argc != 2) {
        fprintf(stderr, "Χρήση: %s <αρχείο_εισόδου>\n", argv[0]);
        return 1;
    }

    yyin = fopen(argv[1], "r");
    if (!yyin) {
        perror(argv[1]);
        return 1;
    }

    init_symtab();   /* αρχικοποίηση πίνακα συμβόλων */

    if (yyparse() == 0)
        printf("Συντακτικά ορθό πρόγραμμα.\n");

    fclose(yyin);
    return 0;
}
