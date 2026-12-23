# Presentation guide

1. **Domain**: bioinformatics - genes, DNA/RNA sequences, mutations, experiments. Show the ER diagram.
2. **Normalization (3NF)**: organism data lives only in `organisms`, researcher data only in `researchers`; `seq_length` is derived and maintained by a trigger.
3. **Live demo**:
   - `SELECT * FROM v_gene_summary;`
   - `SELECT accession, gc_content(nucleotides), translate_rna(transcribe(nucleotides)) FROM sequences WHERE seq_id IN (1,2);`
   - `EXEC gene_report('INS');` and `EXEC find_motif(1,'CC');`
   - Parameterized cursor block (`05_plsql_blocks.sql`, block 6)
   - Package call: `bio_pkg.gene_gc(1)`
   - Trigger: insert a DNA sequence containing `U` and show ORA-20010
   - Extra: `EXEC design_primers(1);`
4. **Likely questions**:
   - What is 3NF? No transitive dependencies between non-key attributes.
   - Function vs. procedure? A function returns a value and can be used in `SELECT`.
   - Row vs. statement trigger? `FOR EACH ROW` fires per row; without it, once per statement (`trg_seq_no_weekend`).
   - How does `translate_rna` work? It finds `AUG`, reads 3 bases at a time, indexes a 64-character amino-acid string and stops at a stop codon.
   - What does `PRAGMA EXCEPTION_INIT` do? It binds an Oracle error code (e.g. ORA-02292) to a named exception.
