-- Extra: additional tables (samples and primers), view, procedure, trigger
SET SERVEROUTPUT ON;

CREATE TABLE samples (
  sample_id     NUMBER(8) CONSTRAINT pk_samples PRIMARY KEY,
  experiment_id NUMBER(8) NOT NULL CONSTRAINT fk_smp_exp REFERENCES experiments(experiment_id),
  tissue        VARCHAR2(50) NOT NULL,
  collected_on  DATE DEFAULT SYSDATE,
  concentration_ng_ul NUMBER(8,2) CONSTRAINT ck_smp_conc CHECK (concentration_ng_ul >= 0)
);

CREATE TABLE primers (
  primer_id  NUMBER(8) CONSTRAINT pk_primers PRIMARY KEY,
  gene_id    NUMBER(8) NOT NULL CONSTRAINT fk_prm_gene REFERENCES genes(gene_id),
  direction  VARCHAR2(7) NOT NULL CONSTRAINT ck_prm_dir CHECK (direction IN ('FORWARD','REVERSE')),
  primer_seq VARCHAR2(60) NOT NULL CONSTRAINT ck_prm_seq CHECK (REGEXP_LIKE(primer_seq,'^[ACGT]+$'))
);

INSERT INTO samples VALUES (1,1,'Liver',SYSDATE-12,45.20);
INSERT INTO samples VALUES (2,3,'Pancreas',SYSDATE-9,120.75);
INSERT INTO samples VALUES (3,5,'Lungs',SYSDATE-5,88.00);
INSERT INTO primers VALUES (1,1,'FORWARD','ATGGAGGAGCCGCAGTCAG');
INSERT INTO primers VALUES (2,1,'REVERSE','GGGGGACAGAACGTTGTTTT');
INSERT INTO primers VALUES (3,2,'FORWARD','ATGGCCCTGTGGATGCGC');
COMMIT;

CREATE OR REPLACE VIEW v_primer_quality AS
SELECT p.primer_id, g.symbol, p.direction, p.primer_seq, LENGTH(p.primer_seq) AS len,
       gc_content(p.primer_seq) AS gc_pct,
       CASE WHEN gc_content(p.primer_seq) BETWEEN 40 AND 60 AND LENGTH(p.primer_seq) BETWEEN 18 AND 24
            THEN 'OK' ELSE 'REVIEW' END AS verdict
FROM primers p JOIN genes g ON g.gene_id = p.gene_id;

-- melting temperature (Wallace rule) for short primers
CREATE OR REPLACE FUNCTION melting_temp (p_primer IN VARCHAR2) RETURN NUMBER IS
  v_gc NUMBER := 0; v_at NUMBER := 0;
BEGIN
  FOR i IN 1 .. LENGTH(p_primer) LOOP
    IF SUBSTR(UPPER(p_primer), i, 1) IN ('G','C') THEN v_gc := v_gc + 1; ELSE v_at := v_at + 1; END IF;
  END LOOP;
  RETURN 4 * v_gc + 2 * v_at;
END;
/

CREATE OR REPLACE PROCEDURE design_primers (p_gene_id IN NUMBER, p_len IN NUMBER DEFAULT 20) IS
  v_seq sequences.nucleotides%TYPE;
BEGIN
  SELECT nucleotides INTO v_seq FROM sequences
  WHERE gene_id = p_gene_id AND seq_type = 'DNA' AND ROWNUM = 1;
  DBMS_OUTPUT.PUT_LINE('FORWARD: ' || SUBSTR(v_seq, 1, p_len) || ' Tm=' || melting_temp(SUBSTR(v_seq, 1, p_len)));
  DBMS_OUTPUT.PUT_LINE('REVERSE: ' || reverse_complement(SUBSTR(v_seq, -p_len)) ||
                       ' Tm=' || melting_temp(SUBSTR(v_seq, -p_len)));
EXCEPTION
  WHEN NO_DATA_FOUND THEN DBMS_OUTPUT.PUT_LINE('Gene has no DNA sequence');
END;
/

CREATE OR REPLACE TRIGGER trg_primer_len
BEFORE INSERT OR UPDATE ON primers
FOR EACH ROW
BEGIN
  IF LENGTH(:NEW.primer_seq) < 15 THEN
    RAISE_APPLICATION_ERROR(-20050, 'Primer must be at least 15 nucleotides long');
  END IF;
END;
/

SELECT * FROM v_primer_quality;
EXEC design_primers(1);
INSERT INTO primers VALUES (4,1,'FORWARD','ATGC');   -- expected error
ROLLBACK;
