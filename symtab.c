/*
 * symtab.c - Υλοποίηση Πίνακα Συμβόλων για τη mySQLq
 */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "symtab.h"

/* ─── Καθολικός πίνακας πινάκων ─────────────────────────────────── */
static Table tables[MAX_TABLES];
static int   ntables = 0;

/* Προσωρινός πίνακας που χτίζεται κατά τη διάρκεια CREATE */
static Table pending;
static int   pending_active = 0;

/* ─── init_symtab ───────────────────────────────────────────────── */
void init_symtab(void)
{
    ntables       = 0;
    pending_active = 0;
    memset(tables,  0, sizeof(tables));
    memset(&pending, 0, sizeof(pending));
}

/* ─── add_column ────────────────────────────────────────────────── */
void add_column(const char *col_name, ColType type, int varchar_size)
{
    if (!pending_active) {
        /* Πρώτη στήλη: ενεργοποίησε τον pending πίνακα */
        pending_active = 1;
        pending.ncols  = 0;
    }

    if (pending.ncols >= MAX_COLS) {
        fprintf(stderr, "Εσωτερικό σφάλμα: υπέρβαση MAX_COLS\n");
        exit(1);
    }

    /* Ερώτημα 2c: μοναδικότητα ονομάτων στηλών εντός πίνακα */
    for (int i = 0; i < pending.ncols; i++) {
        if (strcmp(pending.cols[i].name, col_name) == 0) {
            fprintf(stderr,
                "Σημασιολογικό σφάλμα: Η στήλη '%s' ορίζεται δύο φορές "
                "στον πίνακα '%s'\n",
                col_name, pending.name);
            exit(1);
        }
    }

    Column *c     = &pending.cols[pending.ncols++];
    strncpy(c->name, col_name, sizeof(c->name) - 1);
    c->type         = type;
    c->varchar_size = varchar_size;
}

/* ─── commit_table ──────────────────────────────────────────────── */
void commit_table(const char *table_name)
{
    if (ntables >= MAX_TABLES) {
        fprintf(stderr, "Εσωτερικό σφάλμα: υπέρβαση MAX_TABLES\n");
        exit(1);
    }

    strncpy(pending.name, table_name, sizeof(pending.name) - 1);
    tables[ntables++] = pending;

    /* Επαναφορά pending */
    memset(&pending, 0, sizeof(pending));
    pending_active = 0;
}

/* ─── table_exists ──────────────────────────────────────────────── */
int table_exists(const char *table_name)
{
    for (int i = 0; i < ntables; i++)
        if (strcmp(tables[i].name, table_name) == 0)
            return 1;
    return 0;
}

/* ─── column_exists ─────────────────────────────────────────────── */
int column_exists(const char *table_name, const char *col_name)
{
    for (int i = 0; i < ntables; i++) {
        if (strcmp(tables[i].name, table_name) != 0) continue;
        for (int j = 0; j < tables[i].ncols; j++)
            if (strcmp(tables[i].cols[j].name, col_name) == 0)
                return 1;
        return 0;   /* πίνακας βρέθηκε αλλά όχι η στήλη */
    }
    return 0;
}

/* ─── get_column_type ───────────────────────────────────────────── */
ColType get_column_type(const char *table_name, const char *col_name)
{
    for (int i = 0; i < ntables; i++) {
        if (strcmp(tables[i].name, table_name) != 0) continue;
        for (int j = 0; j < tables[i].ncols; j++)
            if (strcmp(tables[i].cols[j].name, col_name) == 0)
                return tables[i].cols[j].type;
    }
    return (ColType)(-1);
}
