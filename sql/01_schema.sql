-- ORACLE DBMS PROJECT: Bioinformatics database (DNA / RNA sequences)
-- Part 1: schema, constraints, DDL (CREATE, ALTER, DROP). Third normal form (3NF).
SET SERVEROUTPUT ON;

CREATE TABLE organisms (
  organism_id   NUMBER(6)     CONSTRAINT pk_organisms PRIMARY KEY,
  scientific_name VARCHAR2(100) NOT NULL CONSTRAINT uq_org_name UNIQUE,
  common_name   VARCHAR2(100),
  taxonomy_id   NUMBER(10)    CONSTRAINT uq_org_tax UNIQUE
);

CREATE TABLE genes (
  gene_id     NUMBER(8)     CONSTRAINT pk_genes PRIMARY KEY,
  organism_id NUMBER(6)     NOT NULL CONSTRAINT fk_gene_org REFERENCES organisms(organism_id),
  symbol      VARCHAR2(20)  NOT NULL,
  gene_name   VARCHAR2(200),
  chromosome  VARCHAR2(10),
  start_pos   NUMBER(12),
  end_pos     NUMBER(12),
  strand      CHAR(1)       DEFAULT '+' CONSTRAINT ck_gene_strand CHECK (strand IN ('+','-')),
  CONSTRAINT uq_gene_sym UNIQUE (organism_id, symbol),
  CONSTRAINT ck_gene_pos CHECK (end_pos >= start_pos)
);

CREATE TABLE sequences (
  seq_id     NUMBER(8)      CONSTRAINT pk_sequences PRIMARY KEY,
  gene_id    NUMBER(8)      NOT NULL CONSTRAINT fk_seq_gene REFERENCES genes(gene_id),
  seq_type   VARCHAR2(3)    NOT NULL CONSTRAINT ck_seq_type CHECK (seq_type IN ('DNA','RNA')),
  accession  VARCHAR2(30)   NOT NULL CONSTRAINT uq_seq_acc UNIQUE,
  nucleotides VARCHAR2(4000) NOT NULL,
  seq_length NUMBER(6),
  created_at DATE DEFAULT SYSDATE
);

CREATE TABLE proteins (
  protein_id  NUMBER(8)     CONSTRAINT pk_proteins PRIMARY KEY,
  gene_id     NUMBER(8)     NOT NULL CONSTRAINT fk_prot_gene REFERENCES genes(gene_id),
  protein_name VARCHAR2(150) NOT NULL,
  aa_sequence VARCHAR2(2000)
);

CREATE TABLE researchers (
  researcher_id NUMBER(6)    CONSTRAINT pk_researchers PRIMARY KEY,
  full_name     VARCHAR2(100) NOT NULL,
  email         VARCHAR2(100) NOT NULL CONSTRAINT uq_res_email UNIQUE,
  institution   VARCHAR2(100)
);

CREATE TABLE experiments (
  experiment_id NUMBER(8)   CONSTRAINT pk_experiments PRIMARY KEY,
  researcher_id NUMBER(6)   NOT NULL CONSTRAINT fk_exp_res REFERENCES researchers(researcher_id),
  seq_id        NUMBER(8)   NOT NULL CONSTRAINT fk_exp_seq REFERENCES sequences(seq_id),
  exp_type      VARCHAR2(30) NOT NULL CONSTRAINT ck_exp_type CHECK (exp_type IN ('PCR','SEQUENCING','RNA-SEQ','CRISPR')),
  exp_date      DATE DEFAULT SYSDATE,
  result_notes  VARCHAR2(500)
);

CREATE TABLE mutations (
  mutation_id NUMBER(8)  CONSTRAINT pk_mutations PRIMARY KEY,
  seq_id      NUMBER(8)  NOT NULL CONSTRAINT fk_mut_seq REFERENCES sequences(seq_id),
  position    NUMBER(6)  NOT NULL CONSTRAINT ck_mut_pos CHECK (position > 0),
  ref_base    CHAR(1)    NOT NULL CONSTRAINT ck_mut_ref CHECK (ref_base IN ('A','C','G','T','U')),
  alt_base    CHAR(1)    NOT NULL CONSTRAINT ck_mut_alt CHECK (alt_base IN ('A','C','G','T','U')),
  mut_type    VARCHAR2(15) CONSTRAINT ck_mut_type CHECK (mut_type IN ('SUBSTITUTION','INSERTION','DELETION')),
  CONSTRAINT ck_mut_diff CHECK (ref_base <> alt_base)
);

CREATE TABLE seq_log (
  log_id     NUMBER(10) CONSTRAINT pk_seq_log PRIMARY KEY,
  seq_id     NUMBER(8),
  action     VARCHAR2(10),
  changed_by VARCHAR2(50),
  changed_at TIMESTAMP DEFAULT SYSTIMESTAMP
);

CREATE SEQUENCE seq_log_id START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_sequences_id START WITH 100 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_experiments_id START WITH 100 INCREMENT BY 1 NOCACHE;

-- DDL examples: ALTER
ALTER TABLE researchers ADD (phone VARCHAR2(20));
ALTER TABLE researchers MODIFY (phone VARCHAR2(30));
ALTER TABLE researchers RENAME COLUMN phone TO phone_number;
ALTER TABLE researchers DROP COLUMN phone_number;
ALTER TABLE experiments ADD CONSTRAINT ck_exp_date CHECK (exp_date IS NOT NULL);

-- DDL examples: CREATE / DROP on a temporary table
CREATE TABLE tmp_notes (id NUMBER, note VARCHAR2(100));
ALTER TABLE tmp_notes ADD (created DATE DEFAULT SYSDATE);
DROP TABLE tmp_notes PURGE;

CREATE INDEX idx_seq_gene ON sequences(gene_id);
CREATE INDEX idx_mut_seq ON mutations(seq_id);
