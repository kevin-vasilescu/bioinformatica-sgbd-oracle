-- Additional tables (3NF). Run after 01-08.
SET SERVEROUTPUT ON;

CREATE TABLE diseases (
  disease_id   NUMBER(6) CONSTRAINT pk_diseases PRIMARY KEY,
  disease_name VARCHAR2(120) NOT NULL CONSTRAINT uq_dis_name UNIQUE,
  category     VARCHAR2(40)
);

-- M:N relationship genes <-> diseases
CREATE TABLE gene_diseases (
  gene_id    NUMBER(8) NOT NULL CONSTRAINT fk_gd_gene REFERENCES genes(gene_id),
  disease_id NUMBER(6) NOT NULL CONSTRAINT fk_gd_dis REFERENCES diseases(disease_id),
  evidence   VARCHAR2(10) DEFAULT 'MEDIUM' CONSTRAINT ck_gd_evid CHECK (evidence IN ('LOW','MEDIUM','HIGH')),
  CONSTRAINT pk_gene_diseases PRIMARY KEY (gene_id, disease_id)
);

CREATE TABLE publications (
  pub_id  NUMBER(6) CONSTRAINT pk_publications PRIMARY KEY,
  title   VARCHAR2(250) NOT NULL,
  journal VARCHAR2(100),
  pub_year NUMBER(4) CONSTRAINT ck_pub_year CHECK (pub_year BETWEEN 1950 AND 2100),
  doi     VARCHAR2(80) CONSTRAINT uq_pub_doi UNIQUE
);

-- M:N relationship sequences <-> publications
CREATE TABLE sequence_publications (
  seq_id NUMBER(8) NOT NULL CONSTRAINT fk_sp_seq REFERENCES sequences(seq_id),
  pub_id NUMBER(6) NOT NULL CONSTRAINT fk_sp_pub REFERENCES publications(pub_id),
  CONSTRAINT pk_seq_pub PRIMARY KEY (seq_id, pub_id)
);

-- annotations: regions (exon, CDS, promoter, etc.) on a sequence
CREATE TABLE features (
  feature_id   NUMBER(8) CONSTRAINT pk_features PRIMARY KEY,
  seq_id       NUMBER(8) NOT NULL CONSTRAINT fk_feat_seq REFERENCES sequences(seq_id),
  feature_type VARCHAR2(15) NOT NULL CONSTRAINT ck_feat_type CHECK (feature_type IN ('EXON','INTRON','CDS','PROMOTER','UTR5','UTR3')),
  start_pos    NUMBER(6) NOT NULL,
  end_pos      NUMBER(6) NOT NULL,
  CONSTRAINT ck_feat_range CHECK (start_pos > 0 AND end_pos >= start_pos)
);

CREATE TABLE restriction_enzymes (
  enzyme_id   NUMBER(4) CONSTRAINT pk_enzymes PRIMARY KEY,
  enzyme_name VARCHAR2(20) NOT NULL CONSTRAINT uq_enz_name UNIQUE,
  site_seq    VARCHAR2(12) NOT NULL CONSTRAINT ck_enz_site CHECK (REGEXP_LIKE(site_seq,'^[ACGT]+$')),
  cut_offset  NUMBER(2) DEFAULT 1
);

CREATE TABLE codon_table (
  codon      CHAR(3) CONSTRAINT pk_codon PRIMARY KEY,
  amino_acid CHAR(1) NOT NULL,
  is_stop    CHAR(1) DEFAULT 'N' CONSTRAINT ck_codon_stop CHECK (is_stop IN ('Y','N'))
);

CREATE TABLE sequencing_runs (
  run_id        NUMBER(8) CONSTRAINT pk_runs PRIMARY KEY,
  experiment_id NUMBER(8) NOT NULL CONSTRAINT fk_run_exp REFERENCES experiments(experiment_id),
  platform      VARCHAR2(20) CONSTRAINT ck_run_plat CHECK (platform IN ('ILLUMINA','NANOPORE','PACBIO','SANGER')),
  read_count    NUMBER(12),
  avg_quality   NUMBER(4,1) CONSTRAINT ck_run_q CHECK (avg_quality BETWEEN 0 AND 60),
  run_date      DATE DEFAULT SYSDATE
);

INSERT INTO diseases VALUES (1,'Li-Fraumeni syndrome','Hereditary cancer');
INSERT INTO diseases VALUES (2,'Breast cancer','Cancer');
INSERT INTO diseases VALUES (3,'Type 1 diabetes','Metabolic');
INSERT INTO diseases VALUES (4,'COVID-19','Infectious');
INSERT INTO gene_diseases VALUES (1,1,'HIGH');
INSERT INTO gene_diseases VALUES (1,2,'MEDIUM');
INSERT INTO gene_diseases VALUES (3,2,'HIGH');
INSERT INTO gene_diseases VALUES (2,3,'HIGH');
INSERT INTO gene_diseases VALUES (6,4,'HIGH');

INSERT INTO publications VALUES (1,'Functional analysis of p53 variants','Nature Genetics',2019,'10.1000/ng.2019.001');
INSERT INTO publications VALUES (2,'Insulin gene expression in pancreatic cells','Cell Metabolism',2021,'10.1000/cm.2021.014');
INSERT INTO publications VALUES (3,'Spike protein evolution','Science',2022,'10.1000/sci.2022.077');
INSERT INTO sequence_publications VALUES (1,1);
INSERT INTO sequence_publications VALUES (2,2);
INSERT INTO sequence_publications VALUES (3,2);
INSERT INTO sequence_publications VALUES (7,3);

