/*
 * symtab.h - Πίνακας Συμβόλων για τη mySQLq
 * Χρησιμοποιείται για τους σημασιολογικούς ελέγχους (ερωτήματα 2 & 3)
 */

#ifndef SYMTAB_H
#define SYMTAB_H

/* ─── Τύποι δεδομένων στηλών ─────────────────────────────────────── */
typedef enum {
    TYPE_INT,
    TYPE_FLOAT,
    TYPE_VARCHAR
} ColType;

/* ─── Δομή στήλης ───────────────────────────────────────────────── */
#define MAX_COLS   64
typedef struct {
    char    name[128];
    ColType type;
    int     varchar_size;   /* μόνο για TYPE_VARCHAR */
} Column;

/* ─── Δομή πίνακα ───────────────────────────────────────────────── */
#define MAX_TABLES 64
typedef struct {
    char   name[128];
    Column cols[MAX_COLS];
    int    ncols;
} Table;

/* ─── API ───────────────────────────────────────────────────────── */

/* Αρχικοποίηση */
void init_symtab(void);

/* Προσθήκη στήλης στον πίνακα που χτίζεται (πριν το commit) */
void add_column(const char *col_name, ColType type, int varchar_size);

/* Καταχώρηση του πίνακα που χτίστηκε με add_column */
void commit_table(const char *table_name);

/* Ελέγχει αν πίνακας υπάρχει ήδη */
int  table_exists(const char *table_name);

/* Ελέγχει αν στήλη υπάρχει σε συγκεκριμένο πίνακα */
int  column_exists(const char *table_name, const char *col_name);

/* Επιστρέφει τον τύπο μιας στήλης (-1 αν δεν βρεθεί) */
ColType get_column_type(const char *table_name, const char *col_name);

#endif /* SYMTAB_H */
