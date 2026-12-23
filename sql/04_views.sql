-- Part 2: views
CREATE OR REPLACE VIEW v_gene_summary AS
SELECT g.gene_id, g.symbol, g.gene_name, o.scientific_name,
       COUNT(s.seq_id) AS nr_sequences,
       ROUND(AVG(gc_content(s.nucleotides)),2) AS avg_gc
FROM genes g
JOIN organisms o ON o.organism_id = g.organism_id
LEFT JOIN sequences s ON s.gene_id = g.gene_id
GROUP BY g.gene_id, g.symbol, g.gene_name, o.scientific_name;

CREATE OR REPLACE VIEW v_mutation_details AS
SELECT m.mutation_id, g.symbol, s.accession, s.seq_type, m.position,
       m.ref_base || '>' || m.alt_base AS change, m.mut_type
FROM mutations m
JOIN sequences s ON s.seq_id = m.seq_id
JOIN genes g ON g.gene_id = s.gene_id;

CREATE OR REPLACE VIEW v_experiment_report AS
SELECT e.experiment_id, r.full_name, e.exp_type, e.exp_date, s.accession, g.symbol
FROM experiments e
JOIN researchers r ON r.researcher_id = e.researcher_id
JOIN sequences s ON s.seq_id = e.seq_id
JOIN genes g ON g.gene_id = s.gene_id;

-- simple updatable view with WITH CHECK OPTION
CREATE OR REPLACE VIEW v_rna_sequences AS
SELECT seq_id, gene_id, seq_type, accession, nucleotides, seq_length
FROM sequences WHERE seq_type = 'RNA'
WITH CHECK OPTION CONSTRAINT ck_v_rna;

SELECT * FROM v_gene_summary;
SELECT * FROM v_mutation_details ORDER BY symbol, position;
SELECT * FROM v_experiment_report;