INSERT INTO features VALUES (1,1,'CDS',1,102);
INSERT INTO features VALUES (2,2,'CDS',1,102);
INSERT INTO features VALUES (3,2,'EXON',1,60);
INSERT INTO features VALUES (4,4,'CDS',1,100);
INSERT INTO features VALUES (5,6,'PROMOTER',1,20);

INSERT INTO restriction_enzymes VALUES (1,'EcoRI','GAATTC',1);
INSERT INTO restriction_enzymes VALUES (2,'BamHI','GGATCC',1);
INSERT INTO restriction_enzymes VALUES (3,'HindIII','AAGCTT',1);
INSERT INTO restriction_enzymes VALUES (4,'NotI','GCGGCCGC',2);

INSERT INTO sequencing_runs VALUES (1,1,'ILLUMINA',1200000,35.5,SYSDATE-12);
INSERT INTO sequencing_runs VALUES (2,4,'NANOPORE',85000,22.1,SYSDATE-8);
INSERT INTO sequencing_runs VALUES (3,5,'ILLUMINA',2400000,36.8,SYSDATE-5);
COMMIT;

-- populate codon_table with PL/SQL (64 codons)
DECLARE
  c_bases CONSTANT VARCHAR2(4)  := 'UCAG';
  c_aa    CONSTANT VARCHAR2(64) := 'FFLLSSSSYY**CC*WLLLLPPPPHHQQRRRRIIIMTTTTNNKKSSRRVVVVAAAADDEEGGGG';
  v_codon VARCHAR2(3);
  v_aa    CHAR(1);
BEGIN
  FOR i IN 0 .. 3 LOOP
    FOR j IN 0 .. 3 LOOP
      FOR k IN 0 .. 3 LOOP
        v_codon := SUBSTR(c_bases,i+1,1) || SUBSTR(c_bases,j+1,1) || SUBSTR(c_bases,k+1,1);
        v_aa    := SUBSTR(c_aa, i*16 + j*4 + k + 1, 1);
        INSERT INTO codon_table VALUES (v_codon, v_aa, CASE WHEN v_aa = '*' THEN 'Y' ELSE 'N' END);
      END LOOP;
    END LOOP;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Codons inserted: ' || SQL%ROWCOUNT);
  COMMIT;
END;
/

-- new views
CREATE OR REPLACE VIEW v_gene_diseases AS
SELECT g.symbol, d.disease_name, d.category, gd.evidence
FROM gene_diseases gd
JOIN genes g ON g.gene_id = gd.gene_id
JOIN diseases d ON d.disease_id = gd.disease_id;

CREATE OR REPLACE VIEW v_feature_seq AS
SELECT f.feature_id, s.accession, f.feature_type, f.start_pos, f.end_pos,
       SUBSTR(s.nucleotides, f.start_pos, f.end_pos - f.start_pos + 1) AS region_seq
FROM features f JOIN sequences s ON s.seq_id = f.seq_id;

CREATE OR REPLACE VIEW v_enzyme_sites AS
SELECT s.accession, e.enzyme_name, e.site_seq,
       INSTR(s.nucleotides, e.site_seq) AS first_pos
FROM sequences s CROSS JOIN restriction_enzymes e
WHERE s.seq_type = 'DNA' AND INSTR(s.nucleotides, e.site_seq) > 0;

-- trigger: a region cannot exceed the sequence length
CREATE OR REPLACE TRIGGER trg_feature_range
BEFORE INSERT OR UPDATE ON features
FOR EACH ROW
DECLARE v_len sequences.seq_length%TYPE;
BEGIN
  SELECT seq_length INTO v_len FROM sequences WHERE seq_id = :NEW.seq_id;
  IF :NEW.end_pos > v_len THEN
    RAISE_APPLICATION_ERROR(-20060, 'Region exceeds sequence length (' || v_len || ')');
  END IF;
END;
/

-- function: translation using the codon_table (table-based alternative to translate_rna)
CREATE OR REPLACE FUNCTION translate_lookup (p_rna IN VARCHAR2) RETURN VARCHAR2 IS
  v_prot VARCHAR2(2000) := '';
  v_aa   codon_table.amino_acid%TYPE;
  v_stop codon_table.is_stop%TYPE;
  v_st   PLS_INTEGER := INSTR(UPPER(p_rna), 'AUG');
BEGIN
  IF v_st = 0 THEN RETURN NULL; END IF;
  FOR i IN 0 .. TRUNC((LENGTH(p_rna) - v_st + 1) / 3) - 1 LOOP
    SELECT amino_acid, is_stop INTO v_aa, v_stop
    FROM codon_table WHERE codon = SUBSTR(UPPER(p_rna), v_st + i*3, 3);
    EXIT WHEN v_stop = 'Y';
    v_prot := v_prot || v_aa;
  END LOOP;
  RETURN v_prot;
EXCEPTION WHEN NO_DATA_FOUND THEN RETURN v_prot;
END;
/

SELECT * FROM v_gene_diseases;
SELECT * FROM v_enzyme_sites;
SELECT accession, translate_lookup(transcribe(nucleotides)) AS protein FROM sequences WHERE seq_id = 2;
INSERT INTO features VALUES (99,1,'EXON',1,99999);   -- expected error
ROLLBACK;
