# Bioinformatics Database (DNA / RNA) - Oracle SQL & PL/SQL

A relational database project in Oracle that stores genes, DNA/RNA sequences, proteins, mutations, experiments and related lab data, together with PL/SQL tooling for common bioinformatics tasks (GC content, transcription, translation, motif search, primer design).

## Features

- 18 tables in third normal form (3NF) with PK, FK, UNIQUE, CHECK, NOT NULL and DEFAULT constraints
- DDL examples: `CREATE`, `ALTER`, `DROP`
- Views, including an updatable view with `WITH CHECK OPTION`
- Anonymous and nested PL/SQL blocks, implicit cursor attributes
- Control structures: `IF`, `CASE`, `LOOP`, `WHILE`, `FOR`, nested loops
- Composite types: `RECORD`, `%ROWTYPE`, nested tables, associative arrays, `VARRAY`
- Explicit, parameterized and `REF` cursors
- Exception handling: predefined, user-defined, `PRAGMA EXCEPTION_INIT`
- Functions, procedures, a package and triggers

## Data model

Core tables: `organisms`, `genes`, `sequences`, `proteins`, `mutations`, `researchers`, `experiments`, `seq_log` (audit).

Extra tables: `samples`, `primers`, `diseases`, `gene_diseases` (M:N), `publications`, `sequence_publications` (M:N), `features`, `restriction_enzymes`, `codon_table`, `sequencing_runs`.

An organism has many genes; a gene has many sequences (DNA or RNA) and proteins; a sequence has many mutations and experiments; a researcher runs many experiments.

## Main PL/SQL objects

| Object | Type | Purpose |
|---|---|---|
| `gc_content` | function | GC percentage of a sequence |
| `transcribe` | function | DNA to mRNA (T to U) |
| `reverse_complement` | function | Reverse complement of a DNA strand |
| `translate_rna` | function | RNA to protein using the 64-codon genetic code |
| `translate_lookup` | function | Same translation, using the `codon_table` |
| `melting_temp` | function | Primer melting temperature (Wallace rule) |
| `add_sequence` | procedure | Validated insert of a new sequence |
| `find_motif` | procedure | Lists every position of a motif |
| `gene_report` | procedure | Prints a gene with its sequences and GC% |
| `design_primers` | procedure | Suggests forward/reverse primers for a gene |
| `bio_pkg` | package | Base counts, gene GC, palindrome check, mutation insert |
| `trg_seq_validate` | trigger | Validates DNA/RNA alphabet, fills in length |
| `trg_seq_audit` | trigger | Logs inserts/updates/deletes to `seq_log` |
| `trg_mut_check` | trigger | Mutation position must be inside the sequence |
| `trg_seq_no_weekend` | trigger | Blocks deletes on weekends |
| `trg_primer_len` | trigger | Primers must be at least 15 nt |
| `trg_feature_range` | trigger | Feature region must fit inside the sequence |

## Getting started

Requires Oracle Database 12c or newer. A quick local setup with Docker:

```bash
docker run -d --name oraxe -p 1521:1521 -e ORACLE_PASSWORD=yourpassword gvenzl/oracle-free
```

Connect with SQL Developer or SQLcl to `localhost:1521/FREEPDB1` (user `system`), then run the scripts in order with `SET SERVEROUTPUT ON`:

1. `sql/01_schema.sql`
2. `sql/02_data.sql`
3. `sql/03_functions_procedures.sql`
4. `sql/04_views.sql`
5. `sql/05_plsql_blocks.sql`
6. `sql/06_package.sql`
7. `sql/07_triggers.sql`
8. `sql/08_extra.sql`
9. `sql/09_extra_tables.sql`

## Example usage

```sql
SELECT * FROM v_gene_summary;

SELECT accession,
       gc_content(nucleotides) AS gc,
       translate_rna(transcribe(nucleotides)) AS protein
FROM sequences WHERE seq_id IN (1, 2);

EXEC gene_report('INS');
EXEC find_motif(1, 'CC');
EXEC design_primers(1);
```

The sample sequences are short and for demonstration only; they are not intended for research use.
